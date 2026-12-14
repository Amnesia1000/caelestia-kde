pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common
import "../common/PluginManifest.js" as Manifest
import "../common/PluginCapabilities.js" as Capabilities
import "../common/PluginTeam.js" as Team

PageBase {
    id: root

    property int filter: 0
    property string query: ""

    readonly property var filters: [
        {
            key: 0,
            label: qsTr("Browse"),
            icon: "store"
        },
        {
            key: 1,
            label: qsTr("Installed"),
            icon: "extension"
        },
        {
            key: 2,
            label: qsTr("Updates"),
            icon: "system_update_alt"
        }
    ]

    readonly property string remoteBase: "https://raw.githubusercontent.com/caelestia-kde/plugins/" + PluginStore.branch + "/"
    readonly property int updateCount: PluginStore.updatesAvailable.length
    readonly property int installedCount: PluginLoader.plugins.length
    readonly property int availableCount: Math.max(0, PluginStore.storePlugins.count - root.installedCount)

    readonly property var installedIds: PluginLoader.plugins.map(plugin => plugin.id)

    // Browse is the catalogue: what can be installed that is not installed already. Installed
    // plugins belong to the Installed tab, and only the ones with an update to the Updates tab.
    readonly property var installedRows: {
        if (root.filter === 0)
            return [];
        return PluginLoader.plugins.filter(plugin => {
            if (root.filter === 2 && PluginStore.updatesAvailable.indexOf(plugin.id) === -1)
                return false;
            return root.pluginMatches(plugin);
        }).sort(root.byProvenance);
    }

    readonly property var storeRows: {
        if (root.filter !== 0)
            return [];
        const out = [];
        for (let i = 0; i < PluginStore.storePlugins.count; i++) {
            const entry = PluginStore.storePlugins.get(i);
            if (root.installedIds.indexOf(entry.pluginId) !== -1)
                continue;
            if (!root.storeMatches(entry))
                continue;
            out.push(entry);
        }
        return out.sort(root.byProvenance);
    }

    readonly property bool hasRows: root.installedRows.length > 0 || root.storeRows.length > 0
    // Only when there is nothing to show yet. A reload that follows an update keeps the rows
    // that are already there, so its placeholders cannot be left behind on the page.
    readonly property bool pending: !root.hasRows && (!PluginLoader.loaded || PluginStore.loading)

    function byProvenance(a, b): int {
        if (!!a.official !== !!b.official)
            return a.official ? -1 : 1;
        return String(a.name).localeCompare(String(b.name));
    }

    function matches(haystack, needle): bool {
        if (needle === "")
            return true;
        const text = String(haystack || "").toLowerCase();
        const parts = needle.toLowerCase().split(/\s+/).filter(part => part !== "");
        for (const part of parts) {
            if (text.indexOf(part) === -1)
                return false;
        }
        return true;
    }

    function pluginMatches(plugin): bool {
        return root.matches(plugin.name + " " + plugin.description + " " + plugin.authorName + " " + Team.searchWords(plugin.official), root.query);
    }

    function storeMatches(entry): bool {
        return root.matches(entry.name + " " + (entry.description || "") + " " + (entry.authorName || "") + " " + Team.searchWords(entry.official), root.query);
    }

    function updateFor(plugin): string {
        const version = PluginStore.versionInStore(plugin.id);
        if (version === "" || PluginStore.compareVersions(plugin.version, version) >= 0)
            return "";
        return version;
    }

    function setEnabled(plugin, enabled): void {
        if (!enabled) {
            PluginLoader.setPluginEnabled(plugin.id, false);
            return;
        }
        if (PluginLoader.needsConsent(plugin)) {
            consentDialog.plugin = plugin;
            consentDialog.open();
            return;
        }
        PluginLoader.setPluginEnabled(plugin.id, true);
    }

    title: qsTr("Plugins")

    headerActions: [
        TextButton {
            text: PluginStore.updatingAll ? qsTr("Updating %1 of %2").arg(PluginStore.updateDone + 1).arg(PluginStore.updateTotal) : qsTr("Update all (%1)").arg(root.updateCount)
            type: TextButton.Filled
            visible: root.updateCount > 0 || PluginStore.updatingAll
            disabled: PluginStore.installing || PluginStore.updatingAll
            onClicked: PluginStore.updateAll()
        },
        TextButton {
            text: qsTr("Restart Shell")
            type: TextButton.Filled
            visible: PluginStore.restartRequired
            onClicked: PluginLoader.restartShell()
        }
    ]

    Component.onCompleted: {
        if (PluginStore.storePlugins.count === 0)
            PluginStore.fetchIndex(PluginStore.branch);
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        SearchBar {
            Layout.fillWidth: true
            placeholderText: qsTr("Search plugins")
            onTextChanged: root.query = text
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            Repeater {
                model: root.filters

                delegate: ToggleButton {
                    required property var modelData

                    readonly property int count: modelData.key === 0 ? root.availableCount : (modelData.key === 1 ? root.installedCount : root.updateCount)

                    Layout.fillWidth: true
                    label: count > 0 ? qsTr("%1 (%2)").arg(modelData.label).arg(count) : modelData.label
                    icon: modelData.icon
                    toggled: root.filter === modelData.key
                    onClicked: root.filter = modelData.key
                }
            }
        }

        SettingsRow {
            Layout.fillWidth: true
            first: true
            last: true
            visible: PluginLoader.safeMode
            icon: "info"
            label: qsTr("Plugin safe mode is active")
            subtext: qsTr("Plugins are not loaded. Disable a problematic plugin, then run caelestia safe-mode off to restore normal operation.")
            wrapSubtext: true
        }

        Repeater {
            model: root.pending ? (root.filter === 2 ? 2 : 3) : 0

            delegate: StyledRect {
                Layout.fillWidth: true
                implicitHeight: 78
                radius: Tokens.rounding.large
                color: Colours.layer(Colours.palette.m3surfaceContainerHigh, 1)
                opacity: 0.4
            }
        }

        SettingsSection {
            Layout.fillWidth: true
            visible: root.installedRows.length > 0
            title: root.filter === 2 ? qsTr("Updates") : qsTr("Installed")

            Repeater {
                model: root.installedRows

                delegate: PluginRow {
                    required property var modelData

                    Layout.fillWidth: true
                    title: modelData.name
                    version: modelData.version
                    description: modelData.description
                    author: modelData.authorName
                    official: modelData.official
                    iconText: Manifest.iconText(modelData.icon)
                    iconUrl: Manifest.iconUrl(modelData.icon, modelData.path, "")
                    capabilitySummary: Capabilities.summary(modelData.capabilities)
                    fullAccess: modelData.capabilities.length === 0
                    isInstalled: true
                    enabled: modelData.enabled
                    updateVersion: root.updateFor(modelData)
                    busy: PluginStore.installing && PluginStore.installingId === modelData.id
                    onActivated: root.nState.openPluginDetail(modelData.id)
                    onToggleRequested: value => root.setEnabled(modelData, value)
                    onUpdateRequested: PluginStore.installPlugin(modelData.id, modelData.path, PluginStore.branch, modelData.restart)
                }
            }
        }

        SettingsSection {
            Layout.fillWidth: true
            visible: root.storeRows.length > 0
            title: qsTr("Available to install")

            Repeater {
                model: root.storeRows

                delegate: PluginRow {
                    required property var modelData

                    Layout.fillWidth: true
                    title: modelData.name
                    version: modelData.version
                    description: modelData.description || ""
                    author: modelData.authorName || ""
                    official: modelData.official === true
                    iconText: Manifest.iconText(modelData.icon)
                    iconUrl: Manifest.iconUrl(modelData.icon, "", root.remoteBase + (modelData.path || ""))
                    capabilitySummary: modelData.capabilities ? Capabilities.summary(modelData.capabilities) : ""
                    fullAccess: modelData.capabilities ? modelData.capabilities.length === 0 : false
                    busy: PluginStore.installing && PluginStore.installingId === modelData.pluginId
                    onActivated: root.nState.openPluginDetail(modelData.pluginId)
                    onInstallRequested: PluginStore.installPlugin(modelData.pluginId, modelData.path, PluginStore.branch, modelData.restart)
                }
            }
        }

        ConnectedRect {
            Layout.fillWidth: true
            visible: !root.pending && root.installedRows.length === 0 && root.storeRows.length === 0
            first: true
            last: true
            implicitHeight: emptyState.implicitHeight + Tokens.padding.largeIncreased * 2

            RowLayout {
                id: emptyState

                anchors.fill: parent
                anchors.margins: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.medium

                MaterialIcon {
                    Layout.alignment: Qt.AlignTop
                    text: PluginStore.error && root.filter === 0 ? "error" : "extension_off"
                    fontStyle: Tokens.font.icon.large
                    color: PluginStore.error && root.filter === 0 ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.extraSmall

                    StyledText {
                        Layout.fillWidth: true
                        text: {
                            if (root.query !== "")
                                return qsTr("Nothing matches %1").arg(root.query);
                            if (PluginStore.error && root.filter === 0)
                                return qsTr("The store could not be reached");
                            if (root.filter === 0)
                                return qsTr("Everything in the store is installed");
                            if (root.filter === 1)
                                return qsTr("No plugins installed");
                            return qsTr("Everything is up to date");
                        }
                        font: Tokens.font.title.medium
                        color: Colours.palette.m3onSurface
                        wrapMode: Text.Wrap
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: PluginStore.error && root.filter === 0
                        text: PluginStore.errorMessage
                        font: NexusStyle.secondaryFont
                        color: Colours.palette.m3onSurfaceVariant
                        wrapMode: Text.Wrap
                    }
                }

                TextButton {
                    visible: PluginStore.error && root.filter === 0
                    text: qsTr("Try again")
                    type: TextButton.Tonal
                    onClicked: PluginStore.fetchIndex(PluginStore.branch)
                }
            }
        }

        SettingsSection {
            Layout.fillWidth: true
            visible: root.filter === 0
            title: qsTr("Install from source")

            TextFieldRow {
                id: sourceUrlField

                label: qsTr("Git URL")
                placeholderText: "https://…"
            }

            SettingsRow {
                first: false
                last: true
                icon: PluginStore.installError !== "" ? "error" : "shield"
                iconColour: PluginStore.installError !== "" ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                label: PluginStore.installing ? qsTr("Installing…") : qsTr("A plugin runs inside the shell with the same access as this session.")
                subtext: PluginStore.installError !== "" ? PluginStore.installError : qsTr("The repository root must contain metadata.json.")
                subtextColour: PluginStore.installError !== "" ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                wrapSubtext: true

                TextButton {
                    text: qsTr("Install")
                    type: sourceUrlField.field.text !== "" ? TextButton.Filled : TextButton.Tonal
                    enabled: !PluginStore.installing && sourceUrlField.field.text !== ""
                    onClicked: PluginStore.installFromUrl(sourceUrlField.field.text)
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