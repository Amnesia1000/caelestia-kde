#include "workspacesbackend.hpp"

#include <qdbusconnection.h>
#include <qdbusmessage.h>
#include <qdbuspendingcall.h>
#include <qfile.h>
#include <qlibraryinfo.h>
#include <qprocess.h>
#include <qregularexpression.h>
#include <qstringlist.h>
#include <qtimer.h>

#include <KConfig>
#include <KConfigGroup>
#include <KSharedConfig>
#include <utility>

#include "kwinworkspacestate.hpp"

namespace caelestia::port {

namespace {

constexpr int kTrackerCallTimeoutMs = 5000;
constexpr auto kTrackerEffectFile = "kwin_workspace_tracker.so";

QStringList trackerPluginDirs() {
    QStringList dirs;
    const QString qtPlugins = QLibraryInfo::path(QLibraryInfo::PluginsPath);
    if (!qtPlugins.isEmpty())
        dirs << qtPlugins + QStringLiteral("/kwin/effects/plugins");

    dirs << QStringLiteral("/usr/lib/qt6/plugins/kwin/effects/plugins")
         << QStringLiteral("/usr/lib64/qt6/plugins/kwin/effects/plugins")
         << QStringLiteral("/usr/local/lib/qt6/plugins/kwin/effects/plugins")
         << QStringLiteral("/usr/local/lib64/qt6/plugins/kwin/effects/plugins")
         << QStringLiteral("/usr/lib/x86_64-linux-gnu/qt6/plugins/kwin/effects/plugins")
         << QStringLiteral("/usr/lib/aarch64-linux-gnu/qt6/plugins/kwin/effects/plugins")
         << QStringLiteral("/usr/lib/arm-linux-gnueabihf/qt6/plugins/kwin/effects/plugins");
    dirs.removeDuplicates();
    return dirs;
}

QString installedTrackerVersion() {
    const QRegularExpression pattern(QStringLiteral("EffectPluginFactory([0-9]+(?:\\.[0-9]+)+)"));
    const QStringList dirs = trackerPluginDirs();
    for (const QString& dir : dirs) {
        const QString path = dir + QLatin1Char('/') + QLatin1String(kTrackerEffectFile);
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly))
            continue;
        const QRegularExpressionMatch match = pattern.match(QString::fromLatin1(file.readAll()));
        return match.hasMatch() ? match.captured(1) : QString();
    }
    return {};
}

QString runningKWinVersion() {
    QProcess process;
    process.start(QStringLiteral("kwin_wayland"), QStringList{ QStringLiteral("--version") });
    if (!process.waitForFinished(2000)) {
        process.kill();
        process.waitForFinished();
        return {};
    }
    if (process.exitStatus() != QProcess::NormalExit || process.exitCode() != 0)
        return {};
    const QString output = QString::fromLocal8Bit(process.readAllStandardOutput() + process.readAllStandardError());
    const QRegularExpressionMatch match =
        QRegularExpression(QStringLiteral("([0-9]+\\.[0-9]+\\.[0-9]+)")).match(output);
    return match.hasMatch() ? match.captured(1) : QString();
}

TrackerOps defaultTrackerOps() {
    TrackerOps ops;
    ops.busConnected = [] {
        return QDBusConnection::sessionBus().isConnected();
    };
    ops.introspect = [](QObject* context, std::function<void(bool)> done) {
        const QDBusMessage probe =
            QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/Caelestia/Workspaces"),
                QStringLiteral("org.freedesktop.DBus.Introspectable"), QStringLiteral("Introspect"));
        const auto* const watcher =
            new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(probe, kTrackerCallTimeoutMs), context);
        QObject::connect(watcher, &QDBusPendingCallWatcher::finished, context,
            [done = std::move(done)](QDBusPendingCallWatcher* call) {
                call->deleteLater();
                done(call->reply().type() == QDBusMessage::ReplyMessage);
            });
        // NOLINTNEXTLINE(clang-analyzer-cplusplus.NewDeleteLeaks): the watcher is parented to the context object.
    };
    ops.loadEffect = [](QObject* context, std::function<void()> done) {
        QDBusMessage load = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/Effects"),
            QStringLiteral("org.kde.kwin.Effects"), QStringLiteral("loadEffect"));
        load << QStringLiteral("kwin_workspace_tracker");
        const auto* const watcher =
            new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(load, kTrackerCallTimeoutMs), context);
        QObject::connect(watcher, &QDBusPendingCallWatcher::finished, context,
            [done = std::move(done)](QDBusPendingCallWatcher* call) {
                call->deleteLater();
                done();
            });
        // NOLINTNEXTLINE(clang-analyzer-cplusplus.NewDeleteLeaks): the watcher is parented to the context object.
    };
    ops.installedVersion = [] {
        return installedTrackerVersion();
    };
    ops.runningVersion = [] {
        return runningKWinVersion();
    };
    return ops;
}

} // namespace

KwinWorkspacesBackend::KwinWorkspacesBackend(QObject* parent)
    : KwinWorkspacesBackend(defaultTrackerOps(), parent) {}

KwinWorkspacesBackend::KwinWorkspacesBackend(TrackerOps trackerOps, QObject* parent)
    : WorkspacesBackend(parent)
    , m_trackerOps(std::move(trackerOps)) {
    QTimer::singleShot(0, this, &KwinWorkspacesBackend::attach);
}

caelestia::services::KWinWorkspaceState* KwinWorkspacesBackend::state() {
    auto* const state = caelestia::services::KWinWorkspaceState::ensureInstance();
    if (!m_attached)
        attach();
    return state;
}

