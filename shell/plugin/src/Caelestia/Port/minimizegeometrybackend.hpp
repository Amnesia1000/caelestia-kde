#pragma once

#include <QObject>
#include <QString>
#include <memory>

class QQuickItem;

namespace caelestia::services {

class MinimizeGeometry;

}

namespace caelestia::port {

/// The window-management half of the minimize-geometry noun. QML points the
/// adapter at a docking surface and a window address; the adapter owns the
/// Wayland/Plasma publishing details.
class MinimizeGeometryBackend : public QObject {
    Q_OBJECT

public:
    explicit MinimizeGeometryBackend(QObject* parent = nullptr)
        : QObject(parent) {}

    ~MinimizeGeometryBackend() override = default;

    virtual void setGeometry(QQuickItem* anchor, const QString& address, int x, int y, int width, int height) = 0;
    virtual void clearGeometry(QQuickItem* anchor, const QString& address) = 0;
};

/// The KDE adapter, wrapping the Plasma window-management implementation.
class KwinMinimizeGeometryBackend final : public MinimizeGeometryBackend {
public:
    explicit KwinMinimizeGeometryBackend(QObject* parent = nullptr);
    ~KwinMinimizeGeometryBackend() override;

    void setGeometry(QQuickItem* anchor, const QString& address, int x, int y, int width, int height) override;
    void clearGeometry(QQuickItem* anchor, const QString& address) override;

private:
    caelestia::services::MinimizeGeometry* geometry();

    std::unique_ptr<caelestia::services::MinimizeGeometry> m_geometry;
};

} // namespace caelestia::port
