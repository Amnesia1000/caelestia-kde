#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>
#include <memory>

class KModifierKeyInfo;

namespace caelestia::port {

/// The keyboard-facing half of the desktop port. QML reads lock state and
/// keyboard layouts through this interface without spawning D-Bus tools.
class KeyboardBackend : public QObject {
    Q_OBJECT

public:
    explicit KeyboardBackend(QObject* parent = nullptr)
        : QObject(parent) {}

    ~KeyboardBackend() override = default;

    virtual QVariantList layouts() = 0;
    virtual int activeIndex() = 0;
    virtual bool capsLock() = 0;
    virtual bool numLock() = 0;
    virtual bool started() = 0;
    virtual void start() = 0;
    virtual void refresh() = 0;
    virtual void switchTo(int index) = 0;

signals:
    void layoutsChanged();
    void activeIndexChanged();
    void capsLockChanged();
    void numLockChanged();
    void startedChanged();

protected:
    void notifyLayoutsChanged() { Q_EMIT layoutsChanged(); }

    void notifyActiveIndexChanged() { Q_EMIT activeIndexChanged(); }

    void notifyCapsLockChanged() { Q_EMIT capsLockChanged(); }

    void notifyNumLockChanged() { Q_EMIT numLockChanged(); }

    void notifyStartedChanged() { Q_EMIT startedChanged(); }
};

/// The KDE adapter, backed by org.kde.keyboard and KModifierKeyInfo.
class KwinKeyboardBackend final : public KeyboardBackend {
    Q_OBJECT

public:
    explicit KwinKeyboardBackend(QObject* parent = nullptr);
    ~KwinKeyboardBackend() override;

    QVariantList layouts() override;
    int activeIndex() override;
    bool capsLock() override;
    bool numLock() override;
    bool started() override;
    void start() override;
    void refresh() override;
    void switchTo(int index) override;

private slots:
    void onLayoutChanged(uint index);
    void onLayoutListChanged();

private:
    KModifierKeyInfo* keyInfo();
    void requestLayouts();
    void requestActiveLayout();

    std::unique_ptr<KModifierKeyInfo> m_keyInfo;
    QVariantList m_layouts;
    int m_activeIndex = -1;
    bool m_started = false;
};

} // namespace caelestia::port
