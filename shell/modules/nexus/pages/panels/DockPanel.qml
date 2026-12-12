pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.bar
import qs.modules.nexus.common

PageBase {
    id: root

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

        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.medium
            spacing: Tokens.spacing.medium

            DockToggleCard {
                icon: "dock_to_bottom"
                title: qsTr("Dock Panel")
                subtitle: qsTr("Independent floating dock panel")
                active: Config.dockPanel.enabled
                onToggled: GlobalConfig.dockPanel.enabled = !Config.dockPanel.enabled

                IconButton {
                    id: panelSettingsBtn

                    Layout.alignment: Qt.AlignVCenter
                    icon: "settings"
                    type: IconButton.Tonal
                    onClicked: root.nState.openSubPage("dockPanelSettings")

                    Tooltip {
                        target: panelSettingsBtn
                        text: qsTr("Dock panel settings")
                    }
                }
            }

            DockToggleCard {
                icon: "toolbar"
                title: qsTr("Bar Dock")
                subtitle: qsTr("Embedded dock inside the taskbar")
                active: BarPlacements.placementOf("dock") !== "off"
                onToggled: BarPlacements.setShown("dock", BarPlacements.placementOf("dock") === "off")

                IconButton {
                    id: barBgBtn

                    Layout.alignment: Qt.AlignVCenter
                    icon: "format_color_fill"
                    type: IconButton.Tonal
                    isToggle: true
                    checked: Config.bar.dock.background
                    onClicked: GlobalConfig.bar.dock.background = !Config.bar.dock.background

                    Tooltip {
                        target: barBgBtn
                        text: qsTr("Bar dock background")
                    }
                }
            }
        }

        SettingsSection {
            title: qsTr("Shared Settings")

            DockMultiRow {
                id: windowMgmtRow

                icon: "grid_view"
                label: qsTr("Window Management")
                subtext: qsTr("Grouping, workspace filtering, and hover previews")
                resetProperties: ["windowGrouping", "currentDesktopOnly", "allMonitors", "previewOnHover", "previewOnDesktop"]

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
                resetProperties: ["iconSize", { panel: "showLauncherIcon", bar: "showLauncher" }]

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
                resetProperties: ["magnification", "maxMagnification", "launchingStyle", "indicatorStyle", "showBadges", "recolourIcons"]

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
                resetProperties: ["labelMode", "labelSize", "fixedLabelWidth", "labelWidth", "maxLabelWidth"]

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

            ToggleRow {
                text: qsTr("Sync pinned apps")
                subtext: qsTr("Share the same pinned applications list between Dock Panel and Bar Dock")
                reset: ({ node: GlobalConfig.dockPanel, setting: "syncPinnedApps" })
                checked: Config.dockPanel.syncPinnedApps
                onToggled: GlobalConfig.dockPanel.syncPinnedApps = checked
            }
        }
    }

    component DockToggleCard: StyledRect {
        id: card

        required property string icon
        required property string title
        required property string subtitle
        required property bool active

        default property alias trailing: cardRow.data

        signal toggled

        Layout.fillWidth: true
        implicitHeight: cardRow.implicitHeight + Tokens.padding.large * 2
        radius: Tokens.rounding.large
        color: card.active ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer
        border.width: card.active ? 2 : 1
        border.color: card.active ? Colours.palette.m3secondary : Colours.palette.m3surfaceVariant

        StateLayer {
            radius: card.radius
            onClicked: card.toggled()
        }

        RowLayout {
            id: cardRow

            anchors.fill: parent
            anchors.margins: Tokens.padding.large
            spacing: Tokens.spacing.large

            StyledRect {
                Layout.preferredWidth: Tokens.sizes.launcher.itemHeight
                Layout.preferredHeight: Tokens.sizes.launcher.itemHeight
                radius: Tokens.rounding.full
                color: card.active ? Colours.palette.m3secondary : Colours.palette.m3surfaceContainerHigh

                MaterialIcon {
                    anchors.centerIn: parent
                    text: card.icon
                    fontStyle: Tokens.font.icon.large
                    color: card.active ? Colours.palette.m3onSecondary : Colours.palette.m3onSurfaceVariant
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall

                StyledText {
                    Layout.fillWidth: true
                    text: card.title
                    font: Tokens.font.title.small
                    color: card.active ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                }

                StyledText {
                    Layout.fillWidth: true
                    text: card.subtitle
                    font: Tokens.font.body.medium
                    color: card.active ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                }
            }

            MaterialIcon {
                Layout.alignment: Qt.AlignVCenter
                visible: card.active
                text: "check"
                color: Colours.palette.m3onSecondaryContainer
                fontStyle: Tokens.font.icon.large
            }
        }

        Behavior on color {
            CAnim {}
        }
    }
}
