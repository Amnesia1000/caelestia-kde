pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.modules.nexus.common

// A row that runs an action in place, without leaving the page.
SettingsRow {
    id: root

    property alias text: root.label
    property string trailingIcon
    property bool disabled: false

    rowClickable: !root.disabled
    rowActivatable: !root.disabled
    opacity: root.disabled ? 0.5 : 1

    function activate(): void {
        if (!root.disabled)
            root.clicked(null);
    }

    MaterialIcon {
        visible: root.trailingIcon.length > 0
        Layout.alignment: Qt.AlignVCenter
        text: root.trailingIcon
        color: Colours.palette.m3onSurfaceVariant
        fontStyle: Tokens.font.icon.medium
    }
}
