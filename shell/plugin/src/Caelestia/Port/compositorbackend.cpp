#include "compositorbackend.hpp"

#include <qdbusconnection.h>
#include <qdbusmessage.h>
#include <qdbuspendingcall.h>
#include <qdir.h>
#include <qfileinfo.h>
#include <qsavefile.h>
#include <qvariant.h>

#include <KConfig>
#include <KConfigGroup>
#include <KSharedConfig>

#include "kconfigsync.hpp"

namespace caelestia::port {

namespace {

constexpr int kDBusTimeoutMs = 3000;

bool sendKWinCall(const QString& path, const QString& iface, const QString& method) {
    const QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return false;
    return bus.send(QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), path, iface, method));
}

bool sendEffectCall(const QString& method, const QString& name) {
    const QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return false;
    QDBusMessage message = QDBusMessage::createMethodCall(
        QStringLiteral("org.kde.KWin"), QStringLiteral("/Effects"), QStringLiteral("org.kde.kwin.Effects"), method);
    message << name;
    return bus.send(message);
}

QStringList parseLoadedEffects(const QVariant& value) {
    QStringList effects;
    if (value.canConvert<QStringList>()) {
        for (const QString& name : value.toStringList()) {
            const QString trimmed = name.trimmed();
            if (!trimmed.isEmpty())
                effects.append(trimmed);
        }
        return effects;
    }

    const QString raw = value.toString();
    for (const QString& part : raw.split(QLatin1Char(','), Qt::SkipEmptyParts)) {
        const QString trimmed = part.trimmed();
        if (!trimmed.isEmpty())
            effects.append(trimmed);
    }
    return effects;
}

bool writeScriptFile(const QString& path, const QString& body) {
    const QFileInfo info(path);
    if (!QDir().mkpath(info.absolutePath()))
        return false;

    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate))
        return false;
    const QByteArray payload = body.toUtf8();
    if (file.write(payload) != payload.size()) {
        file.cancelWriting();
        return false;
    }
    return file.commit();
}

} // namespace

KwinCompositorBackend::KwinCompositorBackend(QObject* parent)
    : CompositorBackend(parent) {}

KwinCompositorBackend::~KwinCompositorBackend() = default;

QString KwinCompositorBackend::desktopName() const {
    const QString current = qEnvironmentVariable("XDG_CURRENT_DESKTOP");
    return current.isEmpty() ? qEnvironmentVariable("XDG_SESSION_DESKTOP") : current;
}

bool KwinCompositorBackend::isKde() const {
    return desktopName().contains(QStringLiteral("KDE"), Qt::CaseInsensitive);
}

QStringList KwinCompositorBackend::loadedEffects() const {
    return m_loadedEffects;
}

void KwinCompositorBackend::setLoadedEffects(const QStringList& effects) {
    if (m_loadedEffects == effects)
        return;
    m_loadedEffects = effects;
    notifyLoadedEffectsChanged();
}

void KwinCompositorBackend::refreshEffects() {
    const QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        setLoadedEffects({});
        return;
    }

    const QDBusMessage message = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"),
        QStringLiteral("/Effects"), QStringLiteral("org.kde.kwin.Effects"), QStringLiteral("loadedEffects"));
    // NOLINTNEXTLINE(clang-analyzer-cplusplus.NewDeleteLeaks): the watcher is parented to this object.
    const auto* const watcher = new QDBusPendingCallWatcher(bus.asyncCall(message, kDBusTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher* call) {
        call->deleteLater();
        const QDBusMessage reply = call->reply();
        if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty()) {
            setLoadedEffects({});
            return;
        }

        QStringList effects;
        for (const QVariant& argument : reply.arguments())
            effects.append(parseLoadedEffects(argument));
        setLoadedEffects(effects);
    });
}

bool KwinCompositorBackend::setEffectLoaded(const QString& name, bool loaded) {
    if (name.isEmpty())
        return false;
    return sendEffectCall(loaded ? QStringLiteral("loadEffect") : QStringLiteral("unloadEffect"), name);
}

bool KwinCompositorBackend::reconfigure() {
    return sendKWinCall(QStringLiteral("/KWin"), QStringLiteral("org.kde.KWin"), QStringLiteral("reconfigure"));
}

bool KwinCompositorBackend::betterBlurDxEnabled() const {
    const auto config = KSharedConfig::openConfig(QStringLiteral("kwinrc"), KConfig::NoGlobals);
    config->reparseConfiguration();
    return config->group(QStringLiteral("Plugins")).readEntry(QStringLiteral("better_blur_dxEnabled"), false);
}

