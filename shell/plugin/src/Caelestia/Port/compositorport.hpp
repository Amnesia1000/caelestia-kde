#pragma once

#include <qqmlintegration.h>

#include <QObject>
#include <QString>
#include <QVariantList>
#include <memory>

#include "compositorbackend.hpp"

namespace caelestia::port {

/// The shell's compositor noun. QML asks this object for KWin capabilities,
/// effects, scripts and settings without spelling config files or D-Bus calls.
class CompositorPort : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString desktopName READ desktopName CONSTANT)
    Q_PROPERTY(bool isKde READ isKde CONSTANT)
    Q_PROPERTY(QVariantList loadedEffects READ loadedEffects NOTIFY loadedEffectsChanged)
    Q_PROPERTY(bool betterBlurDxEnabled READ betterBlurDxEnabled NOTIFY settingsChanged)
    QML_ANONYMOUS

public:
    explicit CompositorPort(std::unique_ptr<CompositorBackend> backend, QObject* parent = nullptr);
    ~CompositorPort() override;

    QString desktopName() const;
    bool isKde() const;
    QVariantList loadedEffects() const;
    bool betterBlurDxEnabled() const;

    Q_INVOKABLE void refreshEffects();
    Q_INVOKABLE bool setEffectLoaded(const QString& name, bool loaded);
    Q_INVOKABLE bool reconfigure();
    Q_INVOKABLE bool setMagicLampEnabled(bool enabled);
    Q_INVOKABLE bool setTabBoxHighlightWindows(bool enabled);
    Q_INVOKABLE bool setTabBoxCurrentDesktopOnly(bool enabled);
    Q_INVOKABLE bool setTabBoxAllScreens(bool enabled);
    Q_INVOKABLE bool setTabBoxShowMinimized(bool enabled);
    Q_INVOKABLE bool runScript(const QString& path, const QString& body);

signals:
    void loadedEffectsChanged();
    void settingsChanged();
    void scriptFinished(bool ok);

private:
    std::unique_ptr<CompositorBackend> m_backend;
};

} // namespace caelestia::port