void KwinWorkspacesBackend::attach() {
    const auto* state = caelestia::services::KWinWorkspaceState::instance();
    if (m_attached || !state)
        return;
    m_attached = true;
    connect(state, &caelestia::services::KWinWorkspaceState::workspacesChanged, this, &WorkspacesBackend::listChanged);
    connect(
        state, &caelestia::services::KWinWorkspaceState::activeIdChanged, this, &WorkspacesBackend::activeIdChanged);
    connect(state, &caelestia::services::KWinWorkspaceState::activeByOutputChanged, this,
        &WorkspacesBackend::activeByOutputChanged);
    connect(state, &caelestia::services::KWinWorkspaceState::swipeOffsetChanged, this,
        &WorkspacesBackend::swipeOffsetChanged);
    connect(state, &caelestia::services::KWinWorkspaceState::swipeOffsetByOutputChanged, this,
        &WorkspacesBackend::swipeOffsetByOutputChanged);
    connect(state, &caelestia::services::KWinWorkspaceState::showingDesktopChanged, this,
        &WorkspacesBackend::showingDesktopChanged);
    connect(state, &QObject::destroyed, this, [this] {
        m_attached = false;
    });
}

QVariantList KwinWorkspacesBackend::workspaces() {
    const auto* s = state();
    return s ? s->workspaces() : QVariantList{};
}

int KwinWorkspacesBackend::activeId() {
    const auto* s = state();
    return s ? s->activeId() : 0;
}

QVariantMap KwinWorkspacesBackend::activeByOutput() {
    const auto* s = state();
    return s ? s->activeByOutput() : QVariantMap{};
}

double KwinWorkspacesBackend::swipeOffset() {
    const auto* s = state();
    return s ? s->swipeOffset() : 0.0;
}

QVariantMap KwinWorkspacesBackend::swipeOffsetByOutput() {
    const auto* s = state();
    return s ? s->swipeOffsetByOutput() : QVariantMap{};
}

bool KwinWorkspacesBackend::showingDesktop() {
    const auto* s = state();
    return s ? s->showingDesktop() : false;
}

int KwinWorkspacesBackend::indexForId(const QString& id) {
    const auto* s = state();
    return s ? s->indexForId(id) : -1;
}

QString KwinWorkspacesBackend::uuidForIndex(int index) {
    const auto* s = state();
    return s ? s->uuidForIndex(index) : QString();
}

QString KwinWorkspacesBackend::trackerStatus() {
    return m_trackerStatus;
}

QString KwinWorkspacesBackend::trackerDetail() {
    return m_trackerDetail;
}

void KwinWorkspacesBackend::setTracker(const QString& status, const QString& detail) {
    if (m_trackerStatus == status && m_trackerDetail == detail)
        return;
    m_trackerStatus = status;
    m_trackerDetail = detail;
    notifyTrackerChanged();
}

QString KwinWorkspacesBackend::trackerFailureDetail() const {
    const QString built = m_trackerOps.installedVersion();
    if (!built.isEmpty()) {
        const QString running = m_trackerOps.runningVersion();
        if (!running.isEmpty() && built != running)
            return QStringLiteral("built for KWin %1, KWin %2 running").arg(built, running);
    }
    return QStringLiteral("not registered by KWin");
}

void KwinWorkspacesBackend::probeTracker(bool tryLoad) {
    m_trackerOps.introspect(this, [this, tryLoad](bool registered) {
        if (registered) {
            m_trackerRefreshing = false;
            setTracker(QStringLiteral("ok"), QString());
            return;
        }
        if (!m_trackerOps.busConnected()) {
            m_trackerRefreshing = false;
            setTracker(QStringLiteral("unknown"), QString());
            return;
        }
        if (tryLoad) {
            loadTrackerEffect();
            return;
        }
        m_trackerRefreshing = false;
        setTracker(QStringLiteral("missing"), trackerFailureDetail());
    });
}

void KwinWorkspacesBackend::loadTrackerEffect() {
    m_trackerOps.loadEffect(this, [this] {
        if (!m_trackerOps.busConnected()) {
            m_trackerRefreshing = false;
            setTracker(QStringLiteral("unknown"), QString());
            return;
        }
        probeTracker(false);
    });
}

void KwinWorkspacesBackend::refreshTracker() {
    if (m_trackerRefreshing)
        return;

    const auto config = KSharedConfig::openConfig(QStringLiteral("kwinrc"), KConfig::NoGlobals);
    config->reparseConfiguration();
    if (!config->group(QStringLiteral("Plugins")).readEntry(QStringLiteral("kwin_workspace_trackerEnabled"), false)) {
        setTracker(QStringLiteral("ok"), QString());
        return;
    }

    if (!m_trackerOps.busConnected()) {
        setTracker(QStringLiteral("unknown"), QString());
        return;
    }

    m_trackerRefreshing = true;
    probeTracker(true);
}

void KwinWorkspacesBackend::switchTo(const QString& id, const QString& output) {
    if (auto* s = state())
        s->switchTo(id, output);
}

void KwinWorkspacesBackend::createWorkspace(const QString& name) {
    if (auto* s = state())
        s->createWorkspace(name);
}

void KwinWorkspacesBackend::removeWorkspace(const QString& id) {
    if (auto* s = state())
        s->removeWorkspace(id);
}

void KwinWorkspacesBackend::setDesktop(int desktopId) {
    if (auto* s = state())
        s->setDesktop(desktopId);
}

void KwinWorkspacesBackend::nextDesktop() {
    if (auto* s = state())
        s->nextDesktop();
}

void KwinWorkspacesBackend::previousDesktop() {
    if (auto* s = state())
        s->previousDesktop();
}

void KwinWorkspacesBackend::setShowingDesktop(bool showing) {
    if (auto* s = state())
        s->setShowingDesktop(showing);
}

} // namespace caelestia::port
