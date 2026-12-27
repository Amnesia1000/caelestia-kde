import QtQuick
import Caelestia.Port

Item {
    id: root

    property string name: ""
    property string description: ""
    property var key
    property bool enabled: true
    property string effectiveKey: ""
    property int _shortcutId: -1

    signal pressed()
    signal released()

    function sync(): void {
        if (!root.enabled || root.name.length === 0) {
            if (root._shortcutId >= 0) {
                DesktopPort.shortcuts.unregisterShortcut(root._shortcutId);
                root._shortcutId = -1;
            }
            return;
        }

        const description = root.description ?? "";
        if (root._shortcutId < 0)
            root._shortcutId = DesktopPort.shortcuts.registerShortcut(root.name, description, root.effectiveKey);
        else
            DesktopPort.shortcuts.updateShortcut(root._shortcutId, root.name, description, root.effectiveKey);
    }

    onNameChanged: root.sync()
    onDescriptionChanged: root.sync()
    onEffectiveKeyChanged: root.sync()
    onEnabledChanged: root.sync()
    Component.onCompleted: root.sync()
    Component.onDestruction: {
        if (root._shortcutId >= 0)
            DesktopPort.shortcuts.unregisterShortcut(root._shortcutId);
    }

    Binding {
        when: root.key !== undefined
        target: root
        property: "effectiveKey"
        value: root.key ?? ""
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
