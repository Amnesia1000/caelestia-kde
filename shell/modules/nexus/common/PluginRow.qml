pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.components.images
import qs.services
import "PluginTeam.js" as Team

StyledRect {
    id: root

    property string title: ""
    property string version: ""
    property string description: ""
    property string author: ""
    property bool official: false
    property string iconText: "extension"
    property string iconUrl: ""
    property string capabilitySummary: ""
    property bool fullAccess: false
    property bool isInstalled: false
    property bool enabled: false
    property string updateVersion: ""
    property bool busy: false
    property bool selected: false

    readonly property var provenance: Team.mark(root.official)

    signal activated
    signal toggleRequested(bool value)
    signal installRequested
    signal updateRequested

    implicitHeight: content.implicitHeight + Tokens.padding.medium * 2
    radius: Tokens.rounding.large
    color: Colours.layer(Colours.palette.m3surfaceContainerHigh, root.selected ? 3 : 1)
    activeFocusOnTab: true

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.activated();
            event.accepted = true;
        }
    }

    Accessible.role: Accessible.ListItem
    Accessible.name: root.title
    Accessible.description: [root.provenance.text, root.version !== "" ? qsTr("version %1").arg(root.version) : "", root.author !== "" ? qsTr("by %1").arg(root.author) : "", root.capabilitySummary, root.isInstalled ? qsTr("Installed") : qsTr("Not installed")].filter(part => part !== "").join(", ")

    StateLayer {
        anchors.fill: parent
        topLeftRadius: parent.radius
        topRightRadius: parent.radius
        bottomLeftRadius: parent.radius
        bottomRightRadius: parent.radius
        onClicked: root.activated()
    }

    RowLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Tokens.padding.large
        anchors.rightMargin: Tokens.padding.large
        spacing: Tokens.spacing.medium

        StyledClippingRect {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            Layout.alignment: Qt.AlignVCenter
            radius: Tokens.rounding.full
            color: Colours.palette.m3secondaryContainer

            AnimatedImage {
                id: iconImage

                anchors.fill: parent
                source: root.iconUrl
                visible: root.iconUrl !== ""
                fillMode: Image.PreserveAspectCrop
                playing: true
            }

            MaterialIcon {
                anchors.centerIn: parent
                text: root.iconText
                color: Colours.palette.m3onSecondaryContainer
                fontStyle: Tokens.font.icon.builders.medium.weight(Font.Medium).build()
                fill: 1
                visible: root.iconUrl === "" || iconImage.status !== Image.Ready
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                StyledText {
                    Layout.fillWidth: true
                    text: root.title
                    font: Tokens.font.body.medium
                    color: Colours.palette.m3onSurface
                    elide: Text.ElideRight
                }

                StyledText {
                    visible: root.version !== ""
                    text: root.version
                    font: Tokens.font.label.small
                    color: Colours.palette.m3onSurfaceVariant
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                Badge {
                    text: root.provenance.text
                    icon: root.provenance.icon
                    prominent: root.provenance.prominent
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: root.author !== ""
                    text: qsTr("by %1").arg(root.author)
                    font: Tokens.font.label.small
                    color: Colours.palette.m3onSurfaceVariant
                    elide: Text.ElideRight
                }
            }

            StyledText {
                Layout.fillWidth: true
                visible: root.description !== ""
                text: root.description
                font: NexusStyle.secondaryFont
                color: Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                visible: root.capabilitySummary !== ""
                text: root.capabilitySummary
                font: Tokens.font.label.small
                color: root.fullAccess ? Colours.palette.m3tertiary : Colours.palette.m3outline
                elide: Text.ElideRight
            }
        }

        StyledRect {
            visible: root.updateVersion !== ""
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: updateLabel.implicitWidth + Tokens.padding.small * 2
            implicitHeight: updateLabel.implicitHeight + Tokens.padding.extraSmall
            radius: Tokens.rounding.full
            color: Qt.alpha(Colours.palette.m3primary, 0.18)

            StyledText {
                id: updateLabel

                anchors.centerIn: parent
                text: qsTr("Update %1").arg(root.updateVersion)
                font: Tokens.font.label.small
                color: Colours.palette.m3primary
            }

            MouseArea {
                anchors.fill: parent
                enabled: !root.busy
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.updateRequested()
            }
        }

        StyledSwitch {
            visible: root.isInstalled
            Layout.alignment: Qt.AlignVCenter
            checked: root.enabled
            onToggled: root.toggleRequested(checked)
        }

        TextButton {
            visible: !root.isInstalled
            Layout.alignment: Qt.AlignVCenter
            text: root.busy ? qsTr("Installing…") : qsTr("Install")
            type: TextButton.Tonal
            enabled: !root.busy
            onClicked: root.installRequested()
        }

        IconButton {
            Layout.alignment: Qt.AlignVCenter
            icon: "chevron_right"
            type: IconButton.Text
            onClicked: root.activated()
        }
    }
}
