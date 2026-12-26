#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <functional>

namespace caelestia::services {

class KWinWorkspaceState;

}

namespace caelestia::port {

/// Operations the workspaces adapter needs from KWin to diagnose the
/// workspace-tracker effect. Production code talks D-Bus and inspects the
/// installed plugin; tests inject a fake.
struct TrackerOps {
    std::function<bool()> busConnected;
    std::function<void(QObject* context, std::function<void(bool registered)>)> introspect;
    std::function<void(QObject* context, std::function<void()>)> loadEffect;
    std::function<QString()> installedVersion;
    std::function<QString()> runningVersion;
};

/// The desktop-facing half of the workspaces noun. QML policy and bindings
/// stay in WorkspacesPort; an adapter owns the compositor's workspace state.
class WorkspacesBackend : public QObject {
    Q_OBJECT

public:
    explicit WorkspacesBackend(QObject* parent = nullptr)
        : QObject(parent) {}

    ~WorkspacesBackend() override = default;

    virtual QVariantList workspaces() = 0;
    virtual int activeId() = 0;
    virtual QVariantMap activeByOutput() = 0;
    virtual double swipeOffset() = 0;
    virtual QVariantMap swipeOffsetByOutput() = 0;
    virtual bool showingDesktop() = 0;
    virtual int indexForId(const QString& id) = 0;
    virtual QString uuidForIndex(int index) = 0;
    virtual QString trackerStatus() = 0;
    virtual QString trackerDetail() = 0;
    virtual void refreshTracker() = 0;

    virtual void switchTo(const QString& id, const QString& output) = 0;
    virtual void createWorkspace(const QString& name) = 0;
    virtual void removeWorkspace(const QString& id) = 0;
    virtual void setDesktop(int desktopId) = 0;
    virtual void nextDesktop() = 0;
    virtual void previousDesktop() = 0;
    virtual void setShowingDesktop(bool showing) = 0;

signals:
    void listChanged();
    void activeIdChanged();
    void activeByOutputChanged();
    void swipeOffsetChanged();
    void swipeOffsetByOutputChanged();
    void showingDesktopChanged();
    void trackerChanged();

protected:
    void notifyListChanged() { Q_EMIT listChanged(); }

    void notifyActiveIdChanged() { Q_EMIT activeIdChanged(); }

    void notifyActiveByOutputChanged() { Q_EMIT activeByOutputChanged(); }

    void notifySwipeOffsetChanged() { Q_EMIT swipeOffsetChanged(); }

    void notifySwipeOffsetByOutputChanged() { Q_EMIT swipeOffsetByOutputChanged(); }

    void notifyShowingDesktopChanged() { Q_EMIT showingDesktopChanged(); }

    void notifyTrackerChanged() { Q_EMIT trackerChanged(); }
};

/// The KDE adapter, wrapping KWinWorkspaceState.
class KwinWorkspacesBackend final : public WorkspacesBackend {
public:
    explicit KwinWorkspacesBackend(QObject* parent = nullptr);
    explicit KwinWorkspacesBackend(TrackerOps trackerOps, QObject* parent = nullptr);

    QVariantList workspaces() override;
    int activeId() override;
    QVariantMap activeByOutput() override;
    double swipeOffset() override;
    QVariantMap swipeOffsetByOutput() override;
    bool showingDesktop() override;
    int indexForId(const QString& id) override;
    QString uuidForIndex(int index) override;
    QString trackerStatus() override;
    QString trackerDetail() override;
    void refreshTracker() override;

    void switchTo(const QString& id, const QString& output) override;
    void createWorkspace(const QString& name) override;
    void removeWorkspace(const QString& id) override;
    void setDesktop(int desktopId) override;
    void nextDesktop() override;
    void previousDesktop() override;
    void setShowingDesktop(bool showing) override;

private:
    caelestia::services::KWinWorkspaceState* state();
    void attach();
    void probeTracker(bool tryLoad);
    void loadTrackerEffect();
    void setTracker(const QString& status, const QString& detail);
    QString trackerFailureDetail() const;

    bool m_attached = false;
    bool m_trackerRefreshing = false;
    QString m_trackerStatus = QStringLiteral("unknown");
    QString m_trackerDetail;
    TrackerOps m_trackerOps;
};

} // namespace caelestia::port
