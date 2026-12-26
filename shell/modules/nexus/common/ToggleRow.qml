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
    property alias checked: toggle.checked
    readonly property alias indicator: toggle

    signal toggled

    function toggle(): void {
        toggle.toggle();
        toggle.toggled();
    }

    function activate(): void {
        root.toggle();
    }

    function _syncCheckedFromReset(): void {
        if (root.reset?.perScreen !== undefined && root.reset.node && root.reset.setting)
            toggle.checked = Qt.binding(() => Boolean(root.reset?.node?.[root.reset.setting]));
    }

    rowClickable: true
    badge: root.beta ? qsTr("Beta") : ""

    onClicked: root.toggle()
    onResetChanged: root._syncCheckedFromReset()

    Connections {
        function onOverridesChanged(): void {
            root._syncCheckedFromReset();
        }

        target: root.reset?.node ?? null
        ignoreUnknownSignals: true
    }

    StyledSwitch {
        id: toggle

        text: root.label

        onToggled: root.toggled()
    }
}
