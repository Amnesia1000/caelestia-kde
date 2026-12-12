pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

ConnectedRect {
    id: root

    property string icon: ""
    property string label: ""
    property string subtext: ""
    property string targetDock: "panel"
    property bool paired: false
    property bool showPair: true

    readonly property var activeConfig: root.targetDock === "bar" ? Config.bar.dock : Config.dockPanel
    readonly property var activeGlobalConfig: root.targetDock === "bar" ? GlobalConfig.bar.dock : GlobalConfig.dockPanel
    readonly property bool isBarTarget: root.targetDock === "bar"

    default property alias content: bodyLayout.data

    signal syncPair(string fromDock)

    function setSetting(prop: string, value: var, barProp: string): void {
        const bProp = barProp || prop;
        if (root.paired) {
            GlobalConfig.dockPanel[prop] = value;
            GlobalConfig.bar.dock[bProp] = value;
            return;
        }
        if (root.isBarTarget)
            GlobalConfig.bar.dock[bProp] = value;
        else
            GlobalConfig.dockPanel[prop] = value;
    }

    Layout.fillWidth: true
    implicitHeight: mainLayout.implicitHeight + Tokens.padding.large * 2

    ColumnLayout {
        id: mainLayout

        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            MaterialIcon {
                visible: root.icon.length > 0
                text: root.icon
                color: Colours.palette.m3primary
                fontStyle: Tokens.font.icon.large
                Layout.alignment: Qt.AlignVCenter
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    Layout.fillWidth: true
                    text: root.label
                    font: Tokens.font.body.large
                    color: Colours.palette.m3onSurface
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: root.subtext.length > 0
                    text: root.subtext
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                    wrapMode: Text.WordWrap
                }
            }

            StyledRect {
                id: scopeSwitcher

                enabled: !root.paired
                opacity: enabled ? 1.0 : 0.45
                color: Colours.palette.m3surfaceContainerHigh
                radius: Tokens.rounding.full
                implicitWidth: scopeRow.implicitWidth + Tokens.padding.extraSmall * 2
                implicitHeight: scopeRow.implicitHeight + Tokens.padding.extraSmall * 2
                Layout.alignment: Qt.AlignVCenter

                RowLayout {
                    id: scopeRow

                    anchors.centerIn: parent
                    spacing: 2

                    ScopeTab {
                        label: qsTr("Panel")
                        icon: "dock_to_bottom"
                        selected: root.targetDock === "panel"
                        onClicked: root.targetDock = "panel"
                    }

                    ScopeTab {
                        label: qsTr("Bar")
                        icon: "toolbar"
                        selected: root.targetDock === "bar"
                        onClicked: root.targetDock = "bar"
                    }
                }
            }

            IconButton {
                id: pairBtn

                visible: root.showPair
                type: IconButton.Text
                isToggle: true
                checked: root.paired
                icon: root.paired ? "link" : "link_off"
                font: Tokens.font.icon.medium
                padding: Tokens.padding.extraSmall
                onClicked: {
                    root.paired = !root.paired;
                    if (root.paired)
                        root.syncPair(root.targetDock);
                }
                Layout.alignment: Qt.AlignVCenter

                Tooltip {
                    target: pairBtn
                    text: root.paired ? qsTr("Unlink Panel and Bar settings") : qsTr("Link Panel and Bar settings")
                }
            }
        }

        StyledRect {
            Layout.fillWidth: true
            color: Colours.palette.m3surfaceContainerLow
            radius: Tokens.rounding.large
            implicitHeight: bodyLayout.implicitHeight + Tokens.padding.small * 2

            ColumnLayout {
                id: bodyLayout

                anchors.fill: parent
                anchors.margins: Tokens.padding.small
                spacing: Tokens.spacing.extraSmall
            }
        }
    }

    component ScopeTab: StyledRect {
        id: tab

        required property string label
        required property string icon
        required property bool selected

        signal clicked

        implicitWidth: tabInner.implicitWidth + Tokens.padding.medium * 2
        implicitHeight: tabInner.implicitHeight + Tokens.padding.small * 2
        radius: Tokens.rounding.full
        color: tab.selected ? Colours.palette.m3secondaryContainer : "transparent"

        StateLayer {
            radius: tab.radius
            color: tab.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
            onClicked: tab.clicked()
        }

        RowLayout {
            id: tabInner

            anchors.centerIn: parent
            spacing: Tokens.spacing.extraSmall

            MaterialIcon {
                text: tab.icon
                fill: tab.selected ? 1 : 0
                fontStyle: Tokens.font.icon.small
                color: tab.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                text: tab.label
                font: Tokens.font.label.medium
                color: tab.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
            }
        }

        Behavior on color {
            CAnim {}
        }
    }
}
