#include "minimizegeometrybackend.hpp"

#include "minimizegeometry.hpp"

namespace caelestia::port {

KwinMinimizeGeometryBackend::KwinMinimizeGeometryBackend(QObject* parent)
    : MinimizeGeometryBackend(parent) {}

KwinMinimizeGeometryBackend::~KwinMinimizeGeometryBackend() = default;

caelestia::services::MinimizeGeometry* KwinMinimizeGeometryBackend::geometry() {
    if (!m_geometry)
        m_geometry = std::make_unique<caelestia::services::MinimizeGeometry>();
    return m_geometry.get();
}

void KwinMinimizeGeometryBackend::setGeometry(
    QQuickItem* anchor, const QString& address, int x, int y, int width, int height) {
    geometry()->setGeometry(anchor, address, x, y, width, height);
}

void KwinMinimizeGeometryBackend::clearGeometry(QQuickItem* anchor, const QString& address) {
    geometry()->clearGeometry(anchor, address);
}

} // namespace caelestia::port
