#pragma once

#include <qqmlintegration.h>

#include <QObject>
#include <QString>
#include <QVariantList>
#include <memory>

#include "keyboardbackend.hpp"

namespace caelestia::port {

/// The shell's keyboard noun. QML asks this object for lock state and layout
/// labels without naming a compositor or shelling out to qdbus6.
class KeyboardPort : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList layouts READ layouts NOTIFY layoutsChanged)
    Q_PROPERTY(int activeIndex READ activeIndex NOTIFY activeIndexChanged)
    Q_PROPERTY(QString activeLabel READ activeLabel NOTIFY activeLayoutChanged)
    Q_PROPERTY(QString activeShortLabel READ activeShortLabel NOTIFY activeLayoutChanged)
    Q_PROPERTY(bool capsLock READ capsLock NOTIFY capsLockChanged)
    Q_PROPERTY(bool numLock READ numLock NOTIFY numLockChanged)
    Q_PROPERTY(bool started READ started NOTIFY startedChanged)
    QML_ANONYMOUS

public:
    explicit KeyboardPort(std::unique_ptr<KeyboardBackend> backend, QObject* parent = nullptr);
    ~KeyboardPort() override;

    QVariantList layouts() const;
    int activeIndex() const;
    QString activeLabel() const;
    QString activeShortLabel() const;
    bool capsLock() const;
    bool numLock() const;
    bool started() const;

    Q_INVOKABLE void start();
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void switchTo(int index);
    Q_INVOKABLE QString shortLabel(const QString& label, const QString& token) const;

signals:
    void layoutsChanged();
    void activeIndexChanged();
    void activeLayoutChanged();
    void capsLockChanged();
    void numLockChanged();
    void startedChanged();

private:
    std::unique_ptr<KeyboardBackend> m_backend;
};

} // namespace caelestia::port
