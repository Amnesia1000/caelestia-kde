pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.utils
import qs.modules.bar
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).bar : GlobalConfig.bar

    title: qsTr("Dock")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
        }

        SettingsSection {
            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Enable component")
                checked: BarPlacements.placementOf("dock", monitorTarget.targetScreen) !== "off"
                reset: ({
                    customGet: () => BarPlacements.placementOf("dock", monitorTarget.targetScreen) !== "off",
                    customDef: true,
                    customSet: v => BarPlacements.setShown("dock", v, monitorTarget.targetScreen)
                })
                onToggled: BarPlacements.setShown("dock", checked, monitorTarget.targetScreen)
            }

            RelatedRow {
                nState: root.nState
                pageKey: "dockPanel"
                subPage: "dockPanel"
                icon: "dock_to_bottom"
                label: qsTr("Dock settings")
                status: qsTr("Configure dock panel, bar dock, and shared options")
            }
        }
    }
}
