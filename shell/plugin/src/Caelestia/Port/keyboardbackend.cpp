#include "keyboardbackend.hpp"

#include <qdbusargument.h>
#include <qdbusconnection.h>
#include <qdbusmessage.h>
#include <qdbuspendingcall.h>
#include <qvariant.h>
#include <qvariantmap.h>

#include <KModifierKeyInfo>

namespace caelestia::port {

namespace {

constexpr int kKeyboardCallTimeout = 3000;

QVariantList parseLayouts(const QVariant& value) {
    QVariantList result;
    if (!value.canConvert<QDBusArgument>())
        return result;

    const auto argument = value.value<QDBusArgument>();
    if (argument.currentType() != QDBusArgument::ArrayType)
        return result;

    argument.beginArray();
    while (!argument.atEnd()) {
        if (argument.currentType() != QDBusArgument::StructureType)
            break;
        QString name;
        QString label;
        QString token;
        argument.beginStructure();
        argument >> name >> label >> token;
        argument.endStructure();
        result.append(QVariantMap{
            { QStringLiteral("name"), name },
            { QStringLiteral("label"), label.isEmpty() ? name : label },
            { QStringLiteral("token"), token.isEmpty() ? name : token },
        });
    }
    argument.endArray();
    return result;
}

} // namespace

KwinKeyboardBackend::KwinKeyboardBackend(QObject* parent)
    : KeyboardBackend(parent) {
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return;
    bus.connect(QStringLiteral("org.kde.keyboard"), QStringLiteral("/Layouts"),
        QStringLiteral("org.kde.KeyboardLayouts"), QStringLiteral("layoutChanged"), this, SLOT(onLayoutChanged(uint)));
    bus.connect(QStringLiteral("org.kde.keyboard"), QStringLiteral("/Layouts"),
        QStringLiteral("org.kde.KeyboardLayouts"), QStringLiteral("layoutListChanged"), this,
        SLOT(onLayoutListChanged()));
}

KwinKeyboardBackend::~KwinKeyboardBackend() = default;

QVariantList KwinKeyboardBackend::layouts() {
    return m_layouts;
}

int KwinKeyboardBackend::activeIndex() {
    return m_activeIndex;
}

KModifierKeyInfo* KwinKeyboardBackend::keyInfo() {
    if (m_keyInfo)
        return m_keyInfo.get();
    m_keyInfo = std::make_unique<KModifierKeyInfo>();
    connect(m_keyInfo.get(), &KModifierKeyInfo::keyLocked, this, [this](Qt::Key key, bool) {
        if (key == Qt::Key_CapsLock)
            notifyCapsLockChanged();
        else if (key == Qt::Key_NumLock)
            notifyNumLockChanged();
    });
    return m_keyInfo.get();
}

bool KwinKeyboardBackend::capsLock() {
    return keyInfo()->isKeyLocked(Qt::Key_CapsLock);
}

bool KwinKeyboardBackend::numLock() {
    return keyInfo()->isKeyLocked(Qt::Key_NumLock);
}

bool KwinKeyboardBackend::started() {
    return m_started;
}

void KwinKeyboardBackend::start() {
    if (m_started)
        return;
    m_started = true;
    keyInfo();
    notifyStartedChanged();
    requestLayouts();
}

void KwinKeyboardBackend::refresh() {
    if (!m_started) {
        m_started = true;
        keyInfo();
        notifyStartedChanged();
    }
    requestLayouts();
}

void KwinKeyboardBackend::switchTo(int index) {
    if (index < 0 || index >= m_layouts.size())
        return;

    const QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return;

    QDBusMessage message = QDBusMessage::createMethodCall(QStringLiteral("org.kde.keyboard"),
        QStringLiteral("/Layouts"), QStringLiteral("org.kde.KeyboardLayouts"), QStringLiteral("setLayout"));
    message << static_cast<uint>(index);
    // NOLINTNEXTLINE(clang-analyzer-cplusplus.NewDeleteLeaks): the watcher is parented to this object.
    const auto* const watcher = new QDBusPendingCallWatcher(bus.asyncCall(message, kKeyboardCallTimeout), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher* call) {
        call->deleteLater();
        requestActiveLayout();
    });
}

void KwinKeyboardBackend::onLayoutChanged(uint index) {
    Q_UNUSED(index)
    requestActiveLayout();
}

void KwinKeyboardBackend::onLayoutListChanged() {
    requestLayouts();
}

void KwinKeyboardBackend::requestLayouts() {
    const QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return;

    const QDBusMessage message = QDBusMessage::createMethodCall(QStringLiteral("org.kde.keyboard"),
        QStringLiteral("/Layouts"), QStringLiteral("org.kde.KeyboardLayouts"), QStringLiteral("getLayoutsList"));
    // NOLINTNEXTLINE(clang-analyzer-cplusplus.NewDeleteLeaks): the watcher is parented to this object.
    const auto* const watcher = new QDBusPendingCallWatcher(bus.asyncCall(message, kKeyboardCallTimeout), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher* call) {
        call->deleteLater();
        const QDBusMessage reply = call->reply();
        if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()) {
            const QVariantList parsed = parseLayouts(reply.arguments().constFirst());
            if (parsed != m_layouts) {
                m_layouts = parsed;
                notifyLayoutsChanged();
            }
        }
        requestActiveLayout();
    });
}

void KwinKeyboardBackend::requestActiveLayout() {
    const QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return;

    const QDBusMessage message = QDBusMessage::createMethodCall(QStringLiteral("org.kde.keyboard"),
        QStringLiteral("/Layouts"), QStringLiteral("org.kde.KeyboardLayouts"), QStringLiteral("getLayout"));
    // NOLINTNEXTLINE(clang-analyzer-cplusplus.NewDeleteLeaks): the watcher is parented to this object.
    const auto* const watcher = new QDBusPendingCallWatcher(bus.asyncCall(message, kKeyboardCallTimeout), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher* call) {
        call->deleteLater();
        const QDBusMessage reply = call->reply();
        if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty())
            return;

        int index = reply.arguments().constFirst().toInt();
        if (index < 0 || index >= m_layouts.size())
            index = -1;
        if (m_activeIndex == index)
            return;
        m_activeIndex = index;
        notifyActiveIndexChanged();
    });
}

} // namespace caelestia::port
