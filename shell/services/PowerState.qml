pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

/// What the machine is running on, read from the battery itself.
///
/// upower's own `onBattery` is derived from the line-power devices, and on hardware whose
/// AC adapter keeps reporting itself online while the machine is plainly running off the
/// battery, that flag is wrong: this laptop drains at 2.5 W with the charger out and
/// `OnBattery` still false, which read as "plugged in, holding" and kept the low-battery
/// warnings quiet. The battery's own state is the one reading that cannot disagree with
/// what the battery is doing.
Singleton {
    id: root

    readonly property UPowerDevice device: UPower.displayDevice
    readonly property bool laptop: root.device.isLaptopBattery
    readonly property bool charging: root.device.state === UPowerDeviceState.Charging

    readonly property bool pluggedIn: root.laptop && root.hasPowerInput(root.device.state)
    readonly property bool onBattery: root.laptop && !root.pluggedIn

    /// A battery that is not draining has power coming in, whether it is charging, holding
    /// at a charge limit or full.
    function hasPowerInput(state: int): bool {
        return state !== UPowerDeviceState.Discharging;
    }
}
