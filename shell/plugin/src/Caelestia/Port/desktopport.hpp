#pragma once

#include <qqmlintegration.h>

#include <QObject>
#include <QString>
#include <QVariantMap>
#include <memory>

#include "compositorport.hpp"
#include "desktopsettingsport.hpp"
#include "effectsbackend.hpp"
#include "keyboardport.hpp"
#include "minimizegeometryport.hpp"
#include "monitorsport.hpp"
#include "shortcutsport.hpp"
#include "windowsport.hpp"
#include "workspacesport.hpp"

namespace caelestia::port {

/// The shell's desktop port. QML asks this module for named effects and never
/// names a compositor, a config file or an IPC tool.
class DesktopPort : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap effects READ effects NOTIFY effectsChanged)
    Q_PROPERTY(WorkspacesPort* workspaces READ workspaces CONSTANT)
    Q_PROPERTY(MonitorsPort* monitors READ monitors CONSTANT)
    Q_PROPERTY(WindowsPort* windows READ windows CONSTANT)
    Q_PROPERTY(ShortcutsPort* shortcuts READ shortcuts CONSTANT)
    Q_PROPERTY(KeyboardPort* keyboard READ keyboard CONSTANT)
    Q_PROPERTY(CompositorPort* compositor READ compositor CONSTANT)
    Q_PROPERTY(DesktopSettingsPort* settings READ settings CONSTANT)
    Q_PROPERTY(MinimizeGeometryPort* minimizeGeometry READ minimizeGeometry CONSTANT)
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit DesktopPort(QObject* parent = nullptr);
    DesktopPort(std::unique_ptr<EffectsBackend> effectsBackend, QString stateDir, QObject* parent = nullptr);
    DesktopPort(std::unique_ptr<EffectsBackend> effectsBackend, std::unique_ptr<WorkspacesBackend> workspacesBackend,
        QString stateDir, QObject* parent = nullptr);
    DesktopPort(std::unique_ptr<EffectsBackend> effectsBackend, std::unique_ptr<WorkspacesBackend> workspacesBackend,
        std::unique_ptr<MonitorsBackend> monitorsBackend, std::unique_ptr<WindowsBackend> windowsBackend,
        QString stateDir, QObject* parent = nullptr);
    DesktopPort(std::unique_ptr<EffectsBackend> effectsBackend, std::unique_ptr<WorkspacesBackend> workspacesBackend,
        std::unique_ptr<MonitorsBackend> monitorsBackend, std::unique_ptr<WindowsBackend> windowsBackend,
        std::unique_ptr<ShortcutsBackend> shortcutsBackend, std::unique_ptr<KeyboardBackend> keyboardBackend,
        QString stateDir, QObject* parent = nullptr);
    DesktopPort(std::unique_ptr<EffectsBackend> effectsBackend, std::unique_ptr<WorkspacesBackend> workspacesBackend,
        std::unique_ptr<MonitorsBackend> monitorsBackend, std::unique_ptr<WindowsBackend> windowsBackend,
        std::unique_ptr<ShortcutsBackend> shortcutsBackend, std::unique_ptr<KeyboardBackend> keyboardBackend,
        std::unique_ptr<CompositorBackend> compositorBackend, std::unique_ptr<DesktopSettingsBackend> settingsBackend,
        QString stateDir, QObject* parent = nullptr);
    DesktopPort(std::unique_ptr<EffectsBackend> effectsBackend, std::unique_ptr<WorkspacesBackend> workspacesBackend,
        std::unique_ptr<MonitorsBackend> monitorsBackend, std::unique_ptr<WindowsBackend> windowsBackend,
        std::unique_ptr<ShortcutsBackend> shortcutsBackend, std::unique_ptr<KeyboardBackend> keyboardBackend,
        std::unique_ptr<CompositorBackend> compositorBackend, std::unique_ptr<DesktopSettingsBackend> settingsBackend,
        std::unique_ptr<MinimizeGeometryBackend> minimizeGeometryBackend, QString stateDir, QObject* parent = nullptr);
    ~DesktopPort() override;

    WorkspacesPort* workspaces() const { return m_workspaces; }

    MonitorsPort* monitors() const { return m_monitors; }

    WindowsPort* windows() const { return m_windows; }

    ShortcutsPort* shortcuts() const { return m_shortcuts; }

    KeyboardPort* keyboard() const { return m_keyboard; }

    CompositorPort* compositor() const { return m_compositor; }

    DesktopSettingsPort* settings() const { return m_settings; }

    MinimizeGeometryPort* minimizeGeometry() const { return m_minimizeGeometry; }

    Q_INVOKABLE bool applyEffects(const QString& token, const QVariantMap& values);
    Q_INVOKABLE bool restoreEffects(const QString& token);
    Q_INVOKABLE bool hasEffectsSnapshot(const QString& token) const;
    Q_INVOKABLE QVariantMap effects() const;

signals:
    void effectsChanged();

private:
    [[nodiscard]] QString snapshotPath(const QString& token) const;

    std::unique_ptr<EffectsBackend> m_backend;
    QString m_stateDir;
    WorkspacesPort* m_workspaces = nullptr;
    MonitorsPort* m_monitors = nullptr;
    WindowsPort* m_windows = nullptr;
    ShortcutsPort* m_shortcuts = nullptr;
    KeyboardPort* m_keyboard = nullptr;
    CompositorPort* m_compositor = nullptr;
    DesktopSettingsPort* m_settings = nullptr;
    MinimizeGeometryPort* m_minimizeGeometry = nullptr;
};

} // namespace caelestia::port
