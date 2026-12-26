pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).bar : GlobalConfig.bar

    readonly property list<MenuItem> displayTypeItems: [
        MenuItem {
            property int value: BarWorkspaceDisplay.Shapes

            text: qsTr("Shape")
        },
        MenuItem {
            property int value: BarWorkspaceDisplay.Text

            text: qsTr("Text")
        }
    ]

    title: qsTr("Workspaces")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
            extraNodes: [root.cfg.workspaces]
        }

        SettingsSection {
            Component.onCompleted: {
                let len = Kwin.workspaces.length;
                if (len > 0 && GlobalConfig.bar.workspaces.shown !== len) {
                    GlobalConfig.bar.workspaces.shown = len;
                }
            }

            Connections {
                function onWorkspacesChanged(): void {
                    let len = Kwin.workspaces.length;
                    if (len > 0 && GlobalConfig.bar.workspaces.shown !== len) {
                        GlobalConfig.bar.workspaces.shown = len;
                    }
                }

                target: Kwin
            }

            StepperRow {
                label: qsTr("Shown")
                subtext: qsTr("Number of workspaces displayed")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.workspaces, setting: "shown" })
                value: root.cfg.workspaces.shown
                from: 1
                to: 20
                stepSize: 1
                onMoved: v => {
                    root.cfg.workspaces.shown = v;
                    if (monitorTarget.targetScreen === "") {
                        let d = Kwin.workspaces;
                        let count = d.length;
                        while (count < v) {
                            Kwin.createWorkspace("Desktop " + (count + 1));
                            count++;
                        }
                        while (count > v) {
                            Kwin.removeWorkspace(d[count - 1].id);
                            count--;
                        }
                    }
                }
            }

            ToggleRow {
                text: qsTr("Active indicator")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.workspaces, setting: "activeIndicator" })
                checked: root.cfg.workspaces.activeIndicator
                onToggled: root.cfg.workspaces.activeIndicator = checked
            }

            ToggleRow {
                text: qsTr("Active trail")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.workspaces, setting: "activeTrail" })
                checked: root.cfg.workspaces.activeTrail
                onToggled: root.cfg.workspaces.activeTrail = checked
            }

            ToggleRow {
                text: qsTr("Occupied background")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.workspaces, setting: "occupiedBg" })
                checked: root.cfg.workspaces.occupiedBg
                onToggled: root.cfg.workspaces.occupiedBg = checked
            }

            SelectRow {
                Layout.fillWidth: true
                label: qsTr("Indicator style")
                subtext: qsTr("Draw each workspace as a material shape or as its number")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.workspaces, setting: "displayType" })
                active: root.cfg.workspaces.displayType === BarWorkspaceDisplay.Text ? root.displayTypeItems[1] : root.displayTypeItems[0]
                menuItems: root.displayTypeItems
                onSelected: item => root.cfg.workspaces.displayType = item.value
            }

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Show windows")
                subtext: qsTr("Show icons of open windows on each workspace")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.workspaces, setting: "showWindows" })
                checked: root.cfg.workspaces.showWindows
                onToggled: root.cfg.workspaces.showWindows = checked
            }

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Show unoccupied")
                subtext: qsTr("Show workspaces that are inactive and empty")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.workspaces, setting: "showUnoccupied" })
                checked: root.cfg.workspaces.showUnoccupied
                onToggled: root.cfg.workspaces.showUnoccupied = checked
            }

            ToggleRow {
                text: qsTr("Windows on special workspaces")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.workspaces, setting: "showWindowsOnSpecialWorkspaces" })
                checked: root.cfg.workspaces.showWindowsOnSpecialWorkspaces
                onToggled: root.cfg.workspaces.showWindowsOnSpecialWorkspaces = checked
            }

            StepperRow {
                label: qsTr("Max window icons")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.workspaces, setting: "maxWindowIcons" })
                value: root.cfg.workspaces.maxWindowIcons
                from: 0
                to: 20
                stepSize: 1
                onMoved: v => root.cfg.workspaces.maxWindowIcons = v
            }

            ToggleRow {
                text: qsTr("Per monitor")
                subtext: qsTr("Hide workspaces not on the current monitor")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.workspaces, setting: "perMonitor" })
                checked: root.cfg.workspaces.perMonitor
                onToggled: root.cfg.workspaces.perMonitor = checked
            }
        }
    }
}
