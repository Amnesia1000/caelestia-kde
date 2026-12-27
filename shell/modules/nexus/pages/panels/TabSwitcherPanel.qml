pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.Services
import Caelestia.Port
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    property string switcherKeybind: DesktopPort.shortcuts.getKey("windowSwitcher")
    property string switcherReverseKeybind: DesktopPort.shortcuts.getKey("windowSwitcherReverse")
    property string currentAppKeybind: DesktopPort.shortcuts.getKey("windowSwitcherCurrentApp")
    property string applicationsKeybind: DesktopPort.shortcuts.getKey("windowSwitcherApplications")
    readonly property bool isSwitcherOverridden: root.switcherKeybind !== "Alt+Tab"
    readonly property bool isSwitcherReverseOverridden: root.switcherReverseKeybind !== "Alt+Shift+Tab"

    readonly property list<MenuItem> layoutItems: [
        MenuItem {
            property int value: TabSwitchLayout.Caelestia

            text: qsTr("Carousel")
        },
        MenuItem {
            property int value: TabSwitchLayout.Grid

            text: qsTr("Grid")
        },
        MenuItem {
            property int value: TabSwitchLayout.Icons

            text: qsTr("Icons")
        }
    ]

    readonly property list<MenuItem> sortItems: [
        MenuItem {
            property string value: "recent"

            text: qsTr("Most recently focused")
        },
        MenuItem {
            property string value: "app"

            text: qsTr("Application name")
        },
        MenuItem {
            property string value: "title"

            text: qsTr("Window title")
        },
        MenuItem {
            property string value: "oldest"

            text: qsTr("Oldest window first")
        }
    ]

    readonly property list<MenuItem> placementItems: [
        MenuItem {
            property string value: "pointer"

            text: qsTr("Screen under the pointer")
        },
        MenuItem {
            property string value: "active"

            text: qsTr("Focused window screen")
        },
        MenuItem {
            property string value: "named"

            text: qsTr("Named screen")
        }
    ]

    readonly property list<MenuItem> titleItems: [
        MenuItem {
            property string value: "layout"

            text: qsTr("Follow the layout")
        },
        MenuItem {
            property string value: "always"

            text: qsTr("Always")
        },
        MenuItem {
            property string value: "selected"

            text: qsTr("Selected window")
        },
        MenuItem {
            property string value: "never"

            text: qsTr("Hidden")
        }
    ]

    readonly property list<MenuItem> controlItems: [
        MenuItem {
            property string value: "hover"

            text: qsTr("On hover")
        },
        MenuItem {
            property string value: "selected"

            text: qsTr("Selected window")
        },
        MenuItem {
            property string value: "always"

            text: qsTr("Always")
        },
        MenuItem {
            property string value: "never"

            text: qsTr("Hidden")
        }
    ]

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).tabSwitch : GlobalConfig.tabSwitch

    function openCaptureDialog(name: string, currentKey: string, targetItem: var): void {
        dialogLoader.active = true;
        dialogLoader.item.shortcutName = name;
        dialogLoader.item.currentKey = currentKey;
        dialogLoader.item.targetItem = targetItem;
        dialogLoader.item.open();
    }

    title: qsTr("Window Switcher")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        Connections {
            function onKeybindsChanged(): void {
                root.switcherKeybind = DesktopPort.shortcuts.getKey("windowSwitcher");
                root.switcherReverseKeybind = DesktopPort.shortcuts.getKey("windowSwitcherReverse");
                root.currentAppKeybind = DesktopPort.shortcuts.getKey("windowSwitcherCurrentApp");
                root.applicationsKeybind = DesktopPort.shortcuts.getKey("windowSwitcherApplications");
            }

            target: DesktopPort.shortcuts
        }

        Loader {
            id: dialogLoader

            active: false
            sourceComponent: KeyCaptureDialog {
                onConfirm: (name, newKey) => {
                    DesktopPort.shortcuts.setKey(name, newKey);
                }
                onClear: (name) => {
                    DesktopPort.shortcuts.setKey(name, "");
                }
                onUnblocked: {
                    dialogLoader.active = false;
                }
            }
        }

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
        }

        SettingsSection {
            title: qsTr("General")

            ToggleRow {
                text: qsTr("Window switcher")
                subtext: qsTr("Use Caelestia's window switcher for Alt+Tab")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "enabled" })
                checked: root.cfg.enabled
                onToggled: {
                    root.cfg.enabled = checked;
                    GlobalConfig.save();
                }
            }

            ShortcutRow {
                visible: root.cfg.enabled
                actionName: "windowSwitcher"
                label: qsTr("Forward")
                keybind: root.switcherKeybind
                isOverridden: root.isSwitcherOverridden
                isShell: true
                onAddClicked: target => root.openCaptureDialog("windowSwitcher", root.switcherKeybind, target)
                onKeybindEdited: newKey => DesktopPort.shortcuts.setKey("windowSwitcher", newKey)
                onResetClicked: DesktopPort.shortcuts.resetKey("windowSwitcher")
            }

            ShortcutRow {
                visible: root.cfg.enabled
                actionName: "windowSwitcherReverse"
                label: qsTr("Backward")
                keybind: root.switcherReverseKeybind
                isOverridden: root.isSwitcherReverseOverridden
                isShell: true
                onAddClicked: target => root.openCaptureDialog("windowSwitcherReverse", root.switcherReverseKeybind, target)
                onKeybindEdited: newKey => DesktopPort.shortcuts.setKey("windowSwitcherReverse", newKey)
                onResetClicked: DesktopPort.shortcuts.resetKey("windowSwitcherReverse")
            }

            ShortcutRow {
                visible: root.cfg.enabled
                actionName: "windowSwitcherCurrentApp"
                label: qsTr("Current application")
                keybind: root.currentAppKeybind
                isOverridden: keybind !== ""
                isShell: true
                onAddClicked: target => root.openCaptureDialog("windowSwitcherCurrentApp", root.currentAppKeybind, target)
                onKeybindEdited: newKey => DesktopPort.shortcuts.setKey("windowSwitcherCurrentApp", newKey)
                onResetClicked: DesktopPort.shortcuts.resetKey("windowSwitcherCurrentApp")
            }

            ShortcutRow {
                visible: root.cfg.enabled
                actionName: "windowSwitcherApplications"
                label: qsTr("Applications only")
                keybind: root.applicationsKeybind
                isOverridden: keybind !== ""
                isShell: true
                onAddClicked: target => root.openCaptureDialog("windowSwitcherApplications", root.applicationsKeybind, target)
                onKeybindEdited: newKey => DesktopPort.shortcuts.setKey("windowSwitcherApplications", newKey)
                onResetClicked: DesktopPort.shortcuts.resetKey("windowSwitcherApplications")
            }
        }

        SettingsSection {
            title: qsTr("Selection")
            enabled: root.cfg.enabled
            disabledReason: qsTr("Turn on Window switcher above to change these.")

            ToggleRow {
                text: qsTr("Switch when the shortcut is released")
                subtext: qsTr("Turn off to keep the switcher open until you press Enter or click a window.")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "activateOnRelease" })
                checked: root.cfg.activateOnRelease
                onToggled: root.cfg.activateOnRelease = checked
            }

            ToggleRow {
                text: qsTr("Start on the next window")
                subtext: qsTr("Skip the current window when possible.")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "startOnSecond" })
                checked: root.cfg.startOnSecond
                onToggled: root.cfg.startOnSecond = checked
            }

            StepperRow {
                label: qsTr("Delay in milliseconds")
                subtext: qsTr("A quick tap can switch windows before the panel opens.")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "revealDelay" })
                from: 0
                to: 750
                stepSize: 25
                value: root.cfg.revealDelay
                onMoved: value => root.cfg.revealDelay = Math.round(value)
            }

            ToggleRow {
                text: qsTr("Selection on hover")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "hoverSelect" })
                checked: root.cfg.hoverSelect
                onToggled: root.cfg.hoverSelect = checked
            }

            ToggleRow {
                text: qsTr("H, J, K, and L navigation")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "vimNavigation" })
                checked: root.cfg.vimNavigation
                onToggled: root.cfg.vimNavigation = checked
            }

            ToggleRow {
                text: qsTr("Enable window search")
                subtext: qsTr("Type to search, or press Ctrl+F to open search.")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "searchEnabled" })
                checked: root.cfg.searchEnabled
                onToggled: root.cfg.searchEnabled = checked
            }

            ToggleRow {
                enabled: root.cfg.searchEnabled
                opacity: enabled ? 1 : 0.5
                text: qsTr("Show search when opening")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "searchOnOpen" })
                checked: root.cfg.searchOnOpen
                onToggled: root.cfg.searchOnOpen = checked
            }

            ToggleRow {
                text: qsTr("Preview window on desktop")
                subtext: qsTr("Highlight and show the window itself on the workspace while cycling Alt+Tab")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "previewOnDesktop" })
                checked: root.cfg.previewOnDesktop
                onToggled: {
                    root.cfg.previewOnDesktop = checked;
                    GlobalConfig.save();
                    Quickshell.execDetached(["bash", "-c", `
                        kwriteconfig6 --file kwinrc --group "TabBox" --key "HighlightWindows" "${checked ? "true" : "false"}"
                        qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure 2>/dev/null || true
                    `]);
                }
            }
        }

        SettingsSection {
            title: qsTr("Windows")
            enabled: root.cfg.enabled
            disabledReason: qsTr("Turn on Window switcher above to change these.")

            SelectRow {
                label: qsTr("Window order")
                active: root.sortItems.find(item => item.value === root.cfg.order) ?? root.sortItems[0]
                menuItems: root.sortItems
                onSelected: item => root.cfg.order = item.value
            }

            ToggleRow {
                text: qsTr("Show one entry per application")
                subtext: qsTr("Each entry switches to the most recently focused matching window.")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "groupByApp" })
                checked: root.cfg.groupByApp
                onToggled: root.cfg.groupByApp = checked
            }

            ToggleRow {
                text: qsTr("Filter by current desktop")
                subtext: qsTr("Only show windows belonging to the active virtual desktop")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "currentDesktopOnly" })
                checked: root.cfg.currentDesktopOnly
                onToggled: {
                    root.cfg.currentDesktopOnly = checked;
                    GlobalConfig.save();
                    Quickshell.execDetached(["bash", "-c", `
                        kwriteconfig6 --file kwinrc --group "TabBox" --key "DesktopMode" "${checked ? "1" : "0"}"
                        qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure 2>/dev/null || true
                    `]);
                }
            }

            ToggleRow {
                text: qsTr("Show windows from all screens")
                subtext: qsTr("Include windows from all connected monitors")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "allScreens" })
                checked: root.cfg.allScreens
                onToggled: {
                    root.cfg.allScreens = checked;
                    GlobalConfig.save();
                    Quickshell.execDetached(["bash", "-c", `
                        kwriteconfig6 --file kwinrc --group "TabBox" --key "MultiScreenMode" "${checked ? "0" : "1"}"
                        qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure 2>/dev/null || true
                    `]);
                }
            }

            ToggleRow {
                text: qsTr("Show minimized windows")
                subtext: qsTr("Include minimized windows in the window switcher")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "showMinimized" })
                checked: root.cfg.showMinimized
                onToggled: {
                    root.cfg.showMinimized = checked;
                    GlobalConfig.save();
                    Quickshell.execDetached(["bash", "-c", `
                        kwriteconfig6 --file kwinrc --group "TabBox" --key "MinMode" "${checked ? "0" : "1"}"
                        qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure 2>/dev/null || true
                    `]);
                }
            }

            ToggleRow {
                enabled: root.cfg.showMinimized
                opacity: enabled ? 1 : 0.5
                text: qsTr("Place minimized windows last")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "minimizedLast" })
                checked: root.cfg.minimizedLast
                onToggled: root.cfg.minimizedLast = checked
            }

            ToggleRow {
                text: qsTr("Include fullscreen windows")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "showFullscreen" })
                checked: root.cfg.showFullscreen
                onToggled: root.cfg.showFullscreen = checked
            }

            AppPickerRow {
                label: qsTr("Exclude an application")
                icon: "app_registration"
                exclude: root.cfg.excludedApps
                onSelected: name => root.cfg.excludedApps = [...root.cfg.excludedApps, name]
            }

            Flow {
                Layout.fillWidth: true
                visible: root.cfg.excludedApps.length > 0
                spacing: Tokens.spacing.small

                Repeater {
                    model: root.cfg.excludedApps

                    delegate: RemovableChip {
                        required property string modelData

                        label: modelData
                        onRemoved: root.cfg.excludedApps = root.cfg.excludedApps.filter(name => name !== modelData)
                    }
                }
            }
        }

        SettingsSection {
            title: qsTr("Appearance")
            enabled: root.cfg.enabled
            disabledReason: qsTr("Turn on Window switcher above to change these.")

            SelectRow {
                label: qsTr("Layout")
                subtext: qsTr("Use a scrolling carousel, a grid of previews, or compact application icons.")
                active: root.layoutItems.find(item => item.value === root.cfg.layout) ?? root.layoutItems[0]
                menuItems: root.layoutItems
                onSelected: item => root.cfg.layout = item.value
            }

            StepperRow {
                label: qsTr("Tile size as a percentage")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "previewScale" })
                from: 50
                to: 150
                stepSize: 5
                value: root.cfg.previewScale
                onMoved: value => root.cfg.previewScale = Math.round(value)
            }

            StepperRow {
                visible: root.cfg.layout !== TabSwitchLayout.Caelestia
                label: qsTr("Grid columns")
                subtext: qsTr("Use 0 to choose the column count automatically.")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "gridColumns" })
                from: 0
                to: 12
                stepSize: 1
                value: root.cfg.gridColumns
                onMoved: value => root.cfg.gridColumns = Math.round(value)
            }

            ToggleRow {
                visible: root.cfg.layout !== TabSwitchLayout.Icons
                text: qsTr("Live window previews")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "livePreviews" })
                checked: root.cfg.livePreviews
                onToggled: root.cfg.livePreviews = checked
            }

            SelectRow {
                label: qsTr("Window titles")
                active: root.titleItems.find(item => item.value === root.cfg.titleVisibility) ?? root.titleItems[0]
                menuItems: root.titleItems
                onSelected: item => root.cfg.titleVisibility = item.value
            }

            ToggleRow {
                visible: root.cfg.layout !== TabSwitchLayout.Icons
                text: qsTr("Include application names in titles")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "showAppName" })
                checked: root.cfg.showAppName
                onToggled: root.cfg.showAppName = checked
            }

            SelectRow {
                label: qsTr("Window controls")
                subtext: qsTr("You can also use Ctrl+Shift+W to close, Ctrl+Shift+M to minimize or restore, and Ctrl+Shift+F to toggle fullscreen.")
                active: root.controlItems.find(item => item.value === root.cfg.controlsVisibility) ?? root.controlItems[0]
                menuItems: root.controlItems
                onSelected: item => root.cfg.controlsVisibility = item.value
            }
        }

        SettingsSection {
            title: qsTr("Placement")
            enabled: root.cfg.enabled
            disabledReason: qsTr("Turn on Window switcher above to change these.")

            SelectRow {
                label: qsTr("Show on")
                active: root.placementItems.find(item => item.value === root.cfg.placement) ?? root.placementItems[0]
                menuItems: root.placementItems
                onSelected: item => root.cfg.placement = item.value
            }

            TextFieldRow {
                visible: root.cfg.placement === "named"
                label: qsTr("Screen connector")
                placeholderText: "DP-1"
                subtext: qsTr("Use a connector name such as DP-1. If it is unavailable, the switcher follows the pointer.")
                value: root.cfg.outputName
                onEditingFinished: value => root.cfg.outputName = value.trim()
            }

            ToggleRow {
                visible: root.cfg.layout === TabSwitchLayout.Caelestia
                text: qsTr("Center the carousel")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "centered" })
                checked: root.cfg.centered
                onToggled: root.cfg.centered = checked
            }
        }
    }
}
