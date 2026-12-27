#pragma once

#include <QObject>
#include <QString>
#include <QStringList>

namespace caelestia::port {

/// The compositor-facing half of the desktop port. QML asks this interface for
/// capabilities, KWin effects, scripts and semantic settings without naming a
/// config file or a D-Bus tool.
class CompositorBackend : public QObject {
    Q_OBJECT

public:
    explicit CompositorBackend(QObject* parent = nullptr)
        : QObject(parent) {}

    ~CompositorBackend() override = default;

    virtual QString desktopName() const = 0;
    virtual bool isKde() const = 0;
    virtual QStringList loadedEffects() const = 0;
    virtual void refreshEffects() = 0;
    virtual bool setEffectLoaded(const QString& name, bool loaded) = 0;
    virtual bool reconfigure() = 0;
    virtual bool betterBlurDxEnabled() const = 0;
    virtual bool setMagicLampEnabled(bool enabled) = 0;
    virtual bool setTabBoxHighlightWindows(bool enabled) = 0;
    virtual bool setTabBoxCurrentDesktopOnly(bool enabled) = 0;
    virtual bool setTabBoxAllScreens(bool enabled) = 0;
    virtual bool setTabBoxShowMinimized(bool enabled) = 0;
    virtual bool runScript(const QString& path, const QString& body) = 0;

signals:
    void loadedEffectsChanged();
    void scriptFinished(bool ok);

protected:
    void notifyLoadedEffectsChanged() { Q_EMIT loadedEffectsChanged(); }

    void notifyScriptFinished(bool ok) { Q_EMIT scriptFinished(ok); }
};

/// The KDE adapter, backed by KWin's D-Bus interfaces and kwinrc.
class KwinCompositorBackend final : public CompositorBackend {
public:
    explicit KwinCompositorBackend(QObject* parent = nullptr);
    ~KwinCompositorBackend() override;

    QString desktopName() const override;
    bool isKde() const override;
    QStringList loadedEffects() const override;
    void refreshEffects() override;
    bool setEffectLoaded(const QString& name, bool loaded) override;
    bool reconfigure() override;
    bool betterBlurDxEnabled() const override;
    bool setMagicLampEnabled(bool enabled) override;
    bool setTabBoxHighlightWindows(bool enabled) override;
    bool setTabBoxCurrentDesktopOnly(bool enabled) override;
    bool setTabBoxAllScreens(bool enabled) override;
    bool setTabBoxShowMinimized(bool enabled) override;
    bool runScript(const QString& path, const QString& body) override;

private:
    void setLoadedEffects(const QStringList& effects);

    QStringList m_loadedEffects;
};

} // namespace caelestia::port
