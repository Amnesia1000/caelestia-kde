pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).bar : GlobalConfig.bar

    title: qsTr("Per-element scaling offset")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
            extraNodes: [root.cfg.previewScales, root.cfg.previewFontScales]
        }

        SettingsSection {
            firstGroup: true

            ToggleRow {
                text: qsTr("Enable per-element offsets")
                subtext: qsTr("Customize preview scale and font for each popout type")
                checked: root.cfg.perElementPreviewScale || root.cfg.perElementFontScale
                reset: ({
                    customGet: () => root.cfg.perElementPreviewScale || root.cfg.perElementFontScale,
                    customDef: false,
                    customSet: v => {
                        root.cfg.perElementPreviewScale = v;
                        root.cfg.perElementFontScale = v;
                    }
                })
                onToggled: {
                    root.cfg.perElementPreviewScale = checked;
                    root.cfg.perElementFontScale = checked;
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.largeIncreased
            Layout.rightMargin: Tokens.padding.largeIncreased
            visible: !root.cfg.perElementPreviewScale && !root.cfg.perElementFontScale
            text: qsTr("Turn this on to set a preview scale and a font scale for each popout type.")
            color: Colours.palette.m3onSurfaceVariant
            font: NexusStyle.secondaryFont
            wrapMode: Text.Wrap
        }

        ColumnLayout {
            id: scalesCol

            Layout.fillWidth: true
            visible: root.cfg.perElementPreviewScale || root.cfg.perElementFontScale
            spacing: Tokens.spacing.extraSmall / 2

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.padding.medium
                Layout.leftMargin: Tokens.padding.largeIncreased
                Layout.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.medium

                TextButton {
                    text: qsTr("RESET ALL")
                    type: TextButton.Filled
                    ToolTip.text: monitorTarget.targetScreen !== "" ? qsTr("Reset all overrides") : qsTr("Reset all to 0")
                    ToolTip.visible: hovered
                    onClicked: {
                        const keys = ["greeter", "appmenu", "audio", "battery", "bluetooth", "clock", "dock", "github", "kblayout", "media", "lockStatus", "network", "notifications", "peripheralBattery", "trayMenu", "wirelessPassword"];
                        for (let k of keys) {
                            if (monitorTarget.targetScreen !== "") {
                                root.cfg.previewScales.resetOption(k);
                                root.cfg.previewFontScales.resetOption(k);
                            } else {
                                root.cfg.previewScales[k] = 0.0;
                                root.cfg.previewFontScales[k] = 0.0;
                            }
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                }
            }

            RowLayout {
                id: headerCols

                readonly property real rowWidth: scalesCol.width - Layout.leftMargin - Layout.rightMargin
                readonly property real labelShare: Math.round(headerCols.rowWidth * 0.3)
                readonly property real colWidth: Math.max(0, (headerCols.rowWidth - labelShare - Tokens.spacing.extraSmall * 4 - headerResetProbe.implicitWidth * 2) / 2)
                readonly property real knobShift: 62 + Tokens.spacing.small

                Layout.fillWidth: true
                Layout.preferredWidth: headerCols.rowWidth
                Layout.topMargin: Tokens.spacing.small
                Layout.bottomMargin: Tokens.padding.small
                Layout.leftMargin: Tokens.padding.largeIncreased
                Layout.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.extraSmall

                Item {
                    Layout.preferredWidth: headerCols.labelShare
                }

                StyledText {
                    id: scaleTitle

                    text: qsTr("Scale")
                    font: Tokens.font.label.large
                    Layout.leftMargin: headerCols.knobShift
                    Layout.preferredWidth: headerCols.colWidth - headerCols.knobShift
                    horizontalAlignment: Text.AlignHCenter
                }

                Item {
                    Layout.preferredWidth: headerResetProbe.implicitWidth
                }

                StyledText {
                    id: fontTitle

                    text: qsTr("Font")
                    font: Tokens.font.label.large
                    Layout.leftMargin: headerCols.knobShift
                    Layout.preferredWidth: headerCols.colWidth - headerCols.knobShift
                    horizontalAlignment: Text.AlignHCenter
                }

                Item {
                    Layout.preferredWidth: headerResetProbe.implicitWidth
                }

                SettingResetButton {
                    id: headerResetProbe

                    // Invisible probe: only used to measure the reset button width
                    options: null
                }
            }

            DoubleStepperRow {
                first: true
                last: false
                label: qsTr("Greeter")
                resetKey: "greeter"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.greeter
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.greeter = v

                fontValue: root.cfg.previewFontScales.greeter
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.greeter = v
            }
            DoubleStepperRow {
                first: false
                last: false
                label: qsTr("App menu")
                resetKey: "appmenu"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.appmenu
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.appmenu = v

                fontValue: root.cfg.previewFontScales.appmenu
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.appmenu = v
            }
            DoubleStepperRow {
                first: false
                last: false
                label: qsTr("Audio")
                resetKey: "audio"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.audio
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.audio = v

                fontValue: root.cfg.previewFontScales.audio
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.audio = v
            }
            DoubleStepperRow {
                first: false
                last: false
                label: qsTr("Battery")
                resetKey: "battery"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.battery
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.battery = v

                fontValue: root.cfg.previewFontScales.battery
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.battery = v
            }
            DoubleStepperRow {
                first: false
                last: false
                label: qsTr("Bluetooth")
                resetKey: "bluetooth"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.bluetooth
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.bluetooth = v

                fontValue: root.cfg.previewFontScales.bluetooth
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.bluetooth = v
            }
            DoubleStepperRow {
                first: false
                last: false
                label: qsTr("Clock")
                resetKey: "clock"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.clock
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.clock = v

                fontValue: root.cfg.previewFontScales.clock
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.clock = v
            }
            DoubleStepperRow {
                first: false
                last: false
                label: qsTr("Dock")
                resetKey: "dock"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.dock
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.dock = v

                fontValue: root.cfg.previewFontScales.dock
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.dock = v
            }
            DoubleStepperRow {
                first: false
                last: false
                label: qsTr("GitHub")
                resetKey: "github"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.github
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.github = v

                fontValue: root.cfg.previewFontScales.github
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.github = v
            }
            DoubleStepperRow {
                first: false
                last: false
                label: qsTr("Lock status")
                resetKey: "lockStatus"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.lockStatus
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.lockStatus = v

                fontValue: root.cfg.previewFontScales.lockStatus
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.lockStatus = v
            }
            DoubleStepperRow {
                first: false
                last: false
                label: qsTr("Network")
                resetKey: "network"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.network
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.network = v

                fontValue: root.cfg.previewFontScales.network
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.network = v
            }
            DoubleStepperRow {
                first: false
                last: false
                label: qsTr("Notifications")
                resetKey: "notifications"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.notifications
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.notifications = v

                fontValue: root.cfg.previewFontScales.notifications
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.notifications = v
            }
            DoubleStepperRow {
                first: false
                last: false
                label: qsTr("Peripheral battery")
                resetKey: "peripheralBattery"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.peripheralBattery
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.peripheralBattery = v

                fontValue: root.cfg.previewFontScales.peripheralBattery
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.peripheralBattery = v
            }
            DoubleStepperRow {
                first: false
                last: false
                label: qsTr("Tray menu")
                resetKey: "trayMenu"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.trayMenu
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.trayMenu = v

                fontValue: root.cfg.previewFontScales.trayMenu
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.trayMenu = v
            }
            DoubleStepperRow {
                first: false
                last: false
                label: qsTr("Wireless password")
                resetKey: "wirelessPassword"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.wirelessPassword
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.wirelessPassword = v

                fontValue: root.cfg.previewFontScales.wirelessPassword
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.wirelessPassword = v
            }
            DoubleStepperRow {
                first: false
                last: true
                label: qsTr("Now playing")
                resetKey: "media"
                scaleNode: root.cfg.previewScales
                fontNode: root.cfg.previewFontScales
                perScreen: monitorTarget.targetScreen !== ""

                scaleValue: root.cfg.previewScales.media
                scaleFrom: -1.0; scaleTo: 1.0; scaleStepSize: 0.05
                onScaleMoved: v => root.cfg.previewScales.media = v

                fontValue: root.cfg.previewFontScales.media
                fontFrom: -1.0; fontTo: 1.0; fontStepSize: 0.05
                onFontMoved: v => root.cfg.previewFontScales.media = v
            }
        }
    }
}
