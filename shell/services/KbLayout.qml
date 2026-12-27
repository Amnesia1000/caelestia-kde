pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Port

Singleton {
    id: root

    readonly property var layouts: DesktopPort.keyboard.layouts
    readonly property int activeIndex: DesktopPort.keyboard.activeIndex
    readonly property bool started: DesktopPort.keyboard.started
    readonly property string activeLabel: DesktopPort.keyboard.activeLabel
    readonly property string activeToken: activeIndex >= 0 && activeIndex < layouts.length ? layouts[activeIndex].token : ""
    readonly property string activeShortLabel: DesktopPort.keyboard.activeShortLabel

    function start(): void {
        DesktopPort.keyboard.start();
    }

    function refresh(): void {
        DesktopPort.keyboard.refresh();
    }

    function switchTo(index: int): void {
        DesktopPort.keyboard.switchTo(index);
    }

    function shortLabel(label: string, token: string): string {
        return DesktopPort.keyboard.shortLabel(label, token);
    }

    Component.onCompleted: start()
}
