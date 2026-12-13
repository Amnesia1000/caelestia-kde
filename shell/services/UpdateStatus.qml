pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.services
import "../modules/nexus/common/updateFlow.js" as UpdateFlow

Singleton {
    id: root

    property double now: Date.now()

    readonly property var current: root.describe(null, false)

    function action(key, label, icon): var {
        return {
            key: key,
            label: label,
            icon: icon
        };
    }

    function card(icon, title, detail, primary, secondary, extra): var {
        const result = {
            icon: icon,
            title: title,
            detail: detail,
            primary: primary === undefined ? null : primary,
            secondary: secondary === undefined ? null : secondary,
            dismissible: false,
            highlight: false
        };
        if (extra !== undefined) {
            for (const key in extra)
                result[key] = extra[key];
        }
        return result;
    }

    function formatDuration(ms: real): string {
        const seconds = Math.max(0, Math.floor(ms / 1000));
        if (seconds < 60)
            return qsTr("less than a minute");
        const minutes = Math.floor(seconds / 60);
        if (minutes < 60)
            return qsTr("%1 min").arg(minutes);
        const hours = Math.floor(minutes / 60);
        if (hours < 24)
            return qsTr("%1 h").arg(hours);
        return qsTr("%1 d").arg(Math.floor(hours / 24));
    }

    function versionText(): string {
        const version = UpdateChecker.currentVersion;
        return version === "unknown" || version === "" ? "" : version;
    }

    function checkTiming(): string {
        if (UpdateChecker.checkingUpdates)
            return qsTr("checking now");
        if (!UpdateChecker.everChecked)
            return qsTr("not checked yet");
        const parts = [qsTr("checked %1 ago").arg(root.formatDuration(root.now - UpdateChecker.lastCheckSuccessMs))];
        if (UpdateChecker.checkingEnabled && UpdateChecker.handoff === UpdateChecker.Handoff.None)
            parts.push(qsTr("next in %1").arg(root.formatDuration(UpdateChecker.lastCheckSuccessMs + UpdateChecker.checkIntervalMs - root.now)));
        return parts.join(" · ");
    }

    function baseDetail(): string {
        const parts = [];
        const version = root.versionText();
        if (version !== "")
            parts.push(version);
        if (UpdateChecker.checkFailed) {
            parts.push(UpdateChecker.everChecked ? qsTr("last success %1 ago").arg(root.formatDuration(root.now - UpdateChecker.lastCheckSuccessMs)) : qsTr("never checked successfully"));
            parts.push(UpdateChecker.checkError);
            return parts.join(" · ");
        }
        parts.push(root.checkTiming());
        return parts.join(" · ");
    }

    function latestVersion(): string {
        const versions = UpdateChecker.availableVersions;
        return versions.length > 0 ? versions[0].replace(/^v/i, "") : "";
    }

    function selectionTitle(state, label): string {
        if (state === "past")
            return qsTr("Restore %1?").arg(label);
        if (state === "current")
            return qsTr("Reinstall %1?").arg(label);
        return qsTr("Update to %1?").arg(label);
    }

    function selectionAction(state, label): var {
        if (state === "past")
            return root.action("restore", qsTr("Restore %1").arg(label), "history");
        if (state === "current")
            return root.action("reinstall", qsTr("Reinstall %1").arg(label), "replay");
        return root.action("install", qsTr("Update to %1").arg(label), "system_update_alt");
    }

    function handoffDetail(): string {
        return UpdateChecker.packagedUpdate ? qsTr("Log out and back in when it finishes") : qsTr("The shell restarts, or asks you to log out if it was rebuilt");
    }

    function afterwardsText(): string {
        return UpdateChecker.packagedUpdate ? qsTr("also upgrades system packages") : qsTr("the shell restarts or asks you to log out");
    }

    function updateDetail(): string {
        const detail = root.baseDetail();
        if (UpdateChecker.stagedLabel !== "")
            return qsTr("Downloaded and ready to apply");
        return UpdateChecker.packagedUpdate ? qsTr("%1 · %2").arg(detail).arg(root.afterwardsText()) : detail;
    }

    function selectionDetail(state): string {
        const parts = [];
        const version = root.versionText();
        if (version !== "")
            parts.push(qsTr("From %1").arg(version));
        if (state === "past")
            parts.push(qsTr("older version"));
        parts.push(qsTr("settings are backed up"));
        parts.push(root.afterwardsText());
        return parts.join(" · ");
    }

    function selectionIcon(state): string {
        if (state === "past")
            return "history";
        if (state === "current")
            return "replay";
        return "system_update_alt";
    }

    function flowInput(selection, launchFailed): var {
        return {
            now: root.now,
            checking: UpdateChecker.checkingUpdates,
            checkFailed: UpdateChecker.checkFailed,
            hasUpdate: UpdateChecker.hasUpdate,
            versionMode: UpdateChecker.versionSummaryMode,
            pendingCount: UpdateChecker.pendingCount,
            latestLabel: UpdateChecker.latestTag,
            latestDateMs: UpdateChecker.latestReleaseMs,
            holdDays: GlobalConfig.general.updates.holdDays,
            deferredUntilMs: UpdateChecker.deferredUntilMs,
            deferredTarget: UpdateChecker.deferredTarget,
            targetId: selection !== null && selection !== undefined ? selection.id : UpdateChecker.updateTarget,
            staged: UpdateChecker.stagedLabel !== "",
            progressIndex: UpdateChecker.progressIndex,
            progressTotal: UpdateChecker.progressTotal,
            progressAtMs: UpdateChecker.progressAtMs,
            handoff: UpdateChecker.handoff === UpdateChecker.Handoff.Running ? "running" : UpdateChecker.handoff === UpdateChecker.Handoff.Pending ? "pending" : "none",
            resultStatus: UpdateChecker.lastResultStatus,
            resultLogout: UpdateChecker.lastResultLogout,
            verifyStatus: UpdateChecker.verifyStatus,
            launchFailed: launchFailed,
            selected: selection !== null && selection !== undefined,
            security: UpdateChecker.securityUpdate,
            internalOnly: UpdateChecker.internalOnly,
            offBranch: UpdateChecker.localOffBranch,
            packaged: UpdateChecker.packagedUpdate
        };
    }

    function withFlow(card, flow): var {
        card.phase = flow.phase;
        card.urgency = flow.urgency;
        card.stepper = flow.stepper;
        card.canStage = flow.canStage;
        card.canApply = flow.canApply;
        card.canDefer = flow.canDefer;
        card.canRetry = flow.canRetry;
        card.heldUntilMs = flow.heldUntilMs;
        card.deferred = flow.deferred;
        if (flow.progressFraction > 0)
            card.progress = flow.progressFraction;
        return card;
    }

    function dayText(ms): string {
        return ms > 0 ? Qt.formatDateTime(new Date(ms), "ddd d MMM") : "";
    }

    function describe(selection, launchFailed): var {
        const flow = UpdateFlow.derive(root.flowInput(selection, launchFailed));
        const selectedId = selection !== null && selection !== undefined ? selection.id : undefined;
        const command = UpdateChecker.updaterArgs(selectedId).join(" ");
        const latest = root.latestVersion();
        const dismissResult = root.action("dismissResult", qsTr("Dismiss"), "close");
        const terminalAction = root.action("terminal", qsTr("Run in terminal"), "open_in_new");

        if (launchFailed) {
            return root.withFlow(root.card("error", qsTr("Couldn't start the update"), qsTr("Run %1 in a terminal instead").arg(command), root.action("copy", qsTr("Copy command"), "content_copy"), terminalAction, {
                highlight: true
            }), flow);
        }

        if (flow.phase === "applying") {
            if (UpdateChecker.progressTotal > 0 && root.now - UpdateChecker.progressAtMs < 60000) {
                const step = qsTr("Step %1 of %2").arg(UpdateChecker.progressIndex).arg(UpdateChecker.progressTotal);
                return root.withFlow(root.card("sync", UpdateChecker.progressText, step, null, terminalAction, {
                    dismissible: true,
                    highlight: true
                }), flow);
            }
            return root.withFlow(root.card("terminal", qsTr("Updating in the terminal"), root.handoffDetail(), terminalAction, root.action("copy", qsTr("Copy command"), "content_copy"), {
                dismissible: true,
                highlight: true
            }), flow);
        }

        if (flow.phase === "starting") {
            return root.withFlow(root.card("terminal", qsTr("Starting the update…"), qsTr("Running %1").arg(command), terminalAction, root.action("copy", qsTr("Copy command"), "content_copy"), {
                dismissible: true,
                highlight: true
            }), flow);
        }

        if (flow.phase === "rolledback") {
            return root.withFlow(root.card("history", qsTr("Update rolled back"), qsTr("The version installed before it was restored"), dismissResult, null, {
                highlight: true
            }), flow);
        }

        if (flow.phase === "failed") {
            if (UpdateChecker.verifyStatus === "failed") {
                const check = UpdateChecker.verifyCheck !== "" ? qsTr("Verification failed: %1").arg(UpdateChecker.verifyCheck) : qsTr("Run the update again to see why");
                return root.withFlow(root.card("error", qsTr("The installed update did not check out"), check, dismissResult, terminalAction, {
                    highlight: true
                }), flow);
            }
            const label = UpdateChecker.lastResultLabel;
            return root.withFlow(root.card("error", qsTr("The last update did not finish"), label === "" ? qsTr("Run the update again to see why") : qsTr("%1 did not finish").arg(label), dismissResult, null, {
                highlight: true
            }), flow);
        }

        if (flow.phase === "succeeded") {
            const label = UpdateChecker.lastResultLabel;
            const named = /^v?\d/.test(label);
            const logout = qsTr("Log out and back in to load it");
            const detail = UpdateChecker.lastResultLogout ? logout : named ? "" : qsTr("The %1 channel was updated").arg(label);
            return root.withFlow(root.card("check_circle", named ? qsTr("Updated to %1").arg(label) : qsTr("Update finished"), detail, null, dismissResult, {}), flow);
        }

        if (flow.phase === "downloaded") {
            return root.withFlow(root.card("download_done", qsTr("Update downloaded"), root.updateDetail(), root.action("install", qsTr("Restart & Update"), "system_update_alt"), root.action("check", qsTr("Check again"), "refresh"), {
                highlight: true
            }), flow);
        }

        if (flow.phase === "checking") {
            return root.withFlow(root.card("sync", qsTr("Checking for updates…"), root.baseDetail(), null, null), flow);
        }

        if (flow.phase === "unknown") {
            return root.withFlow(root.card("cloud_off", qsTr("Couldn't check for updates"), root.baseDetail(), root.action("check", qsTr("Try again"), "refresh"), null, {
                highlight: true
            }), flow);
        }

        if (flow.phase === "held") {
            const title = latest !== "" ? qsTr("Caelestia %1 is out").arg(latest) : qsTr("An update is waiting");
            const detail = qsTr("Released %1 ago · offered from %2").arg(root.formatDuration(root.now - UpdateChecker.latestReleaseMs)).arg(root.dayText(flow.heldUntilMs));
            return root.withFlow(root.card("schedule", title, detail, root.action("install", qsTr("Update now"), "system_update_alt"), root.action("defer", qsTr("Later"), "schedule"), {
                highlight: true
            }), flow);
        }

        if (flow.phase === "deferred") {
            const title = latest !== "" ? qsTr("Caelestia %1 is waiting").arg(latest) : qsTr("An update is waiting");
            const detail = qsTr("Offered again %1").arg(root.dayText(UpdateChecker.deferredUntilMs));
            return root.withFlow(root.card("schedule", title, detail, root.action("install", qsTr("Update now"), "system_update_alt"), root.action("check", qsTr("Check again"), "refresh"), {
                highlight: true
            }), flow);
        }

        if (selection !== null && selection !== undefined) {
            const clear = root.action("clear", qsTr("Clear selection"), "close");
            return root.withFlow(root.card(root.selectionIcon(selection.state), root.selectionTitle(selection.state, selection.label), root.selectionDetail(selection.state), root.selectionAction(selection.state, selection.label), clear, {
                highlight: true
            }), flow);
        }

        if (flow.phase === "available" && UpdateChecker.hasUpdate) {
            const title = UpdateChecker.versionSummaryMode
                ? (latest !== "" ? qsTr("Caelestia %1 is available").arg(latest) : qsTr("An update is available"))
                : qsTr("%1 new commits on %2").arg(UpdateChecker.pendingCount).arg(UpdateChecker.currentBranch);
            const primary = root.action("install", latest !== "" && UpdateChecker.versionSummaryMode ? qsTr("Update to %1").arg(latest) : qsTr("Update now"), "system_update_alt");
            const secondary = UpdateChecker.packagedUpdate && GlobalConfig.general.updates.autoStage
                ? root.action("stage", qsTr("Download first"), "download")
                : root.action("defer", qsTr("Later"), "schedule");
            return root.withFlow(root.card("update", title, root.updateDetail(), primary, secondary, {
                highlight: true
            }), flow);
        }

        if (flow.phase === "local") {
            return root.withFlow(root.card("build", qsTr("Running a local build"), qsTr("This revision is not on the update channel, so there is nothing to compare it with"), root.action("check", qsTr("Check again"), "refresh"), null), flow);
        }

        if (!UpdateChecker.checkingEnabled) {
            return root.withFlow(root.card("sync_disabled", qsTr("Update checking is off"), root.baseDetail(), root.action("turnOn", qsTr("Turn on"), "sync"), null), flow);
        }

        if (root.versionText() === "") {
            return root.withFlow(root.card("help", qsTr("Installed version unknown"), root.baseDetail(), root.action("check", qsTr("Check again"), "refresh"), null), flow);
        }

        return root.withFlow(root.card("check_circle", qsTr("You're up to date"), root.baseDetail(), null, root.action("check", qsTr("Check again"), "refresh")), flow);
    }

    Timer {
        interval: 15000
        repeat: true
        running: true
        onTriggered: root.now = Date.now()
    }
}
