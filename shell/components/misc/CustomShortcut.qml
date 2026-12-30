import QtQuick
import Caelestia.Port

Item {
    id: root

    property string name: ""
    property string description: ""
    property var key
    property bool enabled: true
    property bool _ready: false
    property int _shortcutId: -1

    signal pressed()
    signal released()

    function sync(): void {
        if (!root._ready)
            return;

        if (!root.enabled || root.name.length === 0) {
            if (root._shortcutId >= 0) {
                DesktopPort.shortcuts.unregisterShortcut(root._shortcutId);
                root._shortcutId = -1;
            }
            return;
        }

        const description = root.description ?? "";
        const resolvedKey = root.key !== undefined ? (root.key ?? "") : DesktopPort.shortcuts.getKey(root.name);
        if (root._shortcutId < 0)
            root._shortcutId = DesktopPort.shortcuts.registerShortcut(root.name, description, resolvedKey);
        else
            DesktopPort.shortcuts.updateShortcut(root._shortcutId, root.name, description, resolvedKey);
    }

    onNameChanged: root.sync()
    onDescriptionChanged: root.sync()
    onKeyChanged: root.sync()
    onEnabledChanged: root.sync()
    Component.onCompleted: {
        root._ready = true;
        root.sync();
    }
    Component.onDestruction: {
        if (root._shortcutId >= 0)
            DesktopPort.shortcuts.unregisterShortcut(root._shortcutId);
    }

    Connections {
        function onShortcutActivated(id: int): void {
            if (root.enabled && id === root._shortcutId) {
                root.pressed();
                root.released();
            }
        }

        target: DesktopPort.shortcuts
    }
}
