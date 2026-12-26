pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).bar : GlobalConfig.bar

    title: qsTr("Status icons")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
            extraNodes: [root.cfg.status]
        }

        SettingsSection {
            title: qsTr("Layout")

            NavRow {
                icon: "reorder"
                label: qsTr("Toggle & rearrange")
                status: qsTr("Rearranging moved to Toggle & rearrange")
                onClicked: root.nState.openSubPage("barComponents")
            }
        }

        SettingsSection {
            title: qsTr("Network")

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Wi-Fi")
                subtext: qsTr("Show the Wi-Fi icon alongside the network icon")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.status, setting: "showWifi" })
                checked: root.cfg.status.showWifi
                onToggled: root.cfg.status.showWifi = checked
            }
        }
    }
}
