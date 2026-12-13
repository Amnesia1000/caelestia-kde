pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus.common

Item {
    id: root

    required property var stages
    property string sentence: ""
    property real fraction: 0
    property string accessibleText: ""

    function labelFor(key): string {
        if (key === "download")
            return qsTr("Download");
        if (key === "install")
            return qsTr("Install");
        return qsTr("Restart");
    }

    function iconFor(state): string {
        if (state === "done")
            return "check_circle";
        if (state === "active")
            return "progress_activity";
        if (state === "failed")
            return "error";
        if (state === "skipped")
            return "remove";
        return "radio_button_unchecked";
    }

    function colourFor(state): color {
        if (state === "done" || state === "active")
            return Colours.palette.m3primary;
        if (state === "failed")
            return Colours.palette.m3error;
        return Colours.palette.m3outline;
    }

    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Tokens.spacing.extraSmall

        StyledText {
            Layout.fillWidth: true
            visible: text !== ""
            text: root.sentence
            font: NexusStyle.secondaryFont
            color: Colours.palette.m3onSurfaceVariant
            elide: Text.ElideRight
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            Repeater {
                model: root.stages

                delegate: RowLayout {
                    required property var modelData

                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        fontStyle: Tokens.font.icon.small
                        text: root.iconFor(modelData.state)
                        color: root.colourFor(modelData.state)
                    }

                    StyledText {
                        text: root.labelFor(modelData.key)
                        font: NexusStyle.secondaryFont
                        color: root.colourFor(modelData.state)
                    }
                }
            }

            Item {
                Layout.fillWidth: true
            }
        }

        StyledRect {
            Layout.fillWidth: true
            implicitHeight: Tokens.padding.small
            visible: root.fraction > 0
            radius: Tokens.rounding.full
            color: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)

            Accessible.role: Accessible.ProgressBar
            Accessible.name: root.accessibleText

            StyledRect {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * Math.max(0, Math.min(1, root.fraction))
                radius: Tokens.rounding.full
                color: Colours.palette.m3primary

                Behavior on width {
                    Anim {
                        type: Anim.FastEffects
                    }
                }
            }
        }
    }
}
