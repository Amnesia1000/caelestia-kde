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

ShellRoot {
    id: root

    FloatingWindow {
        id: testWindow

        title: qsTr("Dock MultiRow Test")
        visible: true
        implicitWidth: 680
        implicitHeight: 720
        color: Colours.palette.m3surface

        onClosed: Qt.quit()

        Flickable {
            anchors.fill: parent
            anchors.margins: Tokens.padding.large
            contentWidth: width
            contentHeight: contentColumn.implicitHeight
            clip: true

            ColumnLayout {
                id: contentColumn

                width: parent.width
                spacing: Tokens.spacing.large

                SettingsSection {
                    firstGroup: true
                    title: qsTr("Dock Multi-Setting Row Prototype")
                    description: qsTr("Switch between Panel and Bar inside each row to configure them individually or sync settings.")

                    DockMultiRow {
                        id: labelsRow

                        icon: "label"
                        label: qsTr("Labels")
                        subtext: qsTr("Application labels beside dock icons (%1)").arg(isBarTarget ? qsTr("Bar Dock") : qsTr("Dock Panel"))

                        onSyncPair: fromDock => {
                            const src = fromDock === "bar" ? GlobalConfig.bar.dock : GlobalConfig.dockPanel;
                            const dst = fromDock === "bar" ? GlobalConfig.dockPanel : GlobalConfig.bar.dock;
                            dst.labelMode = src.labelMode;
                            dst.labelSize = src.labelSize;
                            dst.fixedLabelWidth = src.fixedLabelWidth;
                            dst.labelWidth = src.labelWidth;
                            dst.maxLabelWidth = src.maxLabelWidth;
                        }

                        SelectRow {
                            Layout.fillWidth: true
                            label: qsTr("Show labels")
                            menuItems: DockSharedSettings.labelModeItems
                            active: {
                                for (let i = 0; i < DockSharedSettings.labelModeItems.length; i++) {
                                    if (DockSharedSettings.labelModeItems[i].value === labelsRow.activeConfig.labelMode)
                                        return DockSharedSettings.labelModeItems[i];
                                }
                                return DockSharedSettings.labelModeItems[0];
                            }
                            fallbackIcon: "label"
                            onSelected: item => labelsRow.activeGlobalConfig.labelMode = item.value
                        }

                        StepperRow {
                            Layout.fillWidth: true
                            visible: labelsRow.activeConfig.labelMode !== "none"
                            label: qsTr("Label size")
                            reset: ({ node: labelsRow.activeGlobalConfig, setting: "labelSize" })
                            value: labelsRow.activeConfig.labelSize
                            from: 8
                            to: 32
                            stepSize: 1
                            onMoved: v => labelsRow.activeGlobalConfig.labelSize = Math.round(v)
                        }

                        ToggleRow {
                            Layout.fillWidth: true
                            enabled: labelsRow.activeConfig.labelMode !== "none"
                            opacity: enabled ? 1.0 : 0.5
                            text: qsTr("Fixed label width")
                            reset: ({ node: labelsRow.activeGlobalConfig, setting: "fixedLabelWidth" })
                            checked: labelsRow.activeConfig.fixedLabelWidth
                            onToggled: labelsRow.activeGlobalConfig.fixedLabelWidth = checked
                        }

                        StepperRow {
                            Layout.fillWidth: true
                            visible: labelsRow.activeConfig.labelMode !== "none" && labelsRow.activeConfig.fixedLabelWidth
                            label: qsTr("Label width")
                            reset: ({ node: labelsRow.activeGlobalConfig, setting: "labelWidth" })
                            value: labelsRow.activeConfig.labelWidth
                            from: 40
                            to: 300
                            stepSize: 10
                            onMoved: v => labelsRow.activeGlobalConfig.labelWidth = Math.round(v)
                        }

                        StepperRow {
                            Layout.fillWidth: true
                            visible: labelsRow.activeConfig.labelMode !== "none" && !labelsRow.activeConfig.fixedLabelWidth
                            label: qsTr("Maximum label width")
                            reset: ({ node: labelsRow.activeGlobalConfig, setting: "maxLabelWidth" })
                            value: labelsRow.activeConfig.maxLabelWidth
                            from: 40
                            to: 400
                            stepSize: 10
                            onMoved: v => labelsRow.activeGlobalConfig.maxLabelWidth = Math.round(v)
                        }
                    }

                    DockMultiRow {
                        id: windowMgmtRow

                        icon: "grid_view"
                        label: qsTr("Window Management")
                        subtext: qsTr("Grouping, filtering, and hover previews (%1)").arg(isBarTarget ? qsTr("Bar Dock") : qsTr("Dock Panel"))

                        onSyncPair: fromDock => {
                            const src = fromDock === "bar" ? GlobalConfig.bar.dock : GlobalConfig.dockPanel;
                            const dst = fromDock === "bar" ? GlobalConfig.dockPanel : GlobalConfig.bar.dock;
                            dst.windowGrouping = src.windowGrouping;
                            dst.currentDesktopOnly = src.currentDesktopOnly;
                            dst.allMonitors = src.allMonitors;
                            dst.previewOnHover = src.previewOnHover;
                        }

                        SelectRow {
                            Layout.fillWidth: true
                            label: qsTr("Window grouping")
                            menuItems: DockSharedSettings.windowGroupingItems
                            active: windowMgmtRow.activeConfig.windowGrouping === DockWindowGrouping.Ungrouped
                                ? DockSharedSettings.windowGroupingItems[2]
                                : windowMgmtRow.activeConfig.windowGrouping === DockWindowGrouping.PinnedFirst
                                ? DockSharedSettings.windowGroupingItems[1]
                                : DockSharedSettings.windowGroupingItems[0]
                            onSelected: item => windowMgmtRow.activeGlobalConfig.windowGrouping = item.value
                        }

                        ToggleRow {
                            Layout.fillWidth: true
                            text: qsTr("Filter by current desktop")
                            reset: ({ node: windowMgmtRow.activeGlobalConfig, setting: "currentDesktopOnly" })
                            checked: windowMgmtRow.activeConfig.currentDesktopOnly
                            onToggled: windowMgmtRow.activeGlobalConfig.currentDesktopOnly = checked
                        }

                        ToggleRow {
                            Layout.fillWidth: true
                            text: qsTr("Show apps from all monitors")
                            reset: ({ node: windowMgmtRow.activeGlobalConfig, setting: "allMonitors" })
                            checked: windowMgmtRow.activeConfig.allMonitors
                            onToggled: windowMgmtRow.activeGlobalConfig.allMonitors = checked
                        }

                        ToggleRow {
                            Layout.fillWidth: true
                            text: qsTr("Preview on hover")
                            reset: ({ node: windowMgmtRow.activeGlobalConfig, setting: "previewOnHover" })
                            checked: windowMgmtRow.activeConfig.previewOnHover
                            onToggled: windowMgmtRow.activeGlobalConfig.previewOnHover = checked
                        }
                    }
                }
            }
        }
    }
}
