pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import Caelestia.Config

/// The batteries of the devices around the machine — a mouse, a keyboard, headphones —
/// as opposed to the one the machine runs on.
///
/// A wireless device leaves upower's list whenever it sleeps, which is why an icon bound
/// to that list alone blinks in and out with it: the mouse here comes back reporting 0%
/// "should be ignored" first, then its real level. One that stops reporting is kept for
/// the grace below, as plain values, and the sweep writes only when a device actually
/// comes or goes, so whatever draws this is not rebuilt on a timer.
Singleton {
    id: root

    readonly property int grace: 120000
    property var batteries: []
    property var present: []
    property var kept: []
    // nativePath -> the last reading worth keeping
    property var lastSeen: ({})

    property Timer sweep: Timer {
        interval: 5000
        running: true
        repeat: true

        onTriggered: root.refresh()

        Component.onCompleted: root.refresh()
    }

    function refresh(): void {
        const now = Date.now();
        const listed = UPower.devices.values.filter(d => root.isPeripheral(d));

        // upower zeroes a device's percentage just before it drops it, so the last reading
        // worth keeping is the one before that: a charged mouse stays a charged mouse for
        // the grace instead of going red on its way out.
        for (const device of listed) {
            if (device.percentage > 0)
                root.lastSeen[device.nativePath] = root.snapshotOf(device);
        }

        const gone = root.present.filter(prev => !listed.some(d => d.nativePath === prev.nativePath)).map(d => Object.assign(root.lastSeen[d.nativePath] ?? root.snapshotOf(d), {
            goneAt: now
        }));
        const kept = root.kept.filter(k => now - k.goneAt <= root.grace && !listed.some(d => d.nativePath === k.nativePath)).concat(gone);
        root.present = listed;
        root.kept = kept;

        const next = listed.concat(kept);
        const same = root.batteries.length === next.length && next.every((d, i) => root.batteries[i].nativePath === d.nativePath && root.batteries[i].percentage === d.percentage && root.batteries[i].state === d.state);
        if (!same)
            root.batteries = next;
    }

    // What is kept of a device outlives the object upower drops when it sleeps, so nothing
    // kept here holds a reference to one.
    function snapshotOf(device: var): var {
        return {
            nativePath: device.nativePath,
            model: device.model,
            type: device.type,
            percentage: device.percentage,
            state: device.state
        };
    }

    function isPeripheral(device: var): bool {
        return !device.isLaptopBattery && device.type !== UPowerDeviceType.LinePower && device.isPresent && !(Config.bar.status.peripheralBatteryExcluded ?? []).some(e => e === device.model || e === device.nativePath); // qmllint disable unresolved-type
    }

    /// The glyph that names a device for what it is, so a mouse's charge does not read as
    /// a second battery on the bar.
    function glyph(type: int): string {
        switch (type) {
        case UPowerDeviceType.Mouse:
        case UPowerDeviceType.Touchpad:
            return "mouse";
        case UPowerDeviceType.Keyboard:
            return "keyboard";
        case UPowerDeviceType.Headset:
        case UPowerDeviceType.Headphones:
            return "headphones";
        case UPowerDeviceType.GamingInput:
            return "sports_esports";
        case UPowerDeviceType.Pen:
            return "stylus";
        case UPowerDeviceType.Speakers:
        case UPowerDeviceType.OtherAudio:
            return "speaker";
        case UPowerDeviceType.Phone:
            return "smartphone";
        default:
            return "battery_full";
        }
    }
}
