#include "minimizegeometryport.hpp"

namespace caelestia::port {

MinimizeGeometryPort::MinimizeGeometryPort(std::unique_ptr<MinimizeGeometryBackend> backend, QObject* parent)
    : QObject(parent)
    , m_backend(std::move(backend)) {}

MinimizeGeometryPort::~MinimizeGeometryPort() = default;

void MinimizeGeometryPort::setGeometry(
    QQuickItem* anchor, const QString& address, int x, int y, int width, int height) {
    m_backend->setGeometry(anchor, address, x, y, width, height);
}

void MinimizeGeometryPort::clearGeometry(QQuickItem* anchor, const QString& address) {
    m_backend->clearGeometry(anchor, address);
}

} // namespace caelestia::port
