pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).bar : GlobalConfig.bar

    title: qsTr("Clock")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
            extraNodes: [root.cfg.clock, root.cfg.popouts]
        }

        SettingsSection {
            ToggleRow {
                text: qsTr("Background")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.clock, setting: "background" })
                checked: root.cfg.clock.background
                onToggled: root.cfg.clock.background = checked
            }

            ToggleRow {
                text: qsTr("Show date")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.clock, setting: "showDate" })
                checked: root.cfg.clock.showDate
                onToggled: root.cfg.clock.showDate = checked
            }

            ToggleRow {
                text: qsTr("Show icon")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.clock, setting: "showIcon" })
                checked: root.cfg.clock.showIcon
                onToggled: root.cfg.clock.showIcon = checked
            }

            ToggleRow {
                text: qsTr("Show seconds")
                subtext: qsTr("Add a seconds line to the clock")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.clock, setting: "showSeconds" })
                checked: root.cfg.clock.showSeconds
                onToggled: root.cfg.clock.showSeconds = checked
            }

            ToggleRow {
                text: qsTr("Calendar popout")
                subtext: qsTr("Show a mini calendar when hovering the clock")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.popouts, setting: "clock" })
                checked: root.cfg.popouts.clock
                onToggled: root.cfg.popouts.clock = checked
            }
        }
    }
}