bool KwinCompositorBackend::setMagicLampEnabled(bool enabled) {
    const auto config = KSharedConfig::openConfig(QStringLiteral("kwinrc"), KConfig::NoGlobals);
    config->reparseConfiguration();
    KConfigGroup plugins = config->group(QStringLiteral("Plugins"));
    plugins.writeEntry(QStringLiteral("magiclampEnabled"), enabled, KConfigBase::Notify);
    if (enabled)
        plugins.writeEntry(QStringLiteral("squashEnabled"), false, KConfigBase::Notify);
    const bool synced = syncConfig(config);

    if (enabled) {
        sendEffectCall(QStringLiteral("unloadEffect"), QStringLiteral("squash"));
        sendEffectCall(QStringLiteral("loadEffect"), QStringLiteral("magiclamp"));
    } else {
        sendEffectCall(QStringLiteral("unloadEffect"), QStringLiteral("magiclamp"));
    }
    reconfigure();
    return synced;
}

bool KwinCompositorBackend::setTabBoxHighlightWindows(bool enabled) {
    const auto config = KSharedConfig::openConfig(QStringLiteral("kwinrc"), KConfig::NoGlobals);
    config->reparseConfiguration();
    KConfigGroup tabBox = config->group(QStringLiteral("TabBox"));
    tabBox.writeEntry(QStringLiteral("HighlightWindows"), enabled, KConfigBase::Notify);
    const bool synced = syncConfig(config);
    reconfigure();
    return synced;
}

bool KwinCompositorBackend::setTabBoxCurrentDesktopOnly(bool enabled) {
    const auto config = KSharedConfig::openConfig(QStringLiteral("kwinrc"), KConfig::NoGlobals);
    config->reparseConfiguration();
    KConfigGroup tabBox = config->group(QStringLiteral("TabBox"));
    tabBox.writeEntry(QStringLiteral("DesktopMode"), enabled ? 1 : 0, KConfigBase::Notify);
    const bool synced = syncConfig(config);
    reconfigure();
    return synced;
}

bool KwinCompositorBackend::setTabBoxAllScreens(bool enabled) {
    const auto config = KSharedConfig::openConfig(QStringLiteral("kwinrc"), KConfig::NoGlobals);
    config->reparseConfiguration();
    KConfigGroup tabBox = config->group(QStringLiteral("TabBox"));
    tabBox.writeEntry(QStringLiteral("MultiScreenMode"), enabled ? 0 : 1, KConfigBase::Notify);
    const bool synced = syncConfig(config);
    reconfigure();
    return synced;
}

bool KwinCompositorBackend::setTabBoxShowMinimized(bool enabled) {
    const auto config = KSharedConfig::openConfig(QStringLiteral("kwinrc"), KConfig::NoGlobals);
    config->reparseConfiguration();
    KConfigGroup tabBox = config->group(QStringLiteral("TabBox"));
    tabBox.writeEntry(QStringLiteral("MinMode"), enabled ? 0 : 1, KConfigBase::Notify);
    const bool synced = syncConfig(config);
    reconfigure();
    return synced;
}

bool KwinCompositorBackend::runScript(const QString& path, const QString& body) {
    if (!writeScriptFile(path, body)) {
        notifyScriptFinished(false);
        return false;
    }

    const QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        notifyScriptFinished(false);
        return false;
    }

    QDBusMessage load = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/Scripting"),
        QStringLiteral("org.kde.kwin.Scripting"), QStringLiteral("loadScript"));
    load << path;
    // NOLINTNEXTLINE(clang-analyzer-cplusplus.NewDeleteLeaks): the watcher is parented to this object.
    const auto* const watcher = new QDBusPendingCallWatcher(bus.asyncCall(load, kDBusTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher* call) {
        call->deleteLater();
        if (call->reply().type() != QDBusMessage::ReplyMessage) {
            notifyScriptFinished(false);
            return;
        }

        const QDBusMessage start = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"),
            QStringLiteral("/Scripting"), QStringLiteral("org.kde.kwin.Scripting"), QStringLiteral("start"));
        const QDBusPendingCall startCall = QDBusConnection::sessionBus().asyncCall(start, kDBusTimeoutMs);
        // NOLINTNEXTLINE(clang-analyzer-cplusplus.NewDeleteLeaks): the watcher is parented to this object.
        const auto* const startWatcher = new QDBusPendingCallWatcher(startCall, this);
        connect(startWatcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher* call) {
            call->deleteLater();
            notifyScriptFinished(call->reply().type() == QDBusMessage::ReplyMessage);
        });
    });
    return true;
}

} // namespace caelestia::port
