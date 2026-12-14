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

    readonly property string typeName: {
        const type = root.installed ? root.plugin.type : (root.fromStore ? (root.storeEntry.type || "") : "");
        if (type === "kwineffect")
            return qsTr("KWin effect");
        if (type === "theme")
            return qsTr("Theme");
        if (type === "quickshell")
            return qsTr("QuickShell plugin");
        return "";
    }

    readonly property string category: {
        if (root.installed && root.plugin.category !== "")
            return root.plugin.category;
        if (root.fromStore)
            return root.storeEntry.category || "";
        return "";
    }

    readonly property string typeLine: {
        const parts = [];
        if (root.typeName !== "")
            parts.push(root.typeName);
        if (root.category !== "")
            parts.push(root.categoryLabel(root.category));
        return parts.join(" · ");
    }

    readonly property var barWidgets: root.installed ? root.plugin.barWidgets : (root.fromStore ? (root.storeEntry.barWidgets || []) : [])
    readonly property var backgroundWidgets: root.installed ? root.plugin.backgroundWidgets : (root.fromStore ? (root.storeEntry.backgroundWidgets || []) : [])
    readonly property var menuItems: root.installed ? root.plugin.menuItems : (root.fromStore ? (root.storeEntry.menuItems || []) : [])
    readonly property bool hasAdds: root.barWidgets.length > 0 || root.backgroundWidgets.length > 0 || root.menuItems.length > 0

    readonly property string license: root.installed ? root.plugin.license : (root.fromStore ? (root.storeEntry.license || "") : "")
    readonly property string homepage: root.installed ? root.plugin.homepage : (root.fromStore ? (root.storeEntry.homepage || "") : "")
    readonly property string repository: root.installed ? root.plugin.repository : (root.fromStore ? (root.storeEntry.repository || "") : "")
    readonly property var keywords: root.installed ? root.plugin.keywords : (root.fromStore ? (root.storeEntry.keywords || []) : [])
    readonly property string updated: root.fromStore ? (root.storeEntry.updated || "") : PluginStore.updatedFor(root.nState.selectedPluginId)
    readonly property string requiresShell: {
        if (root.installed)
            return root.plugin.shellCompat.min;
        if (root.fromStore && root.storeEntry["shell-compat"])
            return root.storeEntry["shell-compat"].min || "";
        return "";
    }
    readonly property string updatedLabel: {
        if (root.updated === "")
            return "";
        const date = new Date(root.updated);
        if (isNaN(date.getTime()))
            return "";
        return Qt.formatDate(date, "d MMM yyyy");
    }
    readonly property bool hasInformation: root.typeName !== "" || root.category !== "" || root.license !== "" || root.requiresShell !== "" || root.updatedLabel !== "" || root.repository !== "" || root.homepage !== "" || root.keywords.length > 0

    readonly property var gallerySources: {
        const sources = [];
        const add = url => {
            if (url !== "" && sources.indexOf(url) === -1)
                sources.push(url);
        };
        if (root.installed) {
            for (const shot of root.plugin.screenshots)
                add(Manifest.mediaUrl(shot, root.plugin.path, ""));
        } else if (root.fromStore) {
            const remote = root.remoteBase + (root.storeEntry.path || "");
            for (const shot of (root.storeEntry.screenshots || []))
                add(Manifest.mediaUrl(shot, "", remote));
        }
        add(root.preview);
        return sources;
    }

    readonly property string updateVersion: {
        if (!root.installed)
            return "";
        const version = PluginStore.versionInStore(root.plugin.id);
        if (version === "" || PluginStore.compareVersions(root.plugin.version, version) >= 0)
            return "";
        return version;
    }

    function categoryLabel(id): string {
        switch (id) {
        case "appearance":
            return qsTr("Appearance");
        case "widgets":
            return qsTr("Widgets");
        case "utilities":
            return qsTr("Utilities");
        case "fun":
            return qsTr("Fun");
        }
        return id;
    }

    function install(): void {
        if (root.storeEntry !== null)
            PluginStore.installPlugin(root.storeEntry.pluginId, root.storeEntry.path || "", PluginStore.branch, root.storeEntry.restart === true);
    }

    function update(): void {
        if (root.storeEntry !== null)
            PluginStore.installPlugin(root.storeEntry.pluginId, root.storeEntry.path || "", PluginStore.branch, root.storeEntry.restart === true);
        else if (root.installed)
            PluginStore.installPlugin(root.plugin.id, root.plugin.path, PluginStore.branch, root.plugin.restart);
    }

    function remove(): void {
        if (!root.installed)
            return;
        PluginStore.removePlugin(root.plugin.id);
        root.nState.closeSubPage();
    }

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
                        Layout.preferredWidth: 72
                        Layout.preferredHeight: 72
                        Layout.alignment: Qt.AlignTop
                        radius: Tokens.rounding.large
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
                                font: Tokens.font.title.large
                                color: Colours.palette.m3onSurface
                                wrapMode: Text.Wrap
                            }

                            StyledText {
                                visible: root.version !== ""
                                text: qsTr("Version %1").arg(root.version)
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
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            visible: root.typeLine !== ""
                            text: root.typeLine
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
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

                    RowLayout {
                        Layout.alignment: Qt.AlignTop
                        spacing: Tokens.spacing.small

                        TextButton {
                            visible: root.installed && root.updateVersion !== ""
                            text: root.updateVersion !== "" ? qsTr("Update %1").arg(root.updateVersion) : ""
                            type: TextButton.Tonal
                            enabled: !PluginStore.installing
                            onClicked: root.update()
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
                            onClicked: root.install()
                        }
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

        PluginGallery {
            Layout.fillWidth: true
            sources: root.gallerySources
        }

        SettingsSection {
            Layout.fillWidth: true
            visible: root.hasAdds
            title: qsTr("What it adds")

            Repeater {
                model: root.barWidgets

                delegate: SettingsRow {
                    required property var modelData

                    icon: modelData.icon || "widgets"
                    label: modelData.name || modelData.id
                    subtext: qsTr("Bar widget")
                }
            }

            Repeater {
                model: root.backgroundWidgets

                delegate: SettingsRow {
                    required property var modelData

                    icon: "wallpaper"
                    label: modelData.name || modelData.id
                    subtext: qsTr("Desktop widget")
                }
            }

            Repeater {
                model: root.menuItems

                delegate: SettingsRow {
                    required property var modelData

                    icon: modelData.icon ? modelData.icon : "menu"
                    label: modelData.label || modelData.id
                    subtext: modelData.target === "both" ? qsTr("Right-click menu and launcher") : (modelData.target === "launcher" ? qsTr("Launcher") : qsTr("Right-click menu"))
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
                    required property int index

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
                    required property int index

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
            visible: root.hasInformation
            title: qsTr("Information")

            SettingsRow {
                first: true
                visible: root.version !== ""
                icon: "tag"
                label: qsTr("Version")
                readout: root.version
            }

            SettingsRow {
                visible: root.typeName !== ""
                icon: "category"
                label: qsTr("Type")
                readout: root.typeName
            }

            SettingsRow {
                visible: root.category !== ""
                icon: "label"
                label: qsTr("Category")
                readout: root.categoryLabel(root.category)
            }

            SettingsRow {
                visible: root.license !== ""
                icon: "gavel"
                label: qsTr("Licence")
                readout: root.license
            }

            SettingsRow {
                visible: root.requiresShell !== ""
                icon: "verified_user"
                label: qsTr("Requires Caelestia")
                readout: root.requiresShell === "" ? "" : qsTr("%1 or newer").arg(root.requiresShell)
            }

            SettingsRow {
                visible: root.updatedLabel !== ""
                icon: "schedule"
                label: qsTr("Updated")
                readout: root.updatedLabel
            }

            SettingsRow {
                visible: root.repository !== ""
                icon: "code"
                label: qsTr("Repository")
                subtext: root.repository
                rowClickable: true
                rowActivatable: true
                wrapSubtext: true
                onClicked: Qt.openUrlExternally(root.repository)
            }

            SettingsRow {
                visible: root.homepage !== ""
                icon: "home"
                label: qsTr("Homepage")
                subtext: root.homepage
                rowClickable: true
                rowActivatable: true
                wrapSubtext: true
                onClicked: Qt.openUrlExternally(root.homepage)
            }

            Flow {
                Layout.fillWidth: true
                Layout.leftMargin: Tokens.padding.largeIncreased
                Layout.rightMargin: Tokens.padding.largeIncreased
                Layout.topMargin: Tokens.spacing.small
                Layout.bottomMargin: Tokens.spacing.small
                visible: root.keywords.length > 0
                spacing: Tokens.spacing.extraSmall

                Repeater {
                    model: root.keywords

                    delegate: StyledRect {
                        id: keywordChip

                        required property string modelData

                        width: implicitWidth
                        height: implicitHeight
                        implicitWidth: keywordLabel.implicitWidth + Tokens.padding.small * 2
                        implicitHeight: keywordLabel.implicitHeight + Tokens.padding.extraSmall
                        radius: Tokens.rounding.small
                        color: Colours.layer(Colours.palette.m3surfaceContainerHigh, 2)

                        StyledText {
                            id: keywordLabel

                            anchors.centerIn: parent
                            text: keywordChip.modelData
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                        }
                    }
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
                iconColour: Colours.palette.m3error
                label: qsTr("Remove")
                subtext: qsTr("Deletes the plugin folder")
                rowClickable: true
                rowActivatable: true
                onClicked: removeDialog.open()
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

        NexusDialog {
            id: removeDialog

            destructive: true
            title: qsTr("Remove %1?").arg(root.name)
            message: qsTr("This deletes the plugin folder from disk. Its settings are kept, so installing it again brings them back.")
            confirmText: qsTr("Remove")
            onConfirmed: root.remove()
        }
    }
}