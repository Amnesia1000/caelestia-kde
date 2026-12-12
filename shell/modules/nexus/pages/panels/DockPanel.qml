pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property list<MenuItem> positionItems: [
        MenuItem {
            property string value: "bottom"

            text: qsTr("Bottom")
        },
        MenuItem {
            property string value: "top"

            text: qsTr("Top")
        },
        MenuItem {
            property string value: "left"

            text: qsTr("Left")
        },
        MenuItem {
            property string value: "right"

            text: qsTr("Right")
        }
    ]

    readonly property list<MenuItem> alignmentItems: [
        MenuItem {
            property string value: "center"

            text: qsTr("Center")
        },
        MenuItem {
            property string value: "start"

            text: qsTr("Start")
        },
        MenuItem {
            property string value: "end"

            text: qsTr("End")
        }
    ]

    readonly property list<MenuItem> indicatorStyleItems: DockSharedSettings.indicatorStyleItems

    readonly property list<MenuItem> launchingStyleItems: DockSharedSettings.launchingStyleItems

    readonly property list<MenuItem> windowGroupingItems: DockSharedSettings.windowGroupingItems

    title: qsTr("Dock")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        SettingsSection {
            title: qsTr("General")

            ToggleRow {
                text: qsTr("Enable dock panel")
                subtext: qsTr("A dock of its own, separate from the taskbar")
                reset: ({ node: GlobalConfig.dockPanel, setting: "enabled" })
                checked: Config.dockPanel.enabled
                onToggled: GlobalConfig.dockPanel.enabled = checked
            }
        }

        SettingsSection {
            title: qsTr("Position & Alignment")

            SelectRow {
                label: qsTr("Screen edge")
                subtext: qsTr("Position of the floating dock on the screen")
                menuItems: root.positionItems
                active: {
                    for (let i = 0; i < root.positionItems.length; i++) {
                        if (root.positionItems[i].value === Config.dockPanel.position)
                            return root.positionItems[i];
                    }
                    return root.positionItems[0];
                }
                fallbackIcon: "dock_to_bottom"
                onSelected: item => GlobalConfig.dockPanel.position = item.value
            }

            SelectRow {
                label: qsTr("Alignment")
                subtext: qsTr("Placement along the chosen screen edge")
                menuItems: root.alignmentItems
                active: {
                    for (let i = 0; i < root.alignmentItems.length; i++) {
                        if (root.alignmentItems[i].value === Config.dockPanel.alignment)
                            return root.alignmentItems[i];
                    }
                    return root.alignmentItems[0];
                }
                fallbackIcon: "align_horizontal_center"
                onSelected: item => GlobalConfig.dockPanel.alignment = item.value
            }
        }

        SettingsSection {
            title: qsTr("Behavior & Visibility")

            ToggleRow {
                text: qsTr("Always visible")
                subtext: qsTr("Keep the dock visible on screen at all times instead of auto-hiding")
                reset: ({ node: GlobalConfig.dockPanel, setting: "persistent" })
                checked: Config.dockPanel.persistent
                onToggled: GlobalConfig.dockPanel.persistent = checked
            }

            ToggleRow {
                text: qsTr("Intelligent auto-hide")
                subtext: qsTr("Only hide the dock when an open window overlaps its area")
                reset: ({ node: GlobalConfig.dockPanel, setting: "dodgeWindows" })
                checked: Config.dockPanel.dodgeWindows
                enabled: !Config.dockPanel.persistent
                opacity: enabled ? 1.0 : 0.5
                onToggled: GlobalConfig.dockPanel.dodgeWindows = checked
            }

            ToggleRow {
                text: qsTr("Dodge focused window only")
                subtext: qsTr("Only hide when the focused window overlaps the dock")
                reset: ({ node: GlobalConfig.dockPanel, setting: "dodgeFocusedOnly" })
                checked: Config.dockPanel.dodgeFocusedOnly
                enabled: !Config.dockPanel.persistent && Config.dockPanel.dodgeWindows
                opacity: enabled ? 1.0 : 0.5
                onToggled: GlobalConfig.dockPanel.dodgeFocusedOnly = checked
            }

            ToggleRow {
                text: qsTr("Reveal on mouse hover")
                subtext: qsTr("Show the auto-hidden dock when hovering over the screen edge")
                reset: ({ node: GlobalConfig.dockPanel, setting: "showOnHover" })
                checked: Config.dockPanel.showOnHover
                enabled: !Config.dockPanel.persistent
                opacity: enabled ? 1.0 : 0.5
                onToggled: GlobalConfig.dockPanel.showOnHover = checked
            }

            StepperRow {
                label: qsTr("Hover reveal delay")
                subtext: qsTr("Milliseconds to wait before revealing the hidden dock on mouse hover")
                reset: ({ node: GlobalConfig.dockPanel, setting: "autoHideDelay" })
                value: Config.dockPanel.autoHideDelay
                from: 0
                to: 1000
                stepSize: 50
                enabled: !Config.dockPanel.persistent && Config.dockPanel.showOnHover
                opacity: enabled ? 1.0 : 0.5
                onMoved: v => GlobalConfig.dockPanel.autoHideDelay = v
            }

            StepperRow {
                label: qsTr("Drag threshold")
                subtext: qsTr("Pixels dragged across the edge before the dock reveals or hides")
                reset: ({ node: GlobalConfig.dockPanel, setting: "dragThreshold" })
                value: Config.dockPanel.dragThreshold
                from: 0
                to: 100
                stepSize: 5
                onMoved: v => GlobalConfig.dockPanel.dragThreshold = v
            }

            ToggleRow {
                text: qsTr("Reserve screen space")
                subtext: qsTr("Keep maximized windows out of the dock's area")
                reset: ({ node: GlobalConfig.dockPanel, setting: "reserveSpace" })
                checked: Config.dockPanel.reserveSpace
                onToggled: GlobalConfig.dockPanel.reserveSpace = checked
            }
        }

        SettingsSection {
            title: qsTr("Dimensions & Sizing")

            ToggleRow {
                text: qsTr("Island mode")
                subtext: qsTr("Detach the dock from screen edges into a floating island pill")
                reset: ({ node: GlobalConfig.dockPanel, setting: "islands" })
                checked: Config.dockPanel.islands
                onToggled: GlobalConfig.dockPanel.islands = checked
            }

            ToggleRow {
                text: qsTr("Fixed length")
                subtext: qsTr("Set a fixed panel length instead of sizing automatically to content")
                reset: ({ node: GlobalConfig.dockPanel, setting: "fixedLength" })
                checked: Config.dockPanel.fixedLength
                onToggled: GlobalConfig.dockPanel.fixedLength = checked
            }

            StepperRow {
                label: qsTr("Length percentage")
                subtext: qsTr("Length of the dock as a percentage of the screen edge")
                reset: ({ node: GlobalConfig.dockPanel, setting: "length" })
                value: Config.dockPanel.length
                from: 5
                to: 100
                stepSize: 5
                enabled: Config.dockPanel.fixedLength
                opacity: enabled ? 1.0 : 0.5
                onMoved: v => GlobalConfig.dockPanel.length = v
            }

            StepperRow {
                label: qsTr("Dock size")
                subtext: qsTr("Thickness of the dock")
                reset: ({ node: GlobalConfig.dockPanel, setting: "size" })
                value: Config.dockPanel.size
                from: 24
                to: 96
                stepSize: 2
                onMoved: v => GlobalConfig.dockPanel.size = v
            }

            StepperRow {
                label: qsTr("Floating distance")
                subtext: qsTr("Gap between the dock pill and the screen edge")
                reset: ({ node: GlobalConfig.dockPanel, setting: "floatingMargin" })
                value: Config.dockPanel.floatingMargin
                from: 0
                to: 48
                stepSize: 2
                onMoved: v => GlobalConfig.dockPanel.floatingMargin = v
            }

            StepperRow {
                label: qsTr("Inner padding")
                subtext: qsTr("Padding around icons inside the dock container")
                reset: ({ node: GlobalConfig.dockPanel, setting: "padding" })
                value: Config.dockPanel.padding
                from: 0
                to: 32
                stepSize: 2
                onMoved: v => GlobalConfig.dockPanel.padding = v
            }

            StepperRow {
                label: qsTr("Item spacing")
                subtext: qsTr("Distance between adjacent icons")
                reset: ({ node: GlobalConfig.dockPanel, setting: "spacing" })
                value: Config.dockPanel.spacing
                from: 2
                to: 24
                stepSize: 2
                onMoved: v => GlobalConfig.dockPanel.spacing = v
            }
        }

        SettingsSection {
            title: qsTr("Bar Dock")

            ToggleRow {
                text: qsTr("Background")
                subtext: qsTr("Render a solid background behind the bar dock")
                reset: ({ node: GlobalConfig.bar.dock, setting: "background" })
                checked: Config.bar.dock.background
                onToggled: GlobalConfig.bar.dock.background = checked
            }
        }

        SettingsSection {
            title: qsTr("Shared Settings")

            DockMultiRow {
                id: windowMgmtRow

                icon: "grid_view"
                label: qsTr("Window Management")
                subtext: qsTr("Grouping, workspace filtering, and hover previews")

                onSyncPair: fromDock => {
                    const src = fromDock === "bar" ? GlobalConfig.bar.dock : GlobalConfig.dockPanel;
                    const dst = fromDock === "bar" ? GlobalConfig.dockPanel : GlobalConfig.bar.dock;
                    dst.windowGrouping = src.windowGrouping;
                    dst.currentDesktopOnly = src.currentDesktopOnly;
                    dst.allMonitors = src.allMonitors;
                    dst.previewOnHover = src.previewOnHover;
                    dst.previewOnDesktop = src.previewOnDesktop;
                }

                SelectRow {
                    Layout.fillWidth: true
                    label: qsTr("Window grouping")
                    active: windowMgmtRow.activeConfig.windowGrouping === DockWindowGrouping.Ungrouped ? root.windowGroupingItems[2] : windowMgmtRow.activeConfig.windowGrouping === DockWindowGrouping.PinnedFirst ? root.windowGroupingItems[1] : root.windowGroupingItems[0]
                    menuItems: root.windowGroupingItems
                    fallbackIcon: "grid_view"
                    onSelected: item => windowMgmtRow.setSetting("windowGrouping", item.value, "")
                }

                ToggleRow {
                    Layout.fillWidth: true
                    text: qsTr("Filter by current desktop")
                    reset: ({ node: windowMgmtRow.activeGlobalConfig, setting: "currentDesktopOnly" })
                    checked: windowMgmtRow.activeConfig.currentDesktopOnly
                    onToggled: windowMgmtRow.setSetting("currentDesktopOnly", checked, "")
                }

                ToggleRow {
                    Layout.fillWidth: true
                    text: qsTr("Show apps from all monitors")
                    reset: ({ node: windowMgmtRow.activeGlobalConfig, setting: "allMonitors" })
                    checked: windowMgmtRow.activeConfig.allMonitors
                    onToggled: windowMgmtRow.setSetting("allMonitors", checked, "")
                }

                ToggleRow {
                    Layout.fillWidth: true
                    text: qsTr("Preview on hover")
                    reset: ({ node: windowMgmtRow.activeGlobalConfig, setting: "previewOnHover" })
                    checked: windowMgmtRow.activeConfig.previewOnHover
                    onToggled: windowMgmtRow.setSetting("previewOnHover", checked, "")
                }

                ToggleRow {
                    Layout.fillWidth: true
                    text: qsTr("Preview window on desktop")
                    reset: ({ node: windowMgmtRow.activeGlobalConfig, setting: "previewOnDesktop" })
                    checked: windowMgmtRow.activeConfig.previewOnDesktop
                    onToggled: windowMgmtRow.setSetting("previewOnDesktop", checked, "")
                }
            }

            DockMultiRow {
                id: iconsRow

                icon: "apps"
                label: qsTr("Icons & Launcher")
                subtext: qsTr("Icon sizing and launcher button")

                onSyncPair: fromDock => {
                    const src = fromDock === "bar" ? GlobalConfig.bar.dock : GlobalConfig.dockPanel;
                    const dst = fromDock === "bar" ? GlobalConfig.dockPanel : GlobalConfig.bar.dock;
                    dst.iconSize = src.iconSize;
                    if (fromDock === "bar")
                        dst.showLauncherIcon = src.showLauncher;
                    else
                        dst.showLauncher = src.showLauncherIcon;
                }

                StepperRow {
                    Layout.fillWidth: true
                    label: qsTr("Icon size")
                    reset: ({ node: iconsRow.activeGlobalConfig, setting: "iconSize" })
                    value: iconsRow.activeConfig.iconSize
                    from: 12
                    to: 72
                    stepSize: 2
                    onMoved: v => iconsRow.setSetting("iconSize", v, "")
                }

                ToggleRow {
                    Layout.fillWidth: true
                    text: qsTr("Show app launcher icon")
                    reset: ({ node: iconsRow.activeGlobalConfig, setting: iconsRow.isBarTarget ? "showLauncher" : "showLauncherIcon" })
                    checked: iconsRow.isBarTarget ? iconsRow.activeConfig.showLauncher : iconsRow.activeConfig.showLauncherIcon
                    onToggled: iconsRow.setSetting("showLauncherIcon", checked, "showLauncher")
                }
            }

            DockMultiRow {
                id: appearanceRow

                icon: "auto_awesome"
                label: qsTr("Appearance & Magnification")
                subtext: qsTr("Magnification, indicators, badges, and theme coloring")

                onSyncPair: fromDock => {
                    const src = fromDock === "bar" ? GlobalConfig.bar.dock : GlobalConfig.dockPanel;
                    const dst = fromDock === "bar" ? GlobalConfig.dockPanel : GlobalConfig.bar.dock;
                    dst.magnification = src.magnification;
                    dst.maxMagnification = src.maxMagnification;
                    dst.launchingStyle = src.launchingStyle;
                    dst.indicatorStyle = src.indicatorStyle;
                    dst.showBadges = src.showBadges;
                    dst.recolourIcons = src.recolourIcons;
                }

                ToggleRow {
                    Layout.fillWidth: true
                    text: qsTr("Icon magnification on hover")
                    reset: ({ node: appearanceRow.activeGlobalConfig, setting: "magnification" })
                    checked: appearanceRow.activeConfig.magnification
                    onToggled: appearanceRow.setSetting("magnification", checked, "")
                }

                StepperRow {
                    Layout.fillWidth: true
                    label: qsTr("Maximum magnification")
                    reset: ({ node: appearanceRow.activeGlobalConfig, setting: "maxMagnification" })
                    value: appearanceRow.activeConfig.maxMagnification
                    from: 1.1
                    to: 1.8
                    stepSize: 0.05
                    enabled: appearanceRow.activeConfig.magnification
                    opacity: enabled ? 1.0 : 0.5
                    onMoved: v => appearanceRow.setSetting("maxMagnification", v, "")
                }

                SelectRow {
                    Layout.fillWidth: true
                    label: qsTr("Launch animation style")
                    menuItems: root.launchingStyleItems
                    active: {
                        for (let i = 0; i < root.launchingStyleItems.length; i++) {
                            if (root.launchingStyleItems[i].value === (appearanceRow.activeConfig.launchingStyle || "circle"))
                                return root.launchingStyleItems[i];
                        }
                        return root.launchingStyleItems[0];
                    }
                    fallbackIcon: "motion_photos_on"
                    onSelected: item => appearanceRow.setSetting("launchingStyle", item.value, "")
                }

                SelectRow {
                    Layout.fillWidth: true
                    label: qsTr("Running indicator style")
                    menuItems: root.indicatorStyleItems
                    active: {
                        for (let i = 0; i < root.indicatorStyleItems.length; i++) {
                            if (root.indicatorStyleItems[i].value === (appearanceRow.activeConfig.indicatorStyle || "pill"))
                                return root.indicatorStyleItems[i];
                        }
                        return root.indicatorStyleItems[0];
                    }
                    fallbackIcon: "more_horiz"
                    onSelected: item => appearanceRow.setSetting("indicatorStyle", item.value, "")
                }

                ToggleRow {
                    Layout.fillWidth: true
                    text: qsTr("Show unread badges")
                    reset: ({ node: appearanceRow.activeGlobalConfig, setting: "showBadges" })
                    checked: appearanceRow.activeConfig.showBadges
                    onToggled: appearanceRow.setSetting("showBadges", checked, "")
                }

                ToggleRow {
                    Layout.fillWidth: true
                    text: qsTr("Recolor icons")
                    reset: ({ node: appearanceRow.activeGlobalConfig, setting: "recolourIcons" })
                    checked: appearanceRow.activeConfig.recolourIcons
                    onToggled: appearanceRow.setSetting("recolourIcons", checked, "")
                }
            }

            DockMultiRow {
                id: labelsRow

                icon: "label"
                label: qsTr("Labels")
                subtext: qsTr("Display text label next to each dock application icon")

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
                    onSelected: item => labelsRow.setSetting("labelMode", item.value, "")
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
                    onMoved: v => labelsRow.setSetting("labelSize", Math.round(v), "")
                }

                ToggleRow {
                    Layout.fillWidth: true
                    enabled: labelsRow.activeConfig.labelMode !== "none"
                    opacity: enabled ? 1.0 : 0.5
                    text: qsTr("Fixed label width")
                    reset: ({ node: labelsRow.activeGlobalConfig, setting: "fixedLabelWidth" })
                    checked: labelsRow.activeConfig.fixedLabelWidth
                    onToggled: labelsRow.setSetting("fixedLabelWidth", checked, "")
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
                    onMoved: v => labelsRow.setSetting("labelWidth", Math.round(v), "")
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
                    onMoved: v => labelsRow.setSetting("maxLabelWidth", Math.round(v), "")
                }
            }
        }
    }
}
