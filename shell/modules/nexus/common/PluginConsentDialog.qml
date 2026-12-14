pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common
import "PluginCapabilities.js" as Capabilities

NexusDialog {
    id: root

    property var plugin: null

    title: root.plugin === null ? "" : qsTr("Turn on %1?").arg(root.plugin.name)
    message: qsTr("It runs inside the shell, so it can reach anything this session can. It declares these:")
    confirmText: qsTr("Turn on")

    Repeater {
        model: root.plugin === null ? [] : root.plugin.capabilities

        delegate: RowLayout {
            id: capabilityRow

            required property string modelData

            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            MaterialIcon {
                Layout.alignment: Qt.AlignTop
                text: "check"
                fontStyle: Tokens.font.icon.small
                color: Colours.palette.m3primary
            }

            StyledText {
                Layout.fillWidth: true
                text: Capabilities.label(capabilityRow.modelData) + ". " + Capabilities.detail(capabilityRow.modelData)
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                wrapMode: Text.Wrap
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        text: qsTr("Plugins that bypass the documented API can still reach more.")
        color: Colours.palette.m3outline
        font: Tokens.font.label.small
        wrapMode: Text.Wrap
    }
}
