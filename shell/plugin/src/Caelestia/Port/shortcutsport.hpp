#pragma once

#include <qqmlintegration.h>

#include <QObject>
#include <QString>
#include <QVariantList>
#include <memory>

#include "shortcutsbackend.hpp"

namespace caelestia::port {

/// The shell's shortcuts noun. QML registers shortcuts, invokes actions and
/// reads the bindings model without touching kwin, hyprland or qdbus.
class ShortcutsPort : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList keybinds READ keybinds NOTIFY keybindsChanged)
    Q_PROPERTY(bool initialized READ initialized NOTIFY initializedChanged)
    QML_ANONYMOUS

public:
    explicit ShortcutsPort(std::unique_ptr<ShortcutsBackend> backend, QObject* parent = nullptr);
    ~ShortcutsPort() override;

    QVariantList keybinds() const;
    bool initialized() const;

    Q_INVOKABLE void load();
    Q_INVOKABLE void setKey(const QString& name, const QString& key);
    Q_INVOKABLE void resetKey(const QString& name);
    Q_INVOKABLE QString getKey(const QString& name) const;
    Q_INVOKABLE QVariantList query(const QString& searchText, bool boundOnly = false) const;
    Q_INVOKABLE QString getKeyCollision(const QString& actionName) const;
    Q_INVOKABLE QString getKeyCollisionForPart(const QString& actionName, const QString& keyPart) const;
    Q_INVOKABLE QString collisionForKey(const QString& portableKeyString) const;

    Q_INVOKABLE int registerShortcut(const QString& name, const QString& description, const QString& key);
    Q_INVOKABLE void updateShortcut(int id, const QString& name, const QString& description, const QString& key);
    Q_INVOKABLE void unregisterShortcut(int id);
    Q_INVOKABLE void activate(const QString& action);
    Q_INVOKABLE void blockGlobalShortcuts(bool blocked);

signals:
    void keybindsChanged();
    void initializedChanged();
    void loaded();
    void shortcutActivated(int id);
    void globalShortcutsBlockedChanged(bool blocked);

private:
    std::unique_ptr<ShortcutsBackend> m_backend;
};

} // namespace caelestia::port
