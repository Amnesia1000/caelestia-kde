#pragma once

#include <QHash>
#include <QObject>
#include <QString>
#include <QVariantList>

namespace caelestia::services {

class GlobalShortcut;
class KeybindsModel;

} // namespace caelestia::services

namespace caelestia::port {

/// The shortcut-facing half of the desktop port. QML registers and invokes
/// shortcuts and reads the bindings model through this interface.
class ShortcutsBackend : public QObject {
    Q_OBJECT

public:
    explicit ShortcutsBackend(QObject* parent = nullptr)
        : QObject(parent) {}

    ~ShortcutsBackend() override = default;

    virtual QVariantList keybinds() = 0;
    virtual bool initialized() = 0;
    virtual void load() = 0;
    virtual void setKey(const QString& name, const QString& key) = 0;
    virtual void resetKey(const QString& name) = 0;
    virtual QString getKey(const QString& name) = 0;
    virtual QVariantList query(const QString& searchText, bool boundOnly) = 0;
    virtual QString getKeyCollision(const QString& actionName) = 0;
    virtual QString getKeyCollisionForPart(const QString& actionName, const QString& keyPart) = 0;
    virtual QString collisionForKey(const QString& portableKeyString) = 0;

    virtual int registerShortcut(const QString& name, const QString& description, const QString& key) = 0;
    virtual void updateShortcut(int id, const QString& name, const QString& description, const QString& key) = 0;
    virtual void unregisterShortcut(int id) = 0;
    virtual void activate(const QString& action) = 0;
    virtual void blockGlobalShortcuts(bool blocked) = 0;

signals:
    void keybindsChanged();
    void initializedChanged();
    void loaded();
    void shortcutActivated(int id);
    void globalShortcutsBlockedChanged(bool blocked);

protected:
    void notifyKeybindsChanged() { Q_EMIT keybindsChanged(); }

    void notifyInitializedChanged() { Q_EMIT initializedChanged(); }

    void notifyLoaded() { Q_EMIT loaded(); }

    void notifyShortcutActivated(int id) { Q_EMIT shortcutActivated(id); }

    void notifyGlobalShortcutsBlockedChanged(bool blocked) { Q_EMIT globalShortcutsBlockedChanged(blocked); }
};

/// The KDE adapter, backed by KeybindsModel, GlobalShortcut and kglobalaccel.
class KwinShortcutsBackend final : public ShortcutsBackend {
public:
    explicit KwinShortcutsBackend(QObject* parent = nullptr);
    ~KwinShortcutsBackend() override;

    QVariantList keybinds() override;
    bool initialized() override;
    void load() override;
    void setKey(const QString& name, const QString& key) override;
    void resetKey(const QString& name) override;
    QString getKey(const QString& name) override;
    QVariantList query(const QString& searchText, bool boundOnly) override;
    QString getKeyCollision(const QString& actionName) override;
    QString getKeyCollisionForPart(const QString& actionName, const QString& keyPart) override;
    QString collisionForKey(const QString& portableKeyString) override;

    int registerShortcut(const QString& name, const QString& description, const QString& key) override;
    void updateShortcut(int id, const QString& name, const QString& description, const QString& key) override;
    void unregisterShortcut(int id) override;
    void activate(const QString& action) override;
    void blockGlobalShortcuts(bool blocked) override;

private:
    struct RegisteredShortcut {
        QString name;
        caelestia::services::GlobalShortcut* shortcut = nullptr;
    };

    caelestia::services::KeybindsModel* keybindsModel();
    void removeShortcutByName(const QString& name);

    QHash<int, RegisteredShortcut> m_shortcuts;
    int m_nextShortcutId = 1;
    bool m_modelConnected = false;
};

} // namespace caelestia::port
