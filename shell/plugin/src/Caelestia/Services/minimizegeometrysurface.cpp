#include "minimizegeometrysurface.hpp"

#include <qquickitem.h>
#include <qquickwindow.h>
#include <qrect.h>
#include <qwindow.h>

#include <algorithm>
#include <cstdint>

#include "plasmawindows.hpp"
#include "waylandsurface.hpp"

namespace caelestia::services {

MinimizeGeometrySurface::MinimizeGeometrySurface(QObject* parent)
    : QObject(parent) {}

MinimizeGeometrySurface::~MinimizeGeometrySurface() = default;

QWindow* MinimizeGeometrySurface::windowFor(QObject* anchor) {
    const auto* item = qobject_cast<QQuickItem*>(anchor);
    return item ? item->window() : nullptr;
}

quintptr MinimizeGeometrySurface::surfaceKey(QWindow* window) {
    const auto* surface = surfaceFor(window);
    return surface ? reinterpret_cast<quintptr>(surface) : 0;
}

QString MinimizeGeometrySurface::normaliseAddress(const QString& address) {
    return PlasmaWindows::normaliseUuid(address);
}

PlasmaWindows* MinimizeGeometrySurface::plasmaWindows() {
    if (m_plasma)
        return m_plasma;

    m_plasma = PlasmaWindows::instance();
    if (m_plasma) {
        connect(m_plasma, &PlasmaWindows::handleLost, this, [this](const QString& uuid) {
            Q_EMIT addressLost(uuid);
        });
    }
    return m_plasma;
}

bool MinimizeGeometrySurface::set(QWindow* window, const QString& address, int x, int y, int width, int height) {
    if (!window || address.isEmpty() || width <= 0 || height <= 0)
        return false;

    auto* surface = surfaceFor(window);
    if (!surface)
        return false;

    auto* windows = plasmaWindows();
    const auto key = PlasmaWindows::normaliseUuid(address);
    auto* handle = windows ? windows->handleFor(key) : nullptr;
    if (!handle)
        return false;

    const QRect rect(x, y, width, height);
    handle->set_minimized_geometry(surface, static_cast<uint32_t>(std::max(0, rect.x())),
        static_cast<uint32_t>(std::max(0, rect.y())), static_cast<uint32_t>(rect.width()),
        static_cast<uint32_t>(rect.height()));
    return true;
}

bool MinimizeGeometrySurface::clear(QWindow* window, const QString& address) {
    if (!window || address.isEmpty())
        return false;

    auto* surface = surfaceFor(window);
    if (!surface)
        return false;

    auto* windows = plasmaWindows();
    const auto key = PlasmaWindows::normaliseUuid(address);
    auto* handle = windows ? windows->handleFor(key) : nullptr;
    if (!handle)
        return false;

    handle->unset_minimized_geometry(surface);
    return true;
}

} // namespace caelestia::services
