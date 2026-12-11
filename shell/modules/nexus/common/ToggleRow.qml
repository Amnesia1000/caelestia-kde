pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.modules.nexus.common

SettingsRow {
    id: root

    property alias text: root.label
    property bool beta: false
    readonly property alias checked: toggle.checked
    readonly property alias indicator: toggle

    // The whole row is the target, not just the switch.
    rowClickable: true
    badge: root.beta ? qsTr("Beta") : ""

    signal toggled

    function toggle(): void {
        toggle.toggle();
    }

    function activate(): void {
        root.toggle();
    }

    onClicked: root.toggle()

    StyledSwitch {
        id: toggle

        text: root.label

        onToggled: root.toggled()
    }
}
