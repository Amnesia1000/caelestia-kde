pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.modules.bar
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).bar : GlobalConfig.bar

    title: qsTr("App menu")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
            extraNodes: [root.cfg.appmenu, root.cfg.popouts]
        }

        SettingsSection {
            title: qsTr("General Settings")

            ToggleRow {
                text: qsTr("Enable component")
                subtext: qsTr("Display the focused application's menu in the bar")
                checked: BarPlacements.placementOf("appmenu", monitorTarget.targetScreen) !== "off"
                reset: ({
                    customGet: () => BarPlacements.placementOf("appmenu", monitorTarget.targetScreen) !== "off",
                    customDef: false,
                    customSet: v => {
                        BarPlacements.setShown("appmenu", v, monitorTarget.targetScreen);
                        GlobalConfig.save();
                    }
                })
                onToggled: {
                    BarPlacements.setShown("appmenu", checked, monitorTarget.targetScreen);
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Show application icon")
                enabled: BarPlacements.placementOf("appmenu", monitorTarget.targetScreen) !== "off"
                subtext: qsTr("Display the active app's icon in the bar component")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.appmenu, setting: "showIcon" })
                checked: root.cfg.appmenu.showIcon
                onToggled: {
                    root.cfg.appmenu.showIcon = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Show application name")
                enabled: BarPlacements.placementOf("appmenu", monitorTarget.targetScreen) !== "off" && !root.cfg.appmenu.compact
                subtext: qsTr("Display the name of the currently focused application")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.appmenu, setting: "showTitle" })
                checked: root.cfg.appmenu.showTitle
                onToggled: {
                    root.cfg.appmenu.showTitle = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Show dropdown indicator")
                enabled: BarPlacements.placementOf("appmenu", monitorTarget.targetScreen) !== "off" && !root.cfg.appmenu.compact
                subtext: qsTr("Show an arrow chevron indicating a menu dropdown")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.appmenu, setting: "showChevron" })
                checked: root.cfg.appmenu.showChevron
                onToggled: {
                    root.cfg.appmenu.showChevron = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Compact mode")
                enabled: BarPlacements.placementOf("appmenu", monitorTarget.targetScreen) !== "off"
                subtext: qsTr("Show only the app icon for a minimal footprint")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.appmenu, setting: "compact" })
                checked: root.cfg.appmenu.compact
                onToggled: {
                    root.cfg.appmenu.compact = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Auto-hide")
                enabled: BarPlacements.placementOf("appmenu", monitorTarget.targetScreen) !== "off"
                subtext: qsTr("Hide the widget when no application window is active")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.appmenu, setting: "autoHide" })
                checked: root.cfg.appmenu.autoHide
                onToggled: {
                    root.cfg.appmenu.autoHide = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Enable popout")
                enabled: BarPlacements.placementOf("appmenu", monitorTarget.targetScreen) !== "off"
                subtext: qsTr("Show the application menu panel on click")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.popouts, setting: "appmenu" })
                checked: root.cfg.popouts.appmenu
                onToggled: {
                    root.cfg.popouts.appmenu = checked;
                    GlobalConfig.save();
                }
            }
        }

        SettingsSection {
            title: qsTr("Display")

            StepperRow {
                label: qsTr("Max title length")
                enabled: BarPlacements.placementOf("appmenu", monitorTarget.targetScreen) !== "off" && !root.cfg.appmenu.compact
                opacity: enabled ? 1 : 0.5
                subtext: qsTr("Maximum characters to display for the application name")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.appmenu, setting: "maxTitleLength" })
                value: root.cfg.appmenu.maxTitleLength
                from: 10
                to: 60
                stepSize: 1
                onMoved: v => {
                    root.cfg.appmenu.maxTitleLength = Math.round(v);
                    GlobalConfig.save();
                }
            }
        }
    }
}
