#pragma once

#include <qqmlintegration.h>

#include <QObject>
#include <QQuickItem>
#include <QString>
#include <memory>

#include "minimizegeometrybackend.hpp"

namespace caelestia::port {

/// The shell's minimize-geometry noun. QML publishes dock anchor rectangles
/// without naming the Wayland or Plasma window handles behind them.
class MinimizeGeometryPort : public QObject {
    Q_OBJECT
    QML_ANONYMOUS

public:
    explicit MinimizeGeometryPort(std::unique_ptr<MinimizeGeometryBackend> backend, QObject* parent = nullptr);
    ~MinimizeGeometryPort() override;

    Q_INVOKABLE void setGeometry(QQuickItem* anchor, const QString& address, int x, int y, int width, int height);
    Q_INVOKABLE void clearGeometry(QQuickItem* anchor, const QString& address);

private:
    std::unique_ptr<MinimizeGeometryBackend> m_backend;
};

} // namespace caelestia::port
