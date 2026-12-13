pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtCore
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common
import "../common/updateModel.js" as UpdateModel

// The status of the install, presented the way the pane this is modelled on does it:
PageBase {
    id: root

    readonly property list<MenuItem> branchItems: branchVariants.instances

    readonly property var activeBranchItem: {
        const found = branchItems.find(function(i) {
            return i.text === UpdateChecker.currentBranch;
        });
        return found || (branchItems.length > 0 ? branchItems[0] : null);
    }

    property string selectedVersionId: ""
    property string pendingBranch: ""
    property bool launchFailed: false
    // Set when a run was started and has not yet shown a sign of life. The update has no
    // terminal to fail visibly in, so this is what notices that it never began.
    property bool awaitingStart: false
    property string backupError: ""
    property bool timelineExpanded: false
    property bool showInternal: false

    property bool configuredTerminalAvailable: true
    property bool konsoleAvailable: false

    readonly property bool branchDataLoading: root.pendingBranch !== "" && UpdateChecker.checkingUpdates

    readonly property var entries: UpdateModel.deriveEntries({
        versionSummaryMode: UpdateChecker.versionSummaryMode,
        availableVersions: UpdateChecker.availableVersions,
        currentVersion: UpdateChecker.currentVersion,
        commits: UpdateChecker.commits,
        installedCommitHash: UpdateChecker.installedCommitHash,
        offBranch: UpdateChecker.localOffBranch
    })

    readonly property var shown: UpdateModel.disclosure(root.entries, root.timelineExpanded, root.showInternal, 1)

    readonly property var selection: {
        const entry = UpdateModel.entryById(root.entries, root.selectedVersionId);
        return entry === null ? null : {
            id: entry.id,
            state: entry.state,
            label: entry.label
        };
    }

    readonly property var status: UpdateStatus.describe(root.selection, root.launchFailed)

    readonly property var preview: UpdateModel.previewEntry(root.entries, root.selectedVersionId)
    readonly property string notesText: root.preview !== null && root.preview.isRelease ? UpdateModel.formatNotes(root.preview.details) : ""
    readonly property string releaseUrl: root.preview !== null && root.preview.isRelease ? root.preview.url : ""

    readonly property list<string> terminalCommand: root.configuredTerminalAvailable ? GlobalConfig.general.apps.terminal : ["konsole"]
    readonly property bool terminalAvailable: root.configuredTerminalAvailable || root.konsoleAvailable
    readonly property bool busy: UpdateChecker.checkingUpdates && root.status.primary === null

    readonly property string backupDir: UpdateChecker.packagedUpdate ? "~/.cache/caelestia-kde/backups" : "~/.config/caelestia-update/backups"
    property string lastBackup: ""

    readonly property var holdItem: {
        const items = holdVariants.instances;
        for (let i = 0; i < items.length; i++) {
            if (items[i].value === GlobalConfig.general.updates.holdDays)
                return items[i];
        }
        return items.length > 0 ? items[0] : null;
    }

    readonly property string undoText: root.lastBackup !== "" ? root.lastBackup : qsTr("None yet")
    readonly property string targetText: UpdateChecker.updateTarget !== "" ? UpdateChecker.updateTarget : UpdateChecker.currentBranch
    readonly property string verifyText: UpdateChecker.verifyStatus === "ok" ? qsTr("The last install checked out") : UpdateChecker.verifyStatus === "failed" ? qsTr("Failed: %1").arg(UpdateChecker.verifyCheck) : qsTr("Not checked since an install")

    readonly property int inset: Tokens.padding.largeIncreased

    function runAction(key): void {
        if (key === "check") {
            root.checkNow();
        } else if (key === "turnOn") {
            GlobalConfig.general.checkUpdates = true;
            root.checkNow();
        } else if (key === "restore") {
            confirmDialog.open();
        } else if (key === "install" || key === "reinstall" || key === "reopen") {
            root.launchUpdater();
        } else if (key === "terminal") {
            root.runInTerminal();
        } else if (key === "stage") {
            root.stageUpdate();
        } else if (key === "copy") {
            root.copyCommand();
        } else if (key === "defer") {
            root.deferUpdate();
        } else if (key === "clear") {
            root.selectedVersionId = "";
        } else if (key === "dismiss") {
            UpdateChecker.dismissHandoff();
        } else if (key === "dismissResult") {
            UpdateChecker.clearResult();
        }
    }

    function checkNow(): void {
        root.launchFailed = false;
        UpdateChecker.checkNow();
    }

    function deferUpdate(): void {
        const target = root.selection !== null ? root.selection.id : UpdateChecker.updateTarget;
        UpdateChecker.defer(target, Date.now() + 24 * 60 * 60 * 1000, "later");
    }

    function stepLabel(key): string {
        if (key === "check")
            return qsTr("Check");
        if (key === "download")
            return qsTr("Download");
        if (key === "apply")
            return qsTr("Apply");
        if (key === "verify")
            return qsTr("Verify");
        return qsTr("Load");
    }

    function logLineText(line): string {
        const parts = String(line).split("|");
        if (parts.length < 5)
            return String(line);
        const when = parts[0] !== "" ? new Date(parts[0]).toLocaleString(Qt.locale(), Locale.ShortFormat) : "";
        const from = parts[1] !== "" ? parts[1] : qsTr("unknown");
        const to = parts[2] !== "" ? parts[2] : parts[3];
        const result = parts[4];
        return `${when} · ${from} → ${to} · ${result}`;
    }

    function copyCommand(): void {
        const version = root.selectedVersionId === "" ? undefined : root.selectedVersionId;
        const command = UpdateChecker.updaterArgs(version).join(" ");
        Quickshell.execDetached(["sh", "-c", "printf %s \"$1\" | wl-copy", "--", command]);
    }

    // The terminal holds its window open afterwards: the update restarts the shell and its
    // output is what the user needs to read. The arguments are exec'd as they are - naming
    // the program again would hand the updater "caelestia-update" as its first argument,
    // which is not a branch, so it falls back to main and drops the version asked for.
    function terminalInvocation(command): list<string> {
        const exe = root.terminalCommand.length > 0 ? root.terminalCommand[0].split("/").pop() : "";
        return exe === "konsole" ? [...root.terminalCommand, "-e", ...command] : [...root.terminalCommand, ...command];
    }

    function launchInTerminal(args): void {
        if (!root.terminalAvailable) {
            root.launchFailed = true;
            return;
        }
        const hold = '"$@"; s=$?; printf "\\n[update exited with status %s] Press Enter to close..." "$s"; read -r _';
        Launch.exec(root.terminalInvocation(["sh", "-c", hold, "sh", ...args]));
    }

    // The update runs on its own, not in a terminal the user has to watch: it restarts the
    // shell by the end, so its progress comes back through the record it writes, and the
    // pane keeps working while it runs. The terminal stays available as the escape hatch
    // for an escalation prompt or a failure worth reading.
    function launchUpdater(): void {
        root.launchFailed = false;
        const version = root.selectedVersionId !== ""
            ? root.selectedVersionId
            : UpdateChecker.versionSummaryMode && UpdateChecker.latestTag !== ""
                ? UpdateChecker.latestTag
                : UpdateChecker.handoffVersion;
        root.selectedVersionId = "";
        Launch.exec(UpdateChecker.updaterArgs(version));
        UpdateChecker.markHandoff(version);
        root.awaitingStart = true;
    }

    function runInTerminal(): void {
        root.launchFailed = false;
        const version = UpdateChecker.handoffVersion;
        root.launchInTerminal(UpdateChecker.updaterArgs(version));
        UpdateChecker.markHandoff(version);
    }

    function stageUpdate(): void {
        root.launchFailed = false;
        const version = root.selectedVersionId === "" ? undefined : root.selectedVersionId;
        root.launchInTerminal(UpdateChecker.stageArgs(version));
    }

    title: qsTr("Updates")

    Item {
        visible: false

        Timer {
            interval: 20000
            repeat: false
            running: root.awaitingStart && UpdateChecker.handoff === UpdateChecker.Handoff.Pending && UpdateChecker.progressTotal === 0
            onTriggered: {
                root.awaitingStart = false;
                root.launchFailed = true;
            }
        }

        Connections {
            function onProgressTotalChanged(): void {
                if (UpdateChecker.progressTotal === 0)
                    return;
                root.awaitingStart = false;
                root.launchFailed = false;
            }

            function onHandoffChanged(): void {
                if (UpdateChecker.handoff !== UpdateChecker.Handoff.Pending)
                    root.awaitingStart = false;
            }

            function onLastResultStatusChanged(): void {
                if (UpdateChecker.lastResultStatus !== "")
                    root.launchFailed = false;
            }

            target: UpdateChecker
        }

        Connections {
            function onCheckingUpdatesChanged(): void {
                if (!UpdateChecker.checkingUpdates)
                    root.pendingBranch = "";
            }

            target: UpdateChecker
        }

        Variants {
            id: branchVariants

            model: UpdateChecker.availableBranches

            MenuItem {
                required property string modelData

                text: modelData
                icon: "call_split"
            }
        }

        Variants {
            id: holdVariants

            model: [0, 2, 7, 14]

            MenuItem {
                required property int modelData

                text: modelData === 0 ? qsTr("Offer immediately") : qsTr("%1 days").arg(modelData)
                icon: "schedule"
                value: modelData
            }
        }
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        ConnectedRect {
            first: true
            last: true
            Layout.fillWidth: true
            implicitHeight: statusRow.implicitHeight + Tokens.padding.medium * 2

            RowLayout {
                id: statusRow

                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    leftMargin: root.inset
                    rightMargin: root.inset
                    topMargin: Tokens.padding.medium
                }
                spacing: Tokens.spacing.medium

                StyledRect {
                    Layout.alignment: Qt.AlignTop
                    implicitWidth: Tokens.padding.largeIncreased * 2
                    implicitHeight: implicitWidth
                    radius: Tokens.rounding.large
                    color: Qt.alpha(Colours.palette.m3primary, 0.22)

                    MaterialIcon {
                        anchors.centerIn: parent
                        fontStyle: Tokens.font.icon.medium
                        text: root.status.icon
                        color: root.status.highlight ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: Tokens.spacing.extraSmall

                    StyledText {
                        Layout.fillWidth: true
                        text: root.status.title
                        font: Tokens.font.body.builders.medium.weight(Font.DemiBold).build()
                        color: Colours.palette.m3onSurface
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: root.status.detail
                        font: NexusStyle.secondaryFont
                        color: Colours.palette.m3onSurfaceVariant
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: Tokens.spacing.extraSmall
                        visible: root.status.stepper !== undefined
                        spacing: Tokens.spacing.small

                        Repeater {
                            model: root.status.stepper ?? []

                            delegate: RowLayout {
                                required property var modelData

                                spacing: Tokens.spacing.extraSmall

                                MaterialIcon {
                                    fontStyle: Tokens.font.icon.small
                                    text: modelData.state === "done" ? "check_circle" : modelData.state === "active" ? "progress_activity" : modelData.state === "failed" ? "error" : "radio_button_unchecked"
                                    color: modelData.state === "done" || modelData.state === "active" ? Colours.palette.m3primary : modelData.state === "failed" ? Colours.palette.m3error : Colours.palette.m3outline
                                }

                                StyledText {
                                    text: root.stepLabel(modelData.key)
                                    font: NexusStyle.secondaryFont
                                    color: modelData.state === "pending" ? Colours.palette.m3outline : Colours.palette.m3onSurfaceVariant
                                }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                        }
                    }

                    StyledRect {
                        Layout.fillWidth: true
                        Layout.topMargin: Tokens.spacing.extraSmall
                        implicitHeight: Tokens.padding.small
                        visible: root.status.progress !== undefined && root.status.progress > 0
                        radius: Tokens.rounding.full
                        color: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)

                        StyledRect {
                            anchors {
                                left: parent.left
                                top: parent.top
                                bottom: parent.bottom
                            }
                            width: parent.width * Math.max(0, Math.min(1, root.status.progress))
                            radius: Tokens.rounding.full
                            color: Colours.palette.m3primary

                            Behavior on width {
                                Anim {
                                    type: Anim.FastEffects
                                }
                            }
                        }
                    }
                }

                TextButton {
                    Layout.alignment: Qt.AlignVCenter
                    visible: root.status.dismissible
                    text: qsTr("Dismiss")
                    type: TextButton.Text
                    font: Tokens.font.body.small
                    horizontalPadding: Tokens.padding.medium
                    verticalPadding: Tokens.padding.small
                    onClicked: root.runAction("dismiss")
                }

                TextButton {
                    Layout.alignment: Qt.AlignVCenter
                    visible: root.status.secondary !== null
                    text: root.status.secondary !== null ? root.status.secondary.label : ""
                    type: TextButton.Text
                    font: Tokens.font.body.small
                    horizontalPadding: Tokens.padding.medium
                    verticalPadding: Tokens.padding.small
                    onClicked: root.runAction(root.status.secondary.key)
                }

                IconTextButton {
                    Layout.alignment: Qt.AlignVCenter
                    visible: root.busy || root.status.primary !== null
                    disabled: root.busy
                    text: root.busy ? qsTr("Checking…") : (root.status.primary !== null ? root.status.primary.label : "")
                    icon: root.busy ? "refresh" : (root.status.primary !== null ? root.status.primary.icon : "")
                    type: TextButton.Filled
                    font: Tokens.font.body.small
                    horizontalPadding: Tokens.padding.large
                    verticalPadding: Tokens.padding.small
                    onClicked: {
                        if (root.status.primary !== null)
                            root.runAction(root.status.primary.key);
                    }
                }
            }
        }

        ConnectedRect {
            first: true
            last: true
            Layout.fillWidth: true
            implicitHeight: safetyBlock.implicitHeight + Tokens.padding.medium * 2

            ColumnLayout {
                id: safetyBlock

                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    leftMargin: root.inset
                    rightMargin: root.inset
                    topMargin: Tokens.padding.medium
                }
                spacing: Tokens.spacing.extraSmall

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    MaterialIcon {
                        fontStyle: Tokens.font.icon.small
                        text: "history"
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("Undo point")
                        font: NexusStyle.secondaryFont
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    StyledText {
                        text: root.undoText
                        font: NexusStyle.secondaryFont
                        color: Colours.palette.m3onSurface
                        elide: Text.ElideLeft
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    MaterialIcon {
                        fontStyle: Tokens.font.icon.small
                        text: "system_update_alt"
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("Next")
                        font: NexusStyle.secondaryFont
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    StyledText {
                        text: root.targetText
                        font: NexusStyle.secondaryFont
                        color: Colours.palette.m3onSurface
                        elide: Text.ElideRight
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    MaterialIcon {
                        fontStyle: Tokens.font.icon.small
                        text: UpdateChecker.verifyStatus === "failed" ? "error" : UpdateChecker.verifyStatus === "ok" ? "check_circle" : "info"
                        color: UpdateChecker.verifyStatus === "failed" ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("Install check")
                        font: NexusStyle.secondaryFont
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    StyledText {
                        text: root.verifyText
                        font: NexusStyle.secondaryFont
                        color: UpdateChecker.verifyStatus === "failed" ? Colours.palette.m3error : Colours.palette.m3onSurface
                        elide: Text.ElideRight
                    }
                }
            }
        }

        ConnectedRect {
            first: true
            last: true
            visible: root.selectedVersionId !== "" && root.notesText !== ""
            Layout.fillWidth: true
            implicitHeight: notesBlock.implicitHeight + root.inset * 2

            ColumnLayout {
                id: notesBlock

                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    leftMargin: root.inset
                    rightMargin: root.inset
                    topMargin: root.inset
                }
                spacing: Tokens.spacing.small

                StyledText {
                    Layout.fillWidth: true
                    text: qsTr("Release notes")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurface
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.notesText
                    font: NexusStyle.secondaryFont
                    color: Colours.palette.m3onSurfaceVariant
                    wrapMode: Text.Wrap
                }

                TextButton {
                    visible: root.releaseUrl !== ""
                    text: qsTr("Open on GitHub")
                    type: TextButton.Text
                    font: NexusStyle.secondaryFont
                    horizontalPadding: Tokens.padding.medium
                    verticalPadding: Tokens.padding.extraSmall
                    onClicked: Qt.openUrlExternally(root.releaseUrl)
                }
            }
        }

        // proximity is what says they belong to the same decision.
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            ToggleRow {
                first: true
                last: !GlobalConfig.general.checkUpdates
                text: qsTr("Automatic Updates")
                subtext: qsTr("Checked every 30 minutes, and once when the shell starts")
                checked: GlobalConfig.general.checkUpdates
                onToggled: GlobalConfig.general.checkUpdates = checked
            }

            SelectRow {
                visible: GlobalConfig.general.checkUpdates
                enabled: !root.branchDataLoading
                label: qsTr("Update channel")
                subtext: UpdateChecker.currentBranch === "main" ? qsTr("Stable releases") : qsTr("Development builds (may be unstable)")
                menuItems: root.branchItems
                active: root.activeBranchItem
                fallbackText: UpdateChecker.currentBranch
                fallbackIcon: "call_split"
                onSelected: function(item) {
                    // SelectRow emits this when the menu is cancelled and on every arrow
                    // key, so a pick that matches the channel already followed must not
                    // start a check, let alone write that channel to the state again.
                    if (item.text === UpdateChecker.currentBranch)
                        return;
                    root.selectedVersionId = "";
                    root.pendingBranch = item.text;
                    UpdateChecker.checkNow(item.text);
                }
            }

            SelectRow {
                visible: GlobalConfig.general.checkUpdates && UpdateChecker.currentBranch === "main"
                label: qsTr("Wait before offering a release")
                subtext: qsTr("A new release is offered once it has settled")
                menuItems: holdVariants.instances
                active: root.holdItem
                fallbackText: qsTr("%1 days").arg(GlobalConfig.general.updates.holdDays)
                fallbackIcon: "schedule"
                onSelected: function(item) {
                    const days = parseInt(item.value);
                    if (!isNaN(days))
                        GlobalConfig.general.updates.holdDays = days;
                }
            }

            ToggleRow {
                visible: GlobalConfig.general.checkUpdates
                text: qsTr("System packages")
                subtext: qsTr("Also notify about distribution and Flatpak updates. Turn off if your system already does")
                checked: GlobalConfig.general.checkSystemUpdates
                onToggled: GlobalConfig.general.checkSystemUpdates = checked
            }

            NavRow {
                last: true
                visible: GlobalConfig.general.checkUpdates
                icon: "folder"
                label: qsTr("Backup folder")
                status: root.backupError !== "" ? root.backupError : qsTr("Your settings are saved here before each update")
                onClicked: {
                    root.backupError = "";
                    backupFolderProcess.running = true;
                }
            }
        }

        ConnectedRect {
            first: true
            last: true
            Layout.fillWidth: true
            implicitHeight: historyBlock.implicitHeight + Tokens.padding.medium * 2

            ColumnLayout {
                id: historyBlock

                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    leftMargin: root.inset
                    rightMargin: root.inset
                    topMargin: Tokens.padding.medium
                }
                spacing: Tokens.spacing.small

                Repeater {
                    model: UpdateChecker.logLines

                    delegate: StyledText {
                        required property string modelData

                        Layout.fillWidth: true
                        text: root.logLineText(modelData)
                        font: NexusStyle.secondaryFont
                        color: Colours.palette.m3onSurfaceVariant
                        wrapMode: Text.Wrap
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.extraSmall

                    StyledText {
                        Layout.fillWidth: true
                        text: root.shown.isCommitList ? qsTr("Commit history") : qsTr("Version history")
                        font: Tokens.font.body.small
                        color: Colours.palette.m3onSurface
                    }

                    TextButton {
                        visible: !root.timelineExpanded && root.shown.hiddenByCap > 0
                        text: qsTr("More…")
                        type: TextButton.Text
                        font: NexusStyle.secondaryFont
                        horizontalPadding: Tokens.padding.medium
                        verticalPadding: Tokens.padding.extraSmall
                        onClicked: root.timelineExpanded = true
                    }

                    TextButton {
                        visible: root.timelineExpanded && root.shown.capped
                        text: qsTr("Less")
                        type: TextButton.Text
                        font: NexusStyle.secondaryFont
                        horizontalPadding: Tokens.padding.medium
                        verticalPadding: Tokens.padding.extraSmall
                        onClicked: root.timelineExpanded = false
                    }

                    TextButton {
                        visible: root.shown.internalCount > 0
                        text: root.showInternal ? qsTr("Hide internal") : qsTr("Internal (%1)").arg(root.shown.internalCount)
                        type: TextButton.Text
                        font: NexusStyle.secondaryFont
                        horizontalPadding: Tokens.padding.medium
                        verticalPadding: Tokens.padding.extraSmall
                        onClicked: root.showInternal = !root.showInternal
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: UpdateChecker.packagedUpdate && root.shown.entries.length > 0
                    text: qsTr("Your package manager chooses the version that gets installed, so this list is reference only")
                    font: NexusStyle.secondaryFont
                    color: Colours.palette.m3onSurfaceVariant
                    wrapMode: Text.Wrap
                }

                UpdateTimeline {
                    Layout.fillWidth: true
                    visible: root.shown.entries.length > 0
                    entries: root.shown.entries
                    selectedId: root.selectedVersionId
                    selectable: !UpdateChecker.packagedUpdate
                    selectAction: root.selection !== null ? UpdateStatus.selectionAction(root.selection.state, root.selection.label) : null
                    onEntryClicked: (entryId, entryState) => {
                        root.selectedVersionId = root.selectedVersionId === entryId ? "" : entryId;
                    }
                    onActionRequested: key => root.runAction(key)
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: !root.branchDataLoading && root.entries.length === 0
                    text: qsTr("No history yet.")
                    font: NexusStyle.secondaryFont
                    color: Colours.palette.m3onSurfaceVariant
                    wrapMode: Text.Wrap
                }

                TextButton {
                    visible: root.shown.isCommitList && UpdateChecker.hasMoreCommits
                    text: UpdateChecker.loadingMoreCommits ? qsTr("Loading…") : qsTr("Load older commits")
                    type: TextButton.Text
                    font: NexusStyle.secondaryFont
                    horizontalPadding: Tokens.padding.medium
                    verticalPadding: Tokens.padding.extraSmall
                    disabled: UpdateChecker.loadingMoreCommits
                    onClicked: UpdateChecker.loadMoreCommits()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: root.inset
            Layout.rightMargin: root.inset
            spacing: Tokens.spacing.small

            Item {
                Layout.fillWidth: true
            }

            TextButton {
                text: qsTr("Troubleshooting")
                type: TextButton.Text
                font: NexusStyle.secondaryFont
                horizontalPadding: Tokens.padding.medium
                verticalPadding: Tokens.padding.extraSmall
                onClicked: Qt.openUrlExternally("https://github.com/caelestia-kde/caelestia/blob/main/docs/TROUBLESHOOTING.md#10-update-issues")
            }
        }

        Process {
            id: terminalCheck

            command: ["bash", "-c", "command -v \"$1\" >/dev/null 2>&1", "--", GlobalConfig.general.apps.terminal[0] || ""]
            running: true
            onExited: code => {
                root.configuredTerminalAvailable = code === 0;
                if (code === 0)
                    root.launchFailed = false;
            }
        }

        Process {
            id: konsoleCheck

            command: ["bash", "-c", "command -v konsole >/dev/null 2>&1"]
            running: true
            onExited: code => root.konsoleAvailable = code === 0
        }

        Process {
            id: backupListing

            command: ["sh", "-c", 'ls -1t "$1" 2>/dev/null | head -n 1', "--", Paths.absolutePath(root.backupDir)]
            running: UpdateChecker.loaded
            stdout: StdioCollector {
                onStreamFinished: root.lastBackup = text.trim()
            }
        }

        Process {
            id: backupFolderProcess

            command: ["sh", "-c",
                'dir="$1"; shift; mkdir -p "$dir" && exec "$@" "$dir"',
                "--",
                Paths.absolutePath(root.backupDir)
            ].concat(GlobalConfig.general.apps.explorer)
            onExited: code => {
                if (code !== 0)
                    root.backupError = qsTr("Couldn't open the folder. It is at %1").arg(root.backupDir);
            }
        }

        UpdateConfirmDialog {
            id: confirmDialog

            toVersion: root.selection !== null ? root.selection.label : ""
            fromVersion: UpdateChecker.currentVersion !== "unknown" ? UpdateChecker.currentVersion : ""
            onConfirmed: root.launchUpdater()
        }
    }
}
