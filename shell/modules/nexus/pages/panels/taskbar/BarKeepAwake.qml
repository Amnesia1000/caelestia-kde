pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).bar : GlobalConfig.bar

    title: qsTr("Keep Awake")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
            extraNodes: [root.cfg.keepawake]
        }

        SettingsSection {
            title: qsTr("Widget")

            ToggleRow {
                text: qsTr("Auto-hide when inactive")
                subtext: qsTr("Hide the widget when Keep Awake is off")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.keepawake, setting: "autoHide" })
                checked: root.cfg.keepawake.autoHide
                onToggled: {
                    root.cfg.keepawake.autoHide = checked;
                    GlobalConfig.save();
                }
            }
        }
    }
}
