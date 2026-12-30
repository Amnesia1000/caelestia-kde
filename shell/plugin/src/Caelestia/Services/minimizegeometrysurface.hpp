#pragma once

#include <QObject>
#include <QString>

class QWindow;

namespace caelestia::services {

class PlasmaWindows;

/// The narrow Plasma/Wayland primitive behind minimize geometry. The desktop
/// port owns the publication lifecycle; this helper only maps a QML anchor to
/// its Wayland surface and forwards set/clear through the Plasma handle.
class MinimizeGeometrySurface : public QObject {
    Q_OBJECT

public:
    explicit MinimizeGeometrySurface(QObject* parent = nullptr);
    ~MinimizeGeometrySurface() override;

    static QWindow* windowFor(QObject* anchor);
    static quintptr surfaceKey(QWindow* window);
    static QString normaliseAddress(const QString& address);

    bool set(QWindow* window, const QString& address, int x, int y, int width, int height);
    bool clear(QWindow* window, const QString& address);

signals:
    void addressLost(const QString& address);

private:
    PlasmaWindows* plasmaWindows();

    PlasmaWindows* m_plasma = nullptr;
};

} // namespace caelestia::services
