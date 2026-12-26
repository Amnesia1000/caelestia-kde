pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).bar : GlobalConfig.bar

    title: qsTr("Media")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
            extraNodes: [root.cfg.media]
        }

        SettingsSection {
            title: qsTr("Configuration")

            ToggleRow {
                text: qsTr("Background")
                subtext: qsTr("Render a solid background behind the widget")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.media, setting: "background" })
                checked: root.cfg.media.background
                onToggled: {
                    root.cfg.media.background = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Auto-hide")
                subtext: qsTr("Hide the widget when no media source is available")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.media, setting: "autoHide" })
                checked: root.cfg.media.autoHide
                onToggled: {
                    root.cfg.media.autoHide = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Show title")
                subtext: qsTr("Show the track title and source in the horizontal bar")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.media, setting: "showTitle" })
                checked: root.cfg.media.showTitle
                onToggled: {
                    root.cfg.media.showTitle = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Show controls")
                subtext: qsTr("Show previous, play/pause, and next buttons in the bar")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.media, setting: "showControls" })
                checked: root.cfg.media.showControls
                onToggled: {
                    root.cfg.media.showControls = checked;
                    GlobalConfig.save();
                }
            }
        }

        SettingsSection {
            title: qsTr("Widget")

            StepperRow {
                label: qsTr("Max title length")
                subtext: qsTr("Character count before the track title is cut off")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.media, setting: "maxTitleLength" })
                value: root.cfg.media.maxTitleLength
                from: 5
                to: 100
                stepSize: 1
                onMoved: v => {
                    root.cfg.media.maxTitleLength = Math.round(v);
                    GlobalConfig.save();
                }
            }

            TextFieldRow {
                label: qsTr("Ignored players")
                subtext: qsTr("Player names to skip, comma-separated; empty follows everything")
                value: (root.cfg.media.excludedSources || []).join(", ")
                onEditingFinished: value => {
                    root.cfg.media.excludedSources = value.split(",").map(s => s.trim()).filter(s => s.length > 0);
                    GlobalConfig.save();
                }
            }
        }
    }
}
