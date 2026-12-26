pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).utilities : GlobalConfig.utilities
    readonly property bool drawerEnabled: root.cfg.enabled
    readonly property bool quickTogglesEnabled: root.drawerEnabled && root.cfg.showQuickToggles

    title: qsTr("Quick toggle panel")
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
            title: qsTr("Trigger")

            ToggleRow {
                text: qsTr("Enabled")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "enabled" })
                checked: root.cfg.enabled
                onToggled: root.cfg.enabled = checked
            }

            ToggleRow {
                Layout.fillWidth: true
                enabled: root.drawerEnabled
                text: qsTr("Show on hover")
                subtext: qsTr("Reveal when the cursor reaches the screen edge")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "showOnHover" })
                checked: root.cfg.showOnHover
                onToggled: root.cfg.showOnHover = checked
            }

            StepperRow {
                Layout.fillWidth: true
                label: qsTr("Hover trigger depth")
                subtext: qsTr("Distance in from the screen edge that opens the quick toggles")
                enabled: root.drawerEnabled && root.cfg.showOnHover
                opacity: enabled ? 1 : 0.5
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "hoverThickness" })
                value: root.cfg.hoverThickness
                from: 1
                to: 100
                stepSize: 1
                onMoved: v => root.cfg.hoverThickness = v
            }

            StepperRow {
                Layout.fillWidth: true
                label: qsTr("Hover trigger width")
                subtext: qsTr("How much of that edge opens the quick toggles, as a percentage of their width")
                enabled: root.drawerEnabled && root.cfg.showOnHover
                opacity: enabled ? 1 : 0.5
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "hoverWidth" })
                value: root.cfg.hoverWidth
                from: 10
                to: 100
                stepSize: 5
                onMoved: v => root.cfg.hoverWidth = v
            }

            StepperRow {
                Layout.fillWidth: true
                label: qsTr("Drag threshold")
                subtext: qsTr("Pixels dragged before the quick toggle opens")
                enabled: root.drawerEnabled
                opacity: enabled ? 1 : 0.5
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "dragThreshold" })
                value: root.cfg.dragThreshold
                from: 0
                to: 200
                stepSize: 5
                onMoved: v => root.cfg.dragThreshold = v
            }
        }

        SettingsSection {
            title: qsTr("Panel content")
            enabled: root.drawerEnabled
            disabledReason: qsTr("Turn on Enabled above to change these.")

            ToggleRow {
                text: qsTr("Screen Capture")
                subtext: qsTr("Show the screen capture card")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "showScreenRecorder" })
                checked: root.cfg.showScreenRecorder
                onToggled: root.cfg.showScreenRecorder = checked
            }

            ToggleRow {
                text: qsTr("GIF Recorder")
                subtext: qsTr("Show the Record GIF option in the recorder menu")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "showGifRecorder" })
                checked: root.cfg.showGifRecorder
                onToggled: root.cfg.showGifRecorder = checked
            }

            ToggleRow {
                text: qsTr("Quick Share")
                subtext: qsTr("Show the Quick Share card while it is enabled")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "showQuickShare" })
                checked: root.cfg.showQuickShare
                onToggled: root.cfg.showQuickShare = checked
            }

            ToggleRow {
                text: qsTr("Quick Toggles")
                subtext: qsTr("Show the Quick Toggles card")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "showQuickToggles" })
                checked: root.cfg.showQuickToggles
                onToggled: root.cfg.showQuickToggles = checked
            }
        }

        SettingsSection {
            title: qsTr("Quick toggles")
            enabled: root.quickTogglesEnabled
            disabledReason: root.drawerEnabled ? qsTr("Turn on Quick Toggles above to change these.") : qsTr("Turn on Enabled above to change these.")
            description: qsTr("Drag a row to change its order. Use the switch to show or hide a toggle in the panel.")

            action: SectionAction {
                visible: root.quickTogglesEnabled && !QuickToggleRegistry.isDefault
                text: qsTr("Reset to defaults")
                onClicked: QuickToggleRegistry.resetToDefaults()
            }

            StepperRow {
                label: qsTr("Toggles per page")
                subtext: qsTr("Entries shown on each page of the drawer")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "quickTogglesPerPage" })
                value: root.cfg.quickTogglesPerPage ?? 6
                from: 2
                to: 12
                stepSize: 1
                onMoved: value => root.cfg.quickTogglesPerPage = Math.round(value)
            }

            ListEditor {
                id: toggles

                function labelFor(item: var): string {
                    return item.label;
                }

                function toggledFor(item: var): bool {
                    return item.enabled;
                }

                function disabledFor(item: var): bool {
                    return !item.available;
                }

                function subtextFor(item: var): string {
                    if (!item.available)
                        return qsTr("%1 · %2").arg(item.group).arg(item.unavailableReason);
                    return item.group;
                }

                allowRemove: false
                allowToggle: true
                values: QuickToggleRegistry.entries
                onItemMoved: (from, to) => QuickToggleRegistry.move(from, to)
                onItemToggled: (index, checked) => {
                    const entry = QuickToggleRegistry.entries[index];
                    if (entry && entry.available)
                        QuickToggleRegistry.setEnabled(entry.id, checked);
                }

                leadingComponent: Component {
                    MaterialIcon {
                        property var modelData: null
                        property int itemIndex: -1

                        text: modelData?.icon ?? "toggle_on"
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.medium
                    }
                }
            }
        }
    }
}
