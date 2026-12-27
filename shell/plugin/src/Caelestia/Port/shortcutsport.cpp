#include "shortcutsport.hpp"

namespace caelestia::port {

ShortcutsPort::ShortcutsPort(std::unique_ptr<ShortcutsBackend> backend, QObject* parent)
    : QObject(parent)
    , m_backend(std::move(backend)) {
    connect(m_backend.get(), &ShortcutsBackend::keybindsChanged, this, &ShortcutsPort::keybindsChanged);
    connect(m_backend.get(), &ShortcutsBackend::initializedChanged, this, &ShortcutsPort::initializedChanged);
    connect(m_backend.get(), &ShortcutsBackend::loaded, this, &ShortcutsPort::loaded);
    connect(m_backend.get(), &ShortcutsBackend::shortcutActivated, this, &ShortcutsPort::shortcutActivated);
    connect(m_backend.get(), &ShortcutsBackend::globalShortcutsBlockedChanged, this,
        &ShortcutsPort::globalShortcutsBlockedChanged);
}

ShortcutsPort::~ShortcutsPort() = default;

QVariantList ShortcutsPort::keybinds() const {
    return m_backend->keybinds();
}

bool ShortcutsPort::initialized() const {
    return m_backend->initialized();
}

void ShortcutsPort::load() {
    m_backend->load();
}

void ShortcutsPort::setKey(const QString& name, const QString& key) {
    m_backend->setKey(name, key);
}

void ShortcutsPort::resetKey(const QString& name) {
    m_backend->resetKey(name);
}

QString ShortcutsPort::getKey(const QString& name) const {
    return m_backend->getKey(name);
}

QVariantList ShortcutsPort::query(const QString& searchText, bool boundOnly) const {
    return m_backend->query(searchText, boundOnly);
}

QString ShortcutsPort::getKeyCollision(const QString& actionName) const {
    return m_backend->getKeyCollision(actionName);
}

QString ShortcutsPort::getKeyCollisionForPart(const QString& actionName, const QString& keyPart) const {
    return m_backend->getKeyCollisionForPart(actionName, keyPart);
}

QString ShortcutsPort::collisionForKey(const QString& portableKeyString) const {
    return m_backend->collisionForKey(portableKeyString);
}

int ShortcutsPort::registerShortcut(const QString& name, const QString& description, const QString& key) {
    return m_backend->registerShortcut(name, description, key);
}

void ShortcutsPort::updateShortcut(int id, const QString& name, const QString& description, const QString& key) {
    m_backend->updateShortcut(id, name, description, key);
}

void ShortcutsPort::unregisterShortcut(int id) {
    m_backend->unregisterShortcut(id);
}

void ShortcutsPort::activate(const QString& action) {
    m_backend->activate(action);
}

void ShortcutsPort::blockGlobalShortcuts(bool blocked) {
    m_backend->blockGlobalShortcuts(blocked);
}

} // namespace caelestia::port
