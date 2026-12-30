#include "shortcutsbackend.hpp"

#include <qdbusconnection.h>
#include <qdbusmessage.h>
#include <qdbuspendingcall.h>

#include "globalshortcut.hpp"
#include "keybindsmodel.hpp"

namespace caelestia::port {

KwinShortcutsBackend::KwinShortcutsBackend(QObject* parent)
    : ShortcutsBackend(parent) {}

KwinShortcutsBackend::~KwinShortcutsBackend() = default;

caelestia::services::KeybindsModel* KwinShortcutsBackend::keybindsModel() {
    auto* model = caelestia::services::KeybindsModel::ensureInstance();
    if (!m_modelConnected) {
        m_modelConnected = true;
        connect(model, &caelestia::services::KeybindsModel::keybindsChanged, this, [this] {
            notifyKeybindsChanged();
        });
        connect(model, &caelestia::services::KeybindsModel::initializedChanged, this, [this] {
            notifyInitializedChanged();
        });
        connect(model, &caelestia::services::KeybindsModel::loaded, this, [this] {
            notifyLoaded();
        });
    }
    return model;
}

QVariantList KwinShortcutsBackend::keybinds() {
    return keybindsModel()->keybinds();
}

bool KwinShortcutsBackend::initialized() {
    return keybindsModel()->initialized();
}

void KwinShortcutsBackend::load() {
    keybindsModel()->load();
}

void KwinShortcutsBackend::setKey(const QString& name, const QString& key) {
    keybindsModel()->setKey(name, key);
}

void KwinShortcutsBackend::resetKey(const QString& name) {
    keybindsModel()->resetKey(name);
}

QString KwinShortcutsBackend::getKey(const QString& name) {
    return keybindsModel()->getKey(name);
}

QVariantList KwinShortcutsBackend::query(const QString& searchText, bool boundOnly) {
    return keybindsModel()->query(searchText, boundOnly);
}

QString KwinShortcutsBackend::getKeyCollision(const QString& actionName) {
    return keybindsModel()->getKeyCollision(actionName);
}

QString KwinShortcutsBackend::getKeyCollisionForPart(const QString& actionName, const QString& keyPart) {
    return keybindsModel()->getKeyCollisionForPart(actionName, keyPart);
}

QString KwinShortcutsBackend::collisionForKey(const QString& portableKeyString) {
    return GlobalShortcutDispatcher::instance()->collisionForKey(portableKeyString);
}

void KwinShortcutsBackend::removeShortcutByName(const QString& name) {
    for (auto it = m_shortcuts.begin(); it != m_shortcuts.end();) {
        if (it.value().name != name) {
            ++it;
            continue;
        }
        const auto* const shortcut = it.value().shortcut;
        it = m_shortcuts.erase(it);
        delete shortcut;
    }
}

int KwinShortcutsBackend::registerShortcut(const QString& name, const QString& description, const QString& key) {
    removeShortcutByName(name);
    const int id = m_nextShortcutId++;
    auto* shortcut = new GlobalShortcut(this);
    shortcut->setDescription(description);
    shortcut->setName(name);
    shortcut->setKey(key);
    connect(shortcut, &GlobalShortcut::activated, this, [this, id] {
        notifyShortcutActivated(id);
    });
    m_shortcuts.insert(id, RegisteredShortcut{ .name = name, .shortcut = shortcut });
    return id;
}

void KwinShortcutsBackend::updateShortcut(int id, const QString& name, const QString& description, const QString& key) {
    auto it = m_shortcuts.find(id);
    if (it == m_shortcuts.end())
        return;

    if (it.value().name != name) {
        removeShortcutByName(name);
        it = m_shortcuts.find(id);
        if (it == m_shortcuts.end())
            return;
    }

    auto& entry = it.value();
    entry.name = name;
    entry.shortcut->setDescription(description);
    entry.shortcut->setName(name);
    entry.shortcut->setKey(key);
}

void KwinShortcutsBackend::unregisterShortcut(int id) {
    const auto it = m_shortcuts.find(id);
    if (it == m_shortcuts.end())
        return;
    const auto* const shortcut = it.value().shortcut;
    m_shortcuts.erase(it);
    delete shortcut;
}

void KwinShortcutsBackend::activate(const QString& action) {
    QDBusMessage message =
        QDBusMessage::createMethodCall(QStringLiteral("org.kde.kglobalaccel"), QStringLiteral("/component/kwin"),
            QStringLiteral("org.kde.kglobalaccel.Component"), QStringLiteral("invokeShortcut"));
    message << action;
    QDBusConnection::sessionBus().call(message, QDBus::NoBlock);
}

void KwinShortcutsBackend::blockGlobalShortcuts(bool blocked) {
    const QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        notifyGlobalShortcutsBlockedChanged(blocked);
        return;
    }

    QDBusMessage message =
        QDBusMessage::createMethodCall(QStringLiteral("org.kde.kglobalaccel"), QStringLiteral("/kglobalaccel"),
            QStringLiteral("org.kde.KGlobalAccel"), QStringLiteral("blockGlobalShortcuts"));
    message << blocked;
    // NOLINTNEXTLINE(clang-analyzer-cplusplus.NewDeleteLeaks): the watcher is parented to this object.
    const auto* const watcher = new QDBusPendingCallWatcher(bus.asyncCall(message, 3000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, blocked](QDBusPendingCallWatcher* call) {
        call->deleteLater();
        notifyGlobalShortcutsBlockedChanged(blocked);
    });
}

} // namespace caelestia::port
