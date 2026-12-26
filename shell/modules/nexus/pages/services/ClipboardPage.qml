pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.modules.bar
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfgLauncher: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).launcher : GlobalConfig.launcher

    readonly property list<MenuItem> targetItems: [
        MenuItem {
            property string value: "bar"

            text: qsTr("Bar popout")
        },
        MenuItem {
            property string value: "launcher"

            text: qsTr("Launcher")
        }
    ]

    title: qsTr("Clipboard")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfgLauncher
        }

        SettingsSection {
            title: qsTr("Behavior")

            SelectRow {
                label: qsTr("Default clipboard")
                subtext: qsTr("Which clipboard panel Meta+V opens")
                enabled: monitorTarget.targetScreen === ""
                active: root.targetItems.find(item => item.value === (GlobalConfig.utilities.clipboardTarget ?? "bar")) ?? root.targetItems[0]
                menuItems: root.targetItems
                onSelected: item => GlobalConfig.utilities.clipboardTarget = item.value
            }

            ToggleRow {
                text: qsTr("Bar status icon")
                subtext: qsTr("Show the clipboard icon in the bar status pill")
                checked: BarPlacements.placementOf("statusIcon:clipboard", monitorTarget.targetScreen) !== "off"
                onToggled: BarPlacements.setShown("statusIcon:clipboard", checked, monitorTarget.targetScreen)
            }

            StepperRow {
                label: qsTr("Max clipboard entries")
                subtext: qsTr("Number of copied items kept in history")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfgLauncher, setting: "clipboardMaxEntries" })
                value: root.cfgLauncher.clipboardMaxEntries
                from: 1
                to: 2048
                stepSize: 1
                onMoved: v => root.cfgLauncher.clipboardMaxEntries = v
            }

            ToggleRow {
                text: qsTr("Confirm clear")
                subtext: qsTr("Ask before clearing the clipboard history")
                enabled: monitorTarget.targetScreen === ""
                reset: ({ node: GlobalConfig.launcher, setting: "confirmClearClipboard" })
                checked: GlobalConfig.launcher.confirmClearClipboard
                onToggled: GlobalConfig.launcher.confirmClearClipboard = checked
            }
        }
    }
}
