pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common
import "../common/PluginManifest.js" as Manifest
import "../common/PluginCapabilities.js" as Capabilities
import "../common/PluginCatalog.js" as Catalog

PageBase {
    id: root

    property int filter: 0
    property string query: ""
    property string sort: "official"
    property var activeChips: []

    readonly property var filters: [
        { key: 0, label: qsTr("Browse") },
        { key: 1, label: qsTr("Installed") },
        { key: 2, label: qsTr("Updates") }
    ]

    readonly property string remoteBase: "https://raw.githubusercontent.com/caelestia-kde/plugins/" + PluginStore.branch + "/"
    readonly property int updateCount: PluginStore.updatesAvailable.length
    readonly property int installedCount: PluginLoader.plugins.length
    readonly property int availableCount: Math.max(0, PluginStore.storePlugins.length - root.installedCount)

    readonly property var installedIds: PluginLoader.plugins.map(plugin => plugin.id)

    readonly property int columns: root.cappedWidth >= 640 ? 2 : 1

    // Browse is the catalogue: what can be installed that is not installed already. Installed
    // plugins belong to the Installed tab, and only the ones with an update to the Updates tab.
    readonly property var installedRows: {
        if (root.filter === 0)
            return [];
        const rows = [];
        for (const plugin of PluginLoader.plugins) {
            if (root.filter === 2 && PluginStore.updatesAvailable.indexOf(plugin.id) === -1)
                continue;
            if (!Catalog.matches(plugin, root.query))
                continue;
            rows.push(Object.assign({}, plugin, { updated: PluginStore.updatedFor(plugin.id) }));
        }
        return Catalog.sort(rows, root.sort);
    }

    readonly property var storeRows: {
        if (root.filter !== 0)
            return [];
        const out = [];
        for (const entry of PluginStore.storePlugins) {
            if (root.installedIds.indexOf(entry.pluginId) !== -1)
                continue;
            if (!Catalog.matches(entry, root.query))
                continue;
            out.push(entry);
        }
        return Catalog.sort(Catalog.filter(out, root.activeChips), root.sort);
    }

    // Both sides of provenance, then one chip per category the catalogue actually uses.
    readonly property var facetChips: {
        const facets = Catalog.facets(PluginStore.storePlugins);
        const out = [];
        for (const id of facets.provenance)
            out.push({ id: id, label: id === "official" ? qsTr("Official") : qsTr("Community") });
        for (const id of facets.categories)
            out.push({ id: id, label: root.categoryLabel(id) });
        return out;
    }

    readonly property bool hasRows: root.installedRows.length > 0 || root.storeRows.length > 0
    // Only when there is nothing to show yet. A reload that follows an update keeps the rows
    // that are already there, so its placeholders cannot be left behind on the page.
    readonly property bool pending: !root.hasRows && (!PluginLoader.loaded || PluginStore.loading)

    readonly property bool emptyError: root.filter === 0 && PluginStore.error
    readonly property bool emptyFiltered: root.filter === 0 && (root.query !== "" || root.activeChips.length > 0)

    readonly property string emptyIcon: {
        if (root.emptyError)
            return "error";
        if (root.emptyFiltered)
            return "search_off";
        if (root.filter === 2)
            return "task_alt";
        return "extension_off";
    }

    readonly property string emptyTitle: {
        if (root.emptyError)
            return qsTr("The store could not be reached");
        if (root.emptyFiltered)
            return root.query !== "" ? qsTr("Nothing matches %1").arg(root.query) : qsTr("Nothing matches these filters");
        if (root.filter === 0)
            return qsTr("Everything in the store is installed");
        if (root.filter === 1)
            return qsTr("No plugins installed");
        return qsTr("Everything is up to date");
    }

    readonly property string emptyBody: {
        if (root.emptyError)
            return PluginStore.errorMessage;
        if (root.emptyFiltered)
            return qsTr("Try another search, or clear what you are looking for.");
        if (root.filter === 1)
            return qsTr("Plugins you install from the store are listed here.");
        return "";
    }

    readonly property string emptyAction: {
        if (root.emptyError)
            return qsTr("Try again");
        if (root.emptyFiltered)
            return qsTr("Clear search");
        if (root.filter === 1)
            return qsTr("Browse the store");
        return "";
    }

    readonly property string sortLabel: {
        if (root.sort === "updated")
            return qsTr("Recently updated");
        if (root.sort === "name")
            return qsTr("Name (A–Z)");
        return qsTr("Official first");
    }

    readonly property string metaText: {
        const count = root.storeRows.length;
        const noun = count === 1 ? qsTr("1 plugin") : qsTr("%1 plugins").arg(count);
        return noun + " · " + root.sortLabel;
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

    function toggleChip(id): void {
        const next = root.activeChips.slice();
        const at = next.indexOf(id);
        if (at === -1)
            next.push(id);
        else
            next.splice(at, 1);
        root.activeChips = next;
    }

    function clearSearchAndFilters(): void {
        searchBar.text = "";
        root.query = "";
        root.activeChips = [];
    }

    function runEmptyAction(): void {
        if (root.emptyError)
            PluginStore.fetchIndex(PluginStore.branch);
        else if (root.emptyFiltered)
            root.clearSearchAndFilters();
        else if (root.filter === 1)
            root.filter = 0;
    }

    function updatedText(value): string {
        if (!value)
            return "";
        const date = new Date(value);
        if (isNaN(date.getTime()))
            return "";
        return qsTr("Updated %1").arg(Qt.formatDate(date, "d MMM"));
    }

    function cardMeta(entry): string {
        const parts = [];
        if (entry.category)
            parts.push(root.categoryLabel(entry.category));
        const when = root.updatedText(entry.updated);
        if (when !== "")
            parts.push(when);
        return parts.join(" · ");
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
        if (PluginStore.storePlugins.length === 0)
            PluginStore.fetchIndex(PluginStore.branch);
    }

    Item {
        visible: false

        Variants {
            id: sortVariants

            model: [
                { value: "official", label: qsTr("Official first"), icon: "verified" },
                { value: "updated", label: qsTr("Recently updated"), icon: "schedule" },
                { value: "name", label: qsTr("Name (A–Z)"), icon: "sort_by_alpha" }
            ]

            MenuItem {
                required property var modelData

                text: modelData.label
                icon: modelData.icon
                trailingIcon: modelData.value === root.sort ? "check" : ""
                value: modelData.value
            }
        }

        Menu {
            id: sortMenu

            attachTo: sortButton
            marginY: Tokens.spacing.small
            items: sortVariants.instances

            onItemSelected: item => {
                if (item && item.value)
                    root.sort = item.value;
            }
        }
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            SearchBar {
                id: searchBar

                Layout.fillWidth: true
                placeholderText: qsTr("Search plugins")
                onTextChanged: root.query = text
            }

            IconButton {
                id: sortButton

                Layout.alignment: Qt.AlignVCenter
                isRound: true
                type: IconButton.Tonal
                icon: "sort"
                onClicked: sortMenu.expanded = !sortMenu.expanded
            }

            TextButton {
                Layout.alignment: Qt.AlignVCenter
                visible: root.filter === 0
                text: qsTr("Install from URL…")
                type: TextButton.Text
                onClicked: sourceDialog.openDialog()
            }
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
                    icon: ""
                    iconSize: Tokens.font.body.small.pointSize
                    horizontalPadding: Tokens.padding.medium
                    verticalPadding: Tokens.spacing.small
                    toggled: root.filter === modelData.key
                    onClicked: root.filter = modelData.key
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            visible: root.filter === 0 && root.facetChips.length > 0
            spacing: Tokens.spacing.small

            Repeater {
                model: root.facetChips

                delegate: FilterChip {
                    required property var modelData

                    label: modelData.label
                    selected: root.activeChips.indexOf(modelData.id) !== -1
                    onClicked: root.toggleChip(modelData.id)
                }
            }

            FilterChip {
                visible: root.activeChips.length > 0
                label: qsTr("Clear filters")
                onClicked: root.activeChips = []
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

        GridLayout {
            Layout.fillWidth: true
            visible: root.pending && root.filter === 0
            columns: root.columns
            columnSpacing: Tokens.spacing.medium
            rowSpacing: Tokens.spacing.medium

            Repeater {
                model: 4

                delegate: StyledRect {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 164
                    radius: Tokens.rounding.large
                    color: Colours.layer(Colours.palette.m3surfaceContainerHigh, 1)
                    opacity: 0.4
                }
            }
        }

        Repeater {
            model: root.pending && root.filter !== 0 ? (root.filter === 2 ? 2 : 3) : 0

            delegate: StyledRect {
                Layout.fillWidth: true
                implicitHeight: 78
                radius: Tokens.rounding.large
                color: Colours.layer(Colours.palette.m3surfaceContainerHigh, 1)
                opacity: 0.4
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            visible: root.filter === 0 && root.storeRows.length > 0
            text: root.metaText
            font: Tokens.font.label.small
            color: Colours.palette.m3onSurfaceVariant
            elide: Text.ElideRight
        }

        GridLayout {
            Layout.fillWidth: true
            visible: root.filter === 0 && root.storeRows.length > 0
            columns: root.columns
            columnSpacing: Tokens.spacing.medium
            rowSpacing: Tokens.spacing.medium

            Repeater {
                model: root.storeRows

                delegate: PluginCard {
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    title: modelData.name
                    version: modelData.version || ""
                    description: modelData.description || ""
                    author: modelData.authorName || ""
                    official: modelData.official === true
                    iconText: Manifest.iconText(modelData.icon)
                    iconUrl: Manifest.iconUrl(modelData.icon, "", root.remoteBase + (modelData.path || ""))
                    capabilities: modelData.capabilities ? modelData.capabilities : []
                    fullAccess: modelData.capabilities ? modelData.capabilities.length === 0 : false
                    meta: root.cardMeta(modelData)
                    busy: PluginStore.installing && PluginStore.installingId === modelData.pluginId
                    blocked: PluginStore.installing && PluginStore.installingId !== modelData.pluginId
                    onActivated: root.nState.openPluginDetail(modelData.pluginId)
                    onInstallRequested: PluginStore.installPlugin(modelData.pluginId, modelData.path, PluginStore.branch, modelData.restart)
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: root.filter !== 0 && root.installedRows.length > 0
            spacing: Tokens.spacing.small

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
                    showTransition: root.filter === 2
                    busy: PluginStore.installing && PluginStore.installingId === modelData.id
                    onActivated: root.nState.openPluginDetail(modelData.id)
                    onToggleRequested: value => root.setEnabled(modelData, value)
                    onUpdateRequested: PluginStore.installPlugin(modelData.id, modelData.path, PluginStore.branch, modelData.restart)
                }
            }
        }

        ConnectedRect {
            Layout.fillWidth: true
            visible: !root.pending && !root.hasRows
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
                    text: root.emptyIcon
                    fontStyle: Tokens.font.icon.large
                    color: root.emptyError ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.extraSmall

                    StyledText {
                        Layout.fillWidth: true
                        text: root.emptyTitle
                        font: Tokens.font.title.medium
                        color: Colours.palette.m3onSurface
                        wrapMode: Text.Wrap
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: root.emptyBody !== ""
                        text: root.emptyBody
                        font: NexusStyle.secondaryFont
                        color: Colours.palette.m3onSurfaceVariant
                        wrapMode: Text.Wrap
                    }
                }

                TextButton {
                    visible: root.emptyAction !== ""
                    text: root.emptyAction
                    type: TextButton.Tonal
                    onClicked: root.runEmptyAction()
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

        PluginSourceDialog {
            id: sourceDialog
        }
    }
}