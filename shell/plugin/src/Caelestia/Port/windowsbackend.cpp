#include "windowsbackend.hpp"

#include <qquickitem.h>
#include <qquickwindow.h>
#include <qwindow.h>

#include <algorithm>

#include "kwinactivewindowbridge.hpp"
#include "plasmawindows.hpp"
#include "waylandsurface.hpp"

namespace caelestia::port {

namespace {

bool isXwaylandVideoBridge(const QVariantMap& window) {
    return window.value(QStringLiteral("class")).toString().toLower().contains(QStringLiteral("xwaylandvideobridge"));
}

QVariantList excludeXwaylandVideoBridge(const QVariantList& windows) {
    QVariantList out;
    out.reserve(windows.size());
    for (const QVariant& value : windows) {
        if (isXwaylandVideoBridge(value.toMap()))
            continue;
        out.append(value);
    }
    return out;
}

} // namespace

KwinWindowsBackend::KwinWindowsBackend(QObject* parent)
    : WindowsBackend(parent) {}

KwinWindowsBackend::~KwinWindowsBackend() = default;

caelestia::services::KWinActiveWindowBridge* KwinWindowsBackend::bridge() {
    if (m_bridge)
        return m_bridge;

    m_bridge = caelestia::services::KWinActiveWindowBridge::instance();
    connect(m_bridge, &caelestia::services::KWinActiveWindowBridge::activeWindowChanged, this, [this] {
        notifyActiveWindowChanged();
    });
    connect(m_bridge, &caelestia::services::KWinActiveWindowBridge::lastActiveWindowChanged, this, [this] {
        notifyLastActiveWindowChanged();
    });
    connect(m_bridge, &caelestia::services::KWinActiveWindowBridge::windowListChanged, this, [this] {
        notifyWindowListChanged();
    });
    connect(m_bridge, &caelestia::services::KWinActiveWindowBridge::pendingFocusAddressChanged, this, [this] {
        notifyPendingFocusAddressChanged();
    });
    connect(m_bridge, &caelestia::services::KWinActiveWindowBridge::highlightedAddressChanged, this, [this] {
        notifyHighlightedAddressChanged();
    });
    return m_bridge;
}

QVariantMap KwinWindowsBackend::activeWindow() {
    const QVariantMap window = bridge()->activeWindow();
    return isXwaylandVideoBridge(window) ? QVariantMap{} : window;
}

QVariantMap KwinWindowsBackend::lastActiveWindow() {
    const QVariantMap window = bridge()->lastActiveWindow();
    return isXwaylandVideoBridge(window) ? QVariantMap{} : window;
}

QVariantList KwinWindowsBackend::windowList() {
    return excludeXwaylandVideoBridge(bridge()->windowList());
}

QString KwinWindowsBackend::pendingFocusAddress() {
    return bridge()->pendingFocusAddress();
}

QString KwinWindowsBackend::highlightedAddress() {
    return bridge()->highlightedAddress();
}

QVariantList KwinWindowsBackend::windowsForWorkspace(const QVariant& workspace, bool includeAll) {
    return excludeXwaylandVideoBridge(bridge()->windowsForWorkspace(workspace, includeAll));
}

void KwinWindowsBackend::focusWindow(const QString& address) {
    bridge()->focusWindow(address);
}

void KwinWindowsBackend::closeWindow(const QString& address) {
    bridge()->closeWindow(address);
}

void KwinWindowsBackend::minimizeWindow(const QString& address) {
    bridge()->minimizeWindow(address);
}

void KwinWindowsBackend::maximizeWindow(const QString& address, bool horz, bool vert) {
    bridge()->maximizeWindow(address, horz, vert);
}

void KwinWindowsBackend::raiseWindow(const QString& address) {
    bridge()->raiseWindow(address);
}

void KwinWindowsBackend::setWindowProperty(const QString& address, const QString& property, bool enable) {
    bridge()->setWindowProperty(address, property, enable);
}

void KwinWindowsBackend::setWindowDesktop(const QString& address, int desktopId) {
    bridge()->setWindowDesktop(address, desktopId);
}

void KwinWindowsBackend::sendToOutput(const QString& address, const QString& outputName) {
    bridge()->sendToOutput(address, outputName);
}

void KwinWindowsBackend::setFullscreen(const QString& address, bool fullscreen) {
    bridge()->setFullscreen(address, fullscreen);
}

void KwinWindowsBackend::setMaximized(const QString& address, bool maximized) {
    bridge()->setMaximized(address, maximized);
}

void KwinWindowsBackend::highlightWindow(const QString& address) {
    bridge()->highlightWindow(address);
}

void KwinWindowsBackend::clearHighlight() {
    bridge()->clearHighlight();
}

void KwinWindowsBackend::showAppMenu(const QString& service, const QString& objectPath, int x, int y, int actionId) {
    bridge()->showAppMenu(service, objectPath, x, y, actionId);
}

void KwinWindowsBackend::refreshWindows() {
    bridge()->refreshWindows();
}

caelestia::services::PlasmaWindows* KwinWindowsBackend::plasmaWindows() {
    if (m_plasma)
        return m_plasma;

    m_plasma = caelestia::services::PlasmaWindows::instance();
    if (m_plasma) {
        connect(m_plasma, &caelestia::services::PlasmaWindows::handleLost, this, [this](const QString& uuid) {
            m_published.remove(uuid);
        });
    }
    return m_plasma;
}

void KwinWindowsBackend::purgeSurface(quintptr surfaceKey) {
    for (auto it = m_published.begin(); it != m_published.end();) {
        it->remove(surfaceKey);
        if (it->isEmpty()) {
            it = m_published.erase(it);
        } else {
            ++it;
        }
    }
}

void KwinWindowsBackend::setMinimizeGeometry(
    QObject* anchorObject, const QString& address, int x, int y, int width, int height) {
    auto* anchor = qobject_cast<QQuickItem*>(anchorObject);
    if (!anchor || address.isEmpty() || width <= 0 || height <= 0)
        return;

    auto* win = anchor->window();
    auto* surface = caelestia::services::surfaceFor(win);
    if (!surface)
        return;

    const auto surfaceKey = reinterpret_cast<quintptr>(surface);
    if (win && !m_watchedWindows.contains(win)) {
        m_watchedWindows.insert(win);
        connect(win, &QWindow::visibleChanged, this, [this, win, surfaceKey](bool visible) {
            if (!visible) {
                m_watchedWindows.remove(win);
                win->disconnect(this);
                purgeSurface(surfaceKey);
            }
        });
        connect(win, &QObject::destroyed, this, [this, win, surfaceKey] {
            m_watchedWindows.remove(win);
            purgeSurface(surfaceKey);
        });
    }

    const auto key = caelestia::services::PlasmaWindows::normaliseUuid(address);
    const QRect rect(x, y, width, height);
    // Key by surface too: two monitors with mirrored docks can compute the
    // same rect for the same window, and the dedupe must not drop the second
    // surface's publish.
    if (m_published.value(key).value(surfaceKey) == rect)
        return;

    auto* windows = plasmaWindows();
    auto* handle = windows ? windows->handleFor(key) : nullptr;
    if (!handle)
        return;

    handle->set_minimized_geometry(surface, static_cast<uint32_t>(std::max(0, rect.x())),
        static_cast<uint32_t>(std::max(0, rect.y())), static_cast<uint32_t>(rect.width()),
        static_cast<uint32_t>(rect.height()));
    m_published[key].insert(surfaceKey, rect);
}

void KwinWindowsBackend::clearMinimizeGeometry(QObject* anchorObject, const QString& address) {
    if (address.isEmpty())
        return;

    const auto key = caelestia::services::PlasmaWindows::normaliseUuid(address);
    if (!m_published.contains(key))
        return;

    auto* anchor = qobject_cast<QQuickItem*>(anchorObject);
    if (auto* surface = anchor ? caelestia::services::surfaceFor(anchor->window()) : nullptr) {
        auto* windows = plasmaWindows();
        if (windows) {
            if (auto* handle = windows->handleFor(key))
                handle->unset_minimized_geometry(surface);
        }
        m_published[key].remove(reinterpret_cast<quintptr>(surface));
        if (!m_published.value(key).isEmpty())
            return;
    }
    m_published.remove(key);
}

} // namespace caelestia::port
