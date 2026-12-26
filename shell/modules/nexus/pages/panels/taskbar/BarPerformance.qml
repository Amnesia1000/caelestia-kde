pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components.controls
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).bar : GlobalConfig.bar

    readonly property list<MenuItem> pillItems: [MenuItem {
        text: qsTr("CPU")
    }, MenuItem {
        text: qsTr("GPU")
    }, MenuItem {
        text: qsTr("Memory")
    }, MenuItem {
        text: qsTr("Storage")
    }, MenuItem {
        text: qsTr("Network")
    }, MenuItem {
        text: qsTr("Battery")
    }]
    readonly property list<string> pillValues: ["cpu", "gpu", "memory", "storage", "network", "battery"]
    readonly property string pill: String(root.cfg.performance?.pill ?? "").trim().toLowerCase()
    readonly property int pillIndex: Math.max(0, root.pillValues.indexOf(root.pill))
    readonly property list<MenuItem> styleItems: [MenuItem {
        text: qsTr("Pill")
    }, MenuItem {
        text: qsTr("Rectangle")
    }]
    readonly property list<string> styleValues: ["classic", "compact"]
    readonly property string pillStyle: String(root.cfg.performance?.pillStyle ?? "classic").trim().toLowerCase()
    readonly property int styleIndex: Math.max(0, root.styleValues.indexOf(root.pillStyle))
    readonly property list<MenuItem> widgetStyleItems: [MenuItem {
        text: qsTr("Icon")
    }, MenuItem {
        text: qsTr("Pill")
    }, MenuItem {
        text: qsTr("Rectangle")
    }]
    readonly property list<string> widgetStyleValues: ["icon", "classic", "compact"]
    readonly property string widgetStyle: String(root.cfg.performance?.widgetStyle ?? "classic").trim().toLowerCase()
    readonly property int widgetStyleIndex: Math.max(0, root.widgetStyleValues.indexOf(root.widgetStyle))

    title: qsTr("Performance")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
            extraNodes: [root.cfg.performance]
        }

        SettingsSection {
            title: qsTr("Specific widgets")

            SelectRow {
                label: qsTr("Pill style")
                subtext: qsTr("Choose the shape of the specific pills")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.performance, setting: "pillStyle" })
                menuItems: root.styleItems
                active: root.styleItems[root.styleIndex]
                onSelected: item => {
                    root.cfg.performance.pillStyle = root.styleValues[root.styleItems.indexOf(item)];
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Show values")
                subtext: qsTr("Show the value next to the icon in each pill")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.performance, setting: "showText" })
                checked: root.cfg.performance.showText
                onToggled: {
                    root.cfg.performance.showText = checked;
                    GlobalConfig.save();
                }
            }
        }

        SettingsSection {
            title: qsTr("Panel widget")

            SelectRow {
                label: qsTr("Style")
                subtext: qsTr("Speed icon or a stat pill in the panel")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.performance, setting: "widgetStyle" })
                menuItems: root.widgetStyleItems
                active: root.widgetStyleItems[root.widgetStyleIndex]
                onSelected: item => {
                    root.cfg.performance.widgetStyle = root.widgetStyleValues[root.widgetStyleItems.indexOf(item)];
                    GlobalConfig.save();
                }
            }

            SelectRow {
                label: qsTr("Metric")
                subtext: qsTr("Stat shown in the bar, the full data is in the popout")
                enabled: root.widgetStyle !== "icon"
                opacity: root.widgetStyle !== "icon" ? 1 : 0.5
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.performance, setting: "pill" })
                menuItems: root.pillItems
                active: root.pillItems[root.pillIndex]
                onSelected: item => {
                    root.cfg.performance.pill = root.pillValues[root.pillItems.indexOf(item)];
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Show values")
                subtext: qsTr("Show the value next to the icon in the panel widget")
                enabled: root.widgetStyle !== "icon"
                opacity: root.widgetStyle !== "icon" ? 1 : 0.5
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.performance, setting: "widgetShowText" })
                checked: root.cfg.performance.widgetShowText
                onToggled: {
                    root.cfg.performance.widgetShowText = checked;
                    GlobalConfig.save();
                }
            }
        }
    }
}
