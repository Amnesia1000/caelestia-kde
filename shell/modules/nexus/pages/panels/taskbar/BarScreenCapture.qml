pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).bar : GlobalConfig.bar

    title: qsTr("Screen Capture")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
            extraNodes: [root.cfg.screencapture]
        }

        SettingsSection {
            title: qsTr("Configuration")

            ToggleRow {
                text: qsTr("Show screenshot buttons")
                subtext: qsTr("Show region/window/screen capture buttons")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.screencapture, setting: "showShots" })
                checked: root.cfg.screencapture.showShots
                onToggled: {
                    root.cfg.screencapture.showShots = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Show recording buttons")
                subtext: qsTr("Show region/screen recording buttons")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.screencapture, setting: "showRecord" })
                checked: root.cfg.screencapture.showRecord
                onToggled: {
                    root.cfg.screencapture.showRecord = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Show folder shortcuts")
                subtext: qsTr("Show buttons to open screenshots/recordings folders")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.screencapture, setting: "showFolders" })
                checked: root.cfg.screencapture.showFolders
                onToggled: {
                    root.cfg.screencapture.showFolders = checked;
                    GlobalConfig.save();
                }
            }
        }
    }
}
