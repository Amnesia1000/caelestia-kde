pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).dashboard : GlobalConfig.dashboard

    title: qsTr("Dashboard settings")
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
            firstGroup: true
            title: qsTr("Behavior & Visibility")
            enabled: root.cfg.enabled
            disabledReason: qsTr("Turn on Dashboard to change these.")

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Show on hover")
                subtext: qsTr("Reveal when the cursor reaches the screen edge")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "showOnHover" })
                checked: root.cfg.showOnHover
                onToggled: root.cfg.showOnHover = checked
            }

            StepperRow {
                label: qsTr("Hover trigger depth")
                subtext: qsTr("Distance in from the screen edge that opens the dashboard")
                enabled: root.cfg.showOnHover
                opacity: enabled ? 1 : 0.5
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "hoverThickness" })
                value: root.cfg.hoverThickness
                from: 1
                to: 100
                stepSize: 1
                onMoved: v => root.cfg.hoverThickness = v
            }

            StepperRow {
                label: qsTr("Hover trigger width")
                subtext: qsTr("How much of the top edge opens the dashboard, as a percentage of its width")
                enabled: root.cfg.showOnHover
                opacity: enabled ? 1 : 0.5
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "hoverWidth" })
                value: root.cfg.hoverWidth
                from: 10
                to: 100
                stepSize: 5
                onMoved: v => root.cfg.hoverWidth = v
            }

            StepperRow {
                label: qsTr("Drag threshold")
                subtext: qsTr("Pixels dragged before the dashboard opens")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "dragThreshold" })
                value: root.cfg.dragThreshold
                from: 0
                to: 200
                stepSize: 5
                onMoved: v => root.cfg.dragThreshold = v
            }
        }

        SettingsSection {
            title: qsTr("Extra Tabs")
            enabled: root.cfg.enabled
            disabledReason: qsTr("Turn on Dashboard to change these.")

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Weather")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "showWeather" })
                checked: root.cfg.showWeather
                onToggled: root.cfg.showWeather = checked
            }

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Notes")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "showNotes" })
                checked: root.cfg.showNotes
                onToggled: root.cfg.showNotes = checked
            }

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Terminal")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "showTerminal" })
                checked: root.cfg.showTerminal
                onToggled: root.cfg.showTerminal = checked
            }
        }
    }
}
