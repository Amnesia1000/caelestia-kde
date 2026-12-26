pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Components
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property list<MenuItem> alignmentItems: [
        MenuItem {
            property int value: 0

            text: qsTr("Left")
        },
        MenuItem {
            property int value: 1

            text: qsTr("Center")
        },
        MenuItem {
            property int value: 2

            text: qsTr("Right")
        }
    ]

    readonly property list<MenuItem> musicStyles: [
        MenuItem {
            property string value: "classic"

            text: qsTr("Classic orb and bottom bars")
        },
        MenuItem {
            property string value: "circular"

            text: qsTr("Orb with circular bars")
        },
        MenuItem {
            property string value: "record"

            text: qsTr("Vinyl record with circular bars")
        }
    ]

    readonly property list<MenuItem> visualizerProfiles: [
        MenuItem {
            property string value: "double_reversed"

            text: qsTr("Double reversed")
        },
        MenuItem {
            property string value: "user"

            text: qsTr("User defined")
        },
        MenuItem {
            property string value: "single"

            text: qsTr("Single")
        },
        MenuItem {
            property string value: "circle"

            text: qsTr("Circle")
        }
    ]

    readonly property list<MenuItem> visualizerEngines: [
        MenuItem {
            property string value: "auto"

            text: qsTr("Auto")
        },
        MenuItem {
            property string value: "quickshell"

            text: qsTr("Quickshell")
        },
        MenuItem {
            property string value: "plasma"

            text: qsTr("Plasma")
        }
    ]

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).background : GlobalConfig.background

    readonly property bool usesBuiltInVisualizer: root.cfg.visualiser.engine === "quickshell" || (root.cfg.visualiser.engine !== "plasma" && !root.cfg.disableQuickshellDesktop && (root.cfg.wallpaperEnabled || !PlasmaWidgets.hasVisualizer))
    readonly property bool visualizerAvailable: usesBuiltInVisualizer ? Audio.cava !== null : (PlasmaWidgets.hasVisualizer && (root.cfg.visualiser.engine === "plasma" || !root.cfg.wallpaperEnabled))
    readonly property bool hasMediaShapes: Object.values(DesktopLayout.widgets).some(widget => widget.type === "shapes")

    isSubPage: true
    title: qsTr("Desktop Addons")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
            extraNodes: [root.cfg.desktopClock, root.cfg.desktopLyrics, root.cfg.visualiser, root.cfg.musicSnowfall, root.cfg.desktopShapes]
        }

        SettingsSection {
            title: qsTr("Desktop clock")
            Layout.fillWidth: true
            enabled: !root.cfg.disableQuickshellDesktop
            disabledReason: qsTr("Turn off Disable Quickshell desktop to use desktop addons.")
            spacing: 0

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Invert colors")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.desktopClock, setting: "invertColors" })
                checked: root.cfg.desktopClock.invertColors
                onToggled: root.cfg.desktopClock.invertColors = checked
            }
        }

        SettingsSection {
            title: qsTr("Desktop lyrics")
            enabled: !root.cfg.disableQuickshellDesktop
            disabledReason: qsTr("Turn off Disable Quickshell desktop to use desktop addons.")

            SelectRow {
                Layout.fillWidth: true
                label: qsTr("Alignment")
                active: {
                    for (let i = 0; i < root.alignmentItems.length; i++) {
                        if (root.alignmentItems[i].value === root.cfg.desktopLyrics.alignment)
                            return root.alignmentItems[i];
                    }
                    return root.alignmentItems[1];
                }
                menuItems: root.alignmentItems
                onSelected: item => root.cfg.desktopLyrics.alignment = item.value
            }

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Invert colors")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.desktopLyrics, setting: "invertColors" })
                checked: root.cfg.desktopLyrics.invertColors
                onToggled: root.cfg.desktopLyrics.invertColors = checked
            }

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Auto-hide lyrics")
                subtext: qsTr("Hide lyrics when a window is open")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.desktopLyrics, setting: "autoHide" })
                checked: root.cfg.desktopLyrics.autoHide
                onToggled: root.cfg.desktopLyrics.autoHide = checked
            }
        }

        SettingsSection {
            title: qsTr("Visualizer")

            action: SectionAction {
                text: qsTr("Troubleshooting")
                onClicked: Qt.openUrlExternally("https://github.com/caelestia-kde/caelestia/blob/main/docs/TROUBLESHOOTING.md#79-desktop-audio-visualizer")
            }

            ToggleRow {
                Layout.fillWidth: true
                enabled: root.visualizerAvailable
                opacity: enabled ? 1 : 0.5
                text: qsTr("Enable Visualizer")
                subtext: root.usesBuiltInVisualizer
                    ? qsTr("Show audio bars over the built-in wallpaper")
                    : qsTr("Show audio visualizer on desktop")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.visualiser, setting: "enabled" })
                checked: root.cfg.visualiser.enabled
                onToggled: {
                    if (monitorTarget.targetScreen === "")
                        PlasmaWidgets.setWidgetEnabled("visualizer", checked);
                    else
                        root.cfg.visualiser.enabled = checked;
                }
            }

            SelectRow {
                Layout.fillWidth: true
                visible: root.usesBuiltInVisualizer && !root.cfg.disableQuickshellDesktop
                enabled: root.visualizerAvailable && root.cfg.visualiser.enabled && root.hasMediaShapes
                opacity: enabled ? 1 : 0.5
                label: qsTr("Music visualizer style")
                subtext: root.hasMediaShapes
                    ? qsTr("Choose a style for the desktop visualizer")
                    : qsTr("Add a Media Shapes widget to use circular styles")
                menuItems: root.musicStyles
                active: !root.cfg.visualiser.immersiveMusic ? root.musicStyles[0]
                    : root.cfg.visualiser.vinylRecord ? root.musicStyles[2] : root.musicStyles[1]
                onSelected: item => {
                    root.cfg.visualiser.vinylRecord = item.value === "record";
                    root.cfg.visualiser.immersiveMusic = item.value !== "classic";
                }
            }

            SliderRow {
                Layout.fillWidth: true
                visible: root.usesBuiltInVisualizer && !root.cfg.disableQuickshellDesktop
                enabled: root.visualizerAvailable && root.cfg.visualiser.enabled
                opacity: enabled ? 1 : 0.5
                label: qsTr("Center gap")
                subtext: qsTr("Space left between the two halves of the visualizer")
                valueLabel: qsTr("%1%").arg(Math.round(value * 100))
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.visualiser, setting: "centerGap" })
                value: root.cfg.visualiser.centerGap
                onMoved: v => root.cfg.visualiser.centerGap = v
            }

            SelectRow {
                Layout.fillWidth: true
                enabled: root.visualizerAvailable && root.cfg.visualiser.enabled
                opacity: enabled ? 1 : 0.5
                label: qsTr("Engine")
                subtext: qsTr("Choose which visualizer renderer to use")
                menuItems: root.visualizerEngines
                active: {
                    for (let i = 0; i < root.visualizerEngines.length; i++) {
                        if (root.visualizerEngines[i].value === (root.cfg.visualiser.engine || "auto"))
                            return root.visualizerEngines[i];
                    }
                    return root.visualizerEngines[0];
                }
                onSelected: item => root.cfg.visualiser.engine = item.value
            }

            SelectRow {
                Layout.fillWidth: true
                enabled: root.visualizerAvailable && root.cfg.visualiser.enabled
                opacity: enabled ? 1 : 0.5
                visible: !root.usesBuiltInVisualizer
                label: qsTr("Profile")
                subtext: qsTr("Visualizer layout and style preset")
                menuItems: root.visualizerProfiles
                active: {
                    for (let i = 0; i < root.visualizerProfiles.length; i++) {
                        if (root.visualizerProfiles[i].value === (root.cfg.visualiser.profile || "double_reversed"))
                            return root.visualizerProfiles[i];
                    }
                    return root.visualizerProfiles[0];
                }
                onSelected: item => {
                    if (monitorTarget.targetScreen === "")
                        PlasmaWidgets.setVisualizerProfile(item.value);
                    else
                        root.cfg.visualiser.profile = item.value;
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                enabled: root.visualizerAvailable && root.cfg.visualiser.enabled
                opacity: enabled ? 1 : 0.5
                text: qsTr("Auto-hide visualizer")
                subtext: qsTr("Hide visualizer when a window is maximized on active workspace")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.visualiser, setting: "autoHide" })
                checked: root.cfg.visualiser.autoHide
                onToggled: root.cfg.visualiser.autoHide = checked
            }

            ToggleRow {
                Layout.fillWidth: true
                enabled: root.visualizerAvailable && root.cfg.visualiser.enabled && root.cfg.visualiser.autoHide
                opacity: enabled ? 1 : 0.5
                text: qsTr("Hide on all monitors")
                subtext: qsTr("Also hide on all other monitors if disabled by a window")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.visualiser, setting: "hideOnAllMonitors" })
                checked: root.cfg.visualiser.hideOnAllMonitors
                onToggled: root.cfg.visualiser.hideOnAllMonitors = checked
            }

            SettingsRow {
                Layout.fillWidth: true
                enabled: root.visualizerAvailable && root.cfg.visualiser.enabled
                opacity: enabled ? 1 : 0.5
                icon: "info"
                wrapSubtext: true
                visible: !root.usesBuiltInVisualizer
                label: qsTr("Configure Visualizer")
                subtext: qsTr("Right-click the desktop, choose Edit Plasma Widgets, then right-click the visualizer and choose Configure")
            }
        }

        SettingsSection {
            title: qsTr("Music snowfall")
            Layout.fillWidth: true
            spacing: 0

            ToggleRow {
                Layout.fillWidth: true
                enabled: !root.cfg.disableQuickshellDesktop
                opacity: enabled ? 1 : 0.5
                text: qsTr("Enable music snowfall")
                subtext: qsTr("Show falling particles on the desktop while music is playing")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.musicSnowfall, setting: "enabled" })
                checked: root.cfg.musicSnowfall.enabled
                onToggled: root.cfg.musicSnowfall.enabled = checked
            }
        }

        SettingsSection {
            title: qsTr("Media shapes")
            Layout.fillWidth: true
            enabled: !root.cfg.disableQuickshellDesktop
            disabledReason: qsTr("Turn off Disable Quickshell desktop to use desktop addons.")
            spacing: 0

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Auto-hide media shapes")
                subtext: qsTr("Hide media shapes when a window is open")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.desktopShapes, setting: "autoHide" })
                checked: root.cfg.desktopShapes.autoHide
                onToggled: root.cfg.desktopShapes.autoHide = checked
            }
        }
    }
}
