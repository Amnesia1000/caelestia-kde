pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property list<MenuItem> positionItems: [
        MenuItem {
            property string value: "top"

            text: qsTr("Top")
        },
        MenuItem {
            property string value: "bottom"

            text: qsTr("Bottom")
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

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).bar : GlobalConfig.bar

    readonly property list<ShellScreen> perMonitorRows: {
        if (Screens.screens.length > 1)
            return Screens.screens;
        return Screens.screens.filter(s => GlobalConfig.forScreen(s.name).bar.overrides.includes("excludedScreens"));
    }

    function itemForPosition(pos: string): MenuItem {
        for (let i = 0; i < root.positionItems.length; i++) {
            if (root.positionItems[i].value === pos)
                return root.positionItems[i];
        }
        return root.positionItems[0];
    }

    function resetScreenPositionOverrides(): void {
        for (let i = 0; i < Quickshell.screens.length; i++)
            GlobalConfig.forScreen(Quickshell.screens[i].name).bar.resetOption("position");
    }

    function sameStringList(a: var, b: var): bool {
        if (a.length !== b.length)
            return false;
        for (let i = 0; i < a.length; i++) {
            if (a[i] !== b[i])
                return false;
        }
        return true;
    }

    function barShownOn(screenName: string): bool {
        return !Strings.testRegexList(GlobalConfig.forScreen(screenName).bar.excludedScreens, screenName);
    }

    // excludedScreens is the shell's own source of truth for bar visibility.
    // The switch writes a per-screen override, so toggling one monitor leaves
    // the global list and every other monitor untouched.
    function setBarShownOn(screenName: string, shown: bool): void {
        const config = GlobalConfig.forScreen(screenName).bar;
        if (root.barShownOn(screenName) === shown)
            return;

        const globalList = GlobalConfig.bar.excludedScreens ?? [];
        const list = Array.from(globalList).filter(pattern => !Strings.testRegex(pattern, screenName));
        if (!shown)
            list.push(screenName);

        if (root.sameStringList(list, globalList))
            config.resetOption("excludedScreens");
        else
            config.excludedScreens = list;
    }

    title: qsTr("Taskbar")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
            extraNodes: [root.cfg.scrollActions]
        }

        SettingsSection {
            title: qsTr("Behavior")

            ToggleRow {
                text: qsTr("Persistent")
                subtext: qsTr("Keep the bar visible at all times")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "persistent" })
                checked: root.cfg.persistent
                onToggled: root.cfg.persistent = checked
            }

            ToggleRow {
                text: qsTr("Island mode")
                subtext: qsTr("Detach the bar from screen edges into a floating island pill")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "islands" })
                checked: root.cfg.islands
                onToggled: root.cfg.islands = checked
            }

            SliderRow {
                label: qsTr("Widget background opacity")
                valueLabel: Math.round(value * 100) + "%"
                value: root.cfg.widgetBackgroundOpacity
                onMoved: value => root.cfg.widgetBackgroundOpacity = value
            }

            ToggleRow {
                text: qsTr("Rounded rectangle widgets")
                subtext: qsTr("Use rounded rectangles instead of pill shapes for bar widget containers")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "roundedWidgets" })
                checked: root.cfg.roundedWidgets
                onToggled: root.cfg.roundedWidgets = checked
            }

            ToggleRow {
                text: qsTr("Dodge windows")
                subtext: qsTr("Retract the bar while a window covers it, and let windows sit underneath")
                enabled: root.cfg.persistent
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "dodgeWindows" })
                checked: root.cfg.dodgeWindows
                onToggled: root.cfg.dodgeWindows = checked
            }

            ToggleRow {
                text: qsTr("Dodge focused window only")
                subtext: qsTr("Ignore background windows over the bar, and dodge only what you are using")
                enabled: root.cfg.persistent && root.cfg.dodgeWindows
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "dodgeFocusedOnly" })
                checked: root.cfg.dodgeFocusedOnly
                onToggled: root.cfg.dodgeFocusedOnly = checked
            }

            SelectRow {
                Layout.fillWidth: true
                label: qsTr("Screen edge")
                subtext: qsTr("Screen edge to place the bar on")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "position" })
                active: root.itemForPosition(root.cfg.position)
                menuItems: root.positionItems
                onSelected: item => {
                    root.cfg.position = item.value;
                    if (monitorTarget.targetScreen === "")
                        root.resetScreenPositionOverrides();
                }
            }

            ToggleRow {
                text: qsTr("Show on hover")
                subtext: enabled ? qsTr("Reveal the bar when the cursor reaches the screen edge") : qsTr("Not used while the bar is persistent")
                enabled: !root.cfg.persistent
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "showOnHover" })
                checked: root.cfg.showOnHover
                onToggled: root.cfg.showOnHover = checked
            }
        }

        SettingsSection {
            title: qsTr("Per-monitor visibility")
            visible: root.perMonitorRows.length > 0

            Repeater {
                id: perMonitorRepeater

                model: root.perMonitorRows

                ToggleRow {
                    required property var modelData
                    required property int index

                    first: index === 0
                    last: index === perMonitorRepeater.count - 1
                    Layout.fillWidth: true
                    text: modelData.name
                    subtext: checked ? qsTr("Taskbar shown on this monitor") : qsTr("Taskbar hidden on this monitor")
                    checked: root.barShownOn(modelData.name)
                    onToggled: root.setBarShownOn(modelData.name, checked)
                }
            }
        }

        SettingsSection {
            title: qsTr("Scaling")

            StepperRow {
                label: qsTr("Bar scale")
                subtext: qsTr("Scales taskbar thickness and component sizing")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "scale" })
                value: root.cfg.scale
                from: 0.6
                to: 1.6
                stepSize: 0.05
                onMoved: v => root.cfg.scale = v
            }

            StepperRow {
                label: qsTr("Preview scale")
                subtext: qsTr("Scales taskbar hover previews")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "previewScale" })
                value: root.cfg.previewScale
                from: 0.5
                to: 1.6
                stepSize: 0.05
                onMoved: v => root.cfg.previewScale = v
            }

            ToggleRow {
                text: qsTr("Live window previews")
                subtext: qsTr("Live thumbnails in hover, overview, and Alt+Tab. Turn this off if screen sharing or the camera in other apps freezes")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "livePreviews" })
                checked: root.cfg.livePreviews
                onToggled: root.cfg.livePreviews = checked
            }

            ToggleRow {
                text: qsTr("Scale with bar size")
                subtext: qsTr("Multiply the preview scale with the bar scale")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "previewScaleWithBar" })
                checked: root.cfg.previewScaleWithBar
                onToggled: root.cfg.previewScaleWithBar = checked
            }

            StepperRow {
                label: qsTr("Font scaling offset")
                subtext: qsTr("Scales the text size across taskbar popouts")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "fontScaleOffset" })
                value: root.cfg.fontScaleOffset
                from: -1.0; to: 1.0; stepSize: 0.05
                onMoved: v => root.cfg.fontScaleOffset = v
            }

            NavRow {
                icon: "aspect_ratio"
                label: qsTr("Per-element scaling offsets")
                status: qsTr("Customize scale and font for each popout type")
                onClicked: root.nState.openSubPage("barPreviewScales")
            }
        }

        SettingsSection {
            title: qsTr("Components")

            NavRow {
                icon: "view_agenda"
                label: qsTr("Toggle & Rearrange")
                status: qsTr("Add, remove or reorder components")
                onClicked: root.nState.openSubPage("barComponents")
            }

            NavRow {
                icon: "tune"
                label: qsTr("Elements & Modules")
                status: qsTr("Workspaces, tray, status icons, clock, dock and more")
                onClicked: root.nState.openSubPage("taskbarElements")
            }
        }

        SettingsSection {
            title: qsTr("Scroll actions")

            ToggleRow {
                text: qsTr("Workspaces")
                subtext: qsTr("Scroll over the workspace indicator to switch workspaces")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.scrollActions, setting: "workspaces" })
                checked: root.cfg.scrollActions.workspaces
                onToggled: root.cfg.scrollActions.workspaces = checked
            }

            ToggleRow {
                text: qsTr("Volume")
                subtext: qsTr("Scroll on the half of the bar that adjusts volume")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.scrollActions, setting: "volume" })
                checked: root.cfg.scrollActions.volume
                onToggled: root.cfg.scrollActions.volume = checked
            }

            ToggleRow {
                text: qsTr("Brightness")
                subtext: qsTr("Scroll on the half of the bar that adjusts brightness")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.scrollActions, setting: "brightness" })
                checked: root.cfg.scrollActions.brightness
                onToggled: root.cfg.scrollActions.brightness = checked
            }

            ToggleRow {
                text: qsTr("Swap volume and brightness sides")
                subtext: qsTr("Put brightness where volume normally scrolls, and volume on the other half")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.scrollActions, setting: "invertSides" })
                checked: root.cfg.scrollActions.invertSides
                onToggled: root.cfg.scrollActions.invertSides = checked
            }
        }
    }
}
