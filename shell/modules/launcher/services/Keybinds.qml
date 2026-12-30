pragma Singleton

import QtQuick
import Caelestia.Services
import Caelestia.Port

QtObject {
    id: root

    readonly property var keybinds: DesktopPort.shortcuts.keybinds
    readonly property bool initialized: DesktopPort.shortcuts.initialized
    property Connections _conn: Connections {
        function onLoaded(): void { root.loaded(); }

        target: DesktopPort.shortcuts
    }

    signal loaded

    function loadKeybinds(): void {
        if (DesktopPort.shortcuts.initialized && DesktopPort.shortcuts.keybinds.length > 0) {
            return;
        }
        DesktopPort.shortcuts.load();
    }

    function query(searchText: string): var {
        return DesktopPort.shortcuts.query(searchText, true);
    }

    Component.onCompleted: loadKeybinds()
}
