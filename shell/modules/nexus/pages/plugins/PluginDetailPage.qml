pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.components.images
import qs.services
import qs.modules.nexus.common
import "../../common/PluginManifest.js" as Manifest
import "../../common/PluginCapabilities.js" as Capabilities
import "../../common/PluginTeam.js" as Team

PageBase {
    id: root

    readonly property string remoteBase: "https://raw.githubusercontent.com/caelestia-kde/plugins/" + PluginStore.branch + "/"
    readonly property var plugin: PluginLoader.pluginById(root.nState.selectedPluginId)
    readonly property var storeEntry: PluginStore.entryFor(root.nState.selectedPluginId)

    readonly property bool installed: root.plugin !== null
    readonly property bool fromStore: root.storeEntry !== null

    readonly property string name: root.installed ? root.plugin.name : (root.fromStore ? root.storeEntry.name : root.nState.selectedPluginId)
    readonly property string version: root.installed ? root.plugin.version : (root.fromStore ? (root.storeEntry.version || "") : "")
    readonly property string description: root.installed ? root.plugin.description : (root.fromStore ? (root.storeEntry.description || "") : "")
    readonly property string iconText: Manifest.iconText(root.installed ? root.plugin.icon : (root.fromStore ? root.storeEntry.icon : ""))
    readonly property string iconUrl: root.installed
        ? Manifest.iconUrl(root.plugin.icon, root.plugin.path, "")
        : (root.fromStore ? Manifest.iconUrl(root.storeEntry.icon, "", root.remoteBase + (root.storeEntry.path || "")) : "")
    readonly property string author: root.installed ? root.plugin.authorName : (root.fromStore ? (root.storeEntry.authorName || "") : "")
    readonly property string preview: root.installed
        ? Manifest.mediaUrl(root.plugin.mediaurl, root.plugin.path, "")
        : (root.fromStore ? Manifest.mediaUrl(root.storeEntry.mediaurl, "", root.remoteBase + (root.storeEntry.path || "")) : "")
    readonly property var capabilities: root.installed ? root.plugin.capabilities : (root.fromStore && root.storeEntry.capabilities ? root.storeEntry.capabilities : [])
    readonly property var unknownCapabilities: root.installed ? root.plugin.unknownCapabilities : []
    readonly property bool official: root.installed ? root.plugin.official : (root.fromStore && root.storeEntry.official === true)
    readonly property var provenance: Team.mark(root.official)
    readonly property string origin: root.installed ? Team.originMark(root.plugin.source) : ""

    title: root.name === "" ? qsTr("Plugin") : root.name

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        ConnectedRect {
            Layout.fillWidth: true
            first: true
            last: true
            implicitHeight: identity.implicitHeight + Tokens.padding.largeIncreased * 2

            ColumnLayout {
                id: identity

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.medium

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.medium

                    StyledClippingRect {
                        Layout.preferredWidth: 56
                        Layout.preferredHeight: 56
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3secondaryContainer

                        AnimatedImage {
                            id: heroIcon

                            anchors.fill: parent
                            source: root.iconUrl
                            visible: root.iconUrl !== ""
                            fillMode: Image.PreserveAspectCrop
                            playing: true
                        }

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: root.iconText
                            color: Colours.palette.m3onSecondaryContainer
                            fontStyle: Tokens.font.icon.builders.large.weight(Font.Medium).build()
                            fill: 1
                            visible: root.iconUrl === "" || heroIcon.status !== Image.Ready
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spacing.small

                            StyledText {
                                Layout.fillWidth: true
                                text: root.name
                                font: Tokens.font.title.medium
                                color: Colours.palette.m3onSurface
                                elide: Text.ElideRight
                            }

                            StyledText {
                                visible: root.version !== ""
                                text: root.version
                                font: Tokens.font.label.medium
                                color: Colours.palette.m3onSurfaceVariant
                            }

                            Badge {
                                Layout.alignment: Qt.AlignVCenter
                                text: root.provenance.text
                                icon: root.provenance.icon
                                prominent: root.provenance.prominent
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            visible: root.author !== ""
                            text: qsTr("by %1").arg(root.author)
                            font: NexusStyle.secondaryFont
                            color: Colours.palette.m3primary
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            visible: root.origin !== ""
                            text: root.origin
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                            elide: Text.ElideRight
                        }
                    }

                    StyledSwitch {
                        visible: root.installed
                        checked: root.installed && root.plugin.enabled
                        onToggled: {
                            if (!checked) {
                                PluginLoader.setPluginEnabled(root.plugin.id, false);
                            } else if (PluginLoader.needsConsent(root.plugin)) {
                                consentDialog.plugin = root.plugin;
                                consentDialog.open();
                            } else {
                                PluginLoader.setPluginEnabled(root.plugin.id, true);
                            }
                        }
                    }

                    TextButton {
                        visible: !root.installed
                        text: PluginStore.installingId === root.nState.selectedPluginId ? qsTr("Installing…") : qsTr("Install")
                        type: TextButton.Filled
                        enabled: !PluginStore.installing && root.fromStore
                        onClicked: PluginStore.installPlugin(root.storeEntry.pluginId, root.storeEntry.path, PluginStore.branch, root.storeEntry.restart)
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: root.description !== ""
                    text: root.description
                    font: NexusStyle.secondaryFont
                    color: Colours.palette.m3onSurfaceVariant
                    wrapMode: Text.Wrap
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.provenance.detail
                    font: Tokens.font.label.small
                    color: Colours.palette.m3onSurfaceVariant
                    wrapMode: Text.Wrap
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: root.installed && root.plugin.restart
                    text: qsTr("Installing this plugin restarts the shell. Switching it on and off does not.")
                    font: Tokens.font.label.small
                    color: Colours.palette.m3outline
                    wrapMode: Text.Wrap
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: root.installed && root.plugin.type === "kwineffect"
                    text: qsTr("This is a KWin effect: the switch loads its settings front-end, not the effect itself.")
                    font: Tokens.font.label.small
                    color: Colours.palette.m3outline
                    wrapMode: Text.Wrap
                }
            }
        }

        ConnectedRect {
            Layout.fillWidth: true
            visible: root.preview !== ""
            first: true
            last: true
            implicitHeight: previewItem.height + Tokens.padding.medium * 2

            Item {
                id: previewItem

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Tokens.padding.medium
                height: 240
                clip: true

                AnimatedImage {
                    anchors.fill: parent
                    visible: !Manifest.isVideo(root.preview)
                    source: visible ? root.preview : ""
                    fillMode: Image.PreserveAspectFit
                    playing: visible
                }

                LazyVideo {
                    anchors.fill: parent
                    active: Manifest.isVideo(root.preview)
                    source: root.preview
                    fillMode: Image.PreserveAspectFit
                }
            }
        }

        SettingsSection {
            Layout.fillWidth: true
            title: qsTr("What it can reach")

            SettingsRow {
                first: true
                last: root.capabilities.length === 0 && root.unknownCapabilities.length === 0
                icon: "shield"
                label: root.capabilities.length === 0 ? qsTr("Full access") : qsTr("%1 declared").arg(root.capabilities.length)
                subtext: root.capabilities.length === 0
                    ? qsTr("It declares nothing, so it can do anything this session can. Install plugins you trust.")
                    : qsTr("Only what is listed here is offered through the documented plugin API.")
                wrapSubtext: true
            }

            Repeater {
                model: root.capabilities

                delegate: SettingsRow {
                    required property string modelData

                    last: root.unknownCapabilities.length === 0 && index === root.capabilities.length - 1
                    icon: "check"
                    label: Capabilities.label(modelData)
                    subtext: Capabilities.detail(modelData)
                    wrapSubtext: true
                }
            }

            Repeater {
                model: root.unknownCapabilities

                delegate: SettingsRow {
                    required property string modelData

                    last: index === root.unknownCapabilities.length - 1
                    icon: "help"
                    label: modelData
                    subtext: qsTr("This shell is too old to grant it. Update Caelestia to use this part of the plugin.")
                    wrapSubtext: true
                }
            }
        }

        SettingsSection {
            Layout.fillWidth: true
            visible: root.installed && (root.plugin.barWidgets.length > 0 || root.plugin.backgroundWidgets.length > 0 || root.plugin.menuItems.length > 0)
            title: qsTr("What it adds")

            Repeater {
                model: root.installed ? root.plugin.barWidgets : []

                delegate: SettingsRow {
                    required property var modelData

                    icon: modelData.icon
                    label: modelData.name
                    subtext: qsTr("Bar widget")
                }
            }

            Repeater {
                model: root.installed ? root.plugin.backgroundWidgets : []

                delegate: SettingsRow {
                    required property var modelData

                    icon: "wallpaper"
                    label: modelData.name
                    subtext: qsTr("Desktop widget")
                }
            }

            Repeater {
                model: root.installed ? root.plugin.menuItems : []

                delegate: SettingsRow {
                    required property var modelData

                    last: index === root.plugin.menuItems.length - 1
                    icon: modelData.icon === "" ? "menu" : modelData.icon
                    label: modelData.label
                    subtext: modelData.target === "both" ? qsTr("Right-click menu and launcher") : (modelData.target === "launcher" ? qsTr("Launcher") : qsTr("Right-click menu"))
                }
            }
        }

        SettingsSection {
            Layout.fillWidth: true
            visible: root.installed && root.plugin.settingsCount > 0
            title: qsTr("Settings")

            PluginSettingsForm {
                id: form

                Layout.fillWidth: true
                pluginId: root.installed ? root.plugin.id : ""
            }
        }

        SettingsSection {
            Layout.fillWidth: true
            visible: root.installed
            title: qsTr("Manage")

            SettingsRow {
                first: true
                last: false
                icon: "restart_alt"
                label: qsTr("Restart Shell")
                subtext: qsTr("Runs the shell again from disk. Needed after editing a plugin's files; switching one on and off is already live.")
                rowClickable: true
                rowActivatable: true
                onClicked: PluginLoader.restartShell()
            }

            SettingsRow {
                first: false
                last: !root.installed || root.plugin.settingsCount === 0
                visible: root.installed && root.plugin.settingsCount > 0
                icon: "restore"
                label: qsTr("Reset settings")
                subtext: qsTr("Puts every setting back to the value the plugin declares.")
                rowClickable: true
                rowActivatable: true
                onClicked: form.resetAll()
            }

            SettingsRow {
                first: false
                last: true
                icon: "delete"
                label: qsTr("Remove")
                subtext: qsTr("Deletes the plugin folder")
                rowClickable: true
                rowActivatable: true
                onClicked: {
                    PluginStore.removePlugin(root.plugin.id);
                    root.nState.closeSubPage();
                }
            }
        }

        PluginConsentDialog {
            id: consentDialog

            onConfirmed: {
                if (consentDialog.plugin === null)
                    return;
                PluginLoader.consent(consentDialog.plugin);
                PluginLoader.setPluginEnabled(consentDialog.plugin.id, true);
            }
        }
    }
}