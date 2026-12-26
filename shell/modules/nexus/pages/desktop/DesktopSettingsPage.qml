pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Caelestia
import Caelestia.Config
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).background : GlobalConfig.background

    readonly property list<MenuItem> iconSizeItems: [
        MenuItem {
            text: qsTr("Small")
            value: 48
        },
        MenuItem {
            text: qsTr("Medium")
            value: 64
        },
        MenuItem {
            text: qsTr("Large")
            value: 80
        },
        MenuItem {
            text: qsTr("Huge")
            value: 96
        }
    ]

    title: qsTr("Desktop")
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
            title: qsTr("Desktop Settings")

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Disable Quickshell desktop")
                subtext: qsTr("Turn off desktop icons, widgets and the wallpaper so Plasma's own desktop takes over")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "disableQuickshellDesktop" })
                checked: root.cfg.disableQuickshellDesktop
                onToggled: {
                    root.cfg.disableQuickshellDesktop = checked;
                    GlobalConfig.save();
                    if (monitorTarget.targetScreen === "")
                        DesktopLayout.syncKdeWallpaperLayout(checked ? "folder" : "desktop");
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Show desktop icons")
                subtext: qsTr("Enable icons for Caelestia desktop")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "desktopIconsEnabled" })
                checked: root.cfg.desktopIconsEnabled
                enabled: !root.cfg.disableQuickshellDesktop
                onToggled: {
                    root.cfg.desktopIconsEnabled = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Material You icons")
                subtext: qsTr("Override the KDE icon theme for desktop icons only")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "materialYouIconsEnabled" })
                checked: root.cfg.materialYouIconsEnabled
                enabled: !root.cfg.disableQuickshellDesktop && root.cfg.desktopIconsEnabled
                onToggled: {
                    root.cfg.materialYouIconsEnabled = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Vibrant Icons")
                subtext: qsTr("Sets icon saturation to the Icon Vibrancy slider below")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "materialYouIconsVibrant" })
                checked: root.cfg.materialYouIconsVibrant
                enabled: !root.cfg.disableQuickshellDesktop && root.cfg.desktopIconsEnabled && root.cfg.materialYouIconsEnabled
                onToggled: {
                    root.cfg.materialYouIconsVibrant = checked;
                    GlobalConfig.save();
                }
            }

            StepperRow {
                label: qsTr("Icon Vibrancy")
                subtext: qsTr("Saturation level of vibrant Material You icons")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "materialYouIconsVibrancy" })
                value: root.cfg.materialYouIconsVibrancy
                from: 0.0
                to: 1.0
                stepSize: 0.05
                enabled: !root.cfg.disableQuickshellDesktop && root.cfg.desktopIconsEnabled && root.cfg.materialYouIconsEnabled && root.cfg.materialYouIconsVibrant
                onMoved: v => {
                    root.cfg.materialYouIconsVibrancy = v;
                    GlobalConfig.save();
                }
            }

            SelectRow {
                Layout.fillWidth: true
                label: qsTr("Desktop icon size")
                subtext: qsTr("Ctrl+scroll on the desktop also changes it")
                menuItems: root.iconSizeItems
                active: root.iconSizeItems.find(i => i.value === DesktopLayout.iconSize) ?? root.iconSizeItems[1]
                enabled: monitorTarget.targetScreen === "" && !root.cfg.disableQuickshellDesktop && root.cfg.desktopIconsEnabled
                onSelected: item => DesktopLayout.setIconSize(item.value)
            }

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Arrange icons automatically")
                subtext: qsTr("Keep desktop icons packed; dragging one reorders the rest")
                checked: DesktopLayout.autoArrange
                enabled: monitorTarget.targetScreen === "" && !root.cfg.disableQuickshellDesktop && root.cfg.desktopIconsEnabled
                onToggled: DesktopLayout.setAutoArrange(checked)
            }
        }
    }
}
