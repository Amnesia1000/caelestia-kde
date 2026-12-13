pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Config
import qs.services
import "../modules/nexus/common/updateModel.js" as UpdateModel

Singleton {
    id: root

    enum Handoff {
        None,
        Pending,
        Running
    }

    property bool hasUpdate: false
    property string currentBranch: "main"
    property var commits: []
    property var availableBranches: ["main", "dev"]
    property var availableVersions: []
    readonly property string latestTag: root.availableVersions.length > 0 ? root.availableVersions[0] : ""
    readonly property string updateTarget: root.versionSummaryMode ? root.latestTag : (root.commits.length > 0 ? (root.commits[0].fullHash || root.commits[0].hash) : "")
    property int pendingCount: 0
    property bool versionSummaryMode: false
    property string currentVersion: "unknown"
    property string previousVersion: "unknown"
    property string installedCommitHash: ""
    readonly property var installedIdentity: UpdateModel.installedIdentity(root.commits, root.installedCommitHash)
    readonly property var newestIdentity: root.versionSummaryMode ? null : UpdateModel.newestIdentity(root.commits)
    readonly property string installedShort: {
        if (root.installedIdentity !== null && root.installedIdentity !== undefined)
            return root.installedIdentity.short;
        return root.installedCommitHash.substring(0, 7);
    }
    readonly property int loadedCommitCount: root.commits.length
    property string sinceTag: ""
    property int sinceCount: 0
    property var rangeCounts: ({
        total: 0,
        features: 0,
        fixes: 0,
        faster: 0,
        other: 0
    })

    property bool packagedUpdate: false

    /// What the last finished update recorded, and what a staging run downloaded. The
    /// updater runs in a terminal the shell cannot watch, so a file it writes is the only
    /// account of the outcome that survives the restart the update causes.
    property string lastResultStatus: ""
    property string lastResultLabel: ""
    property string lastResultCode: ""
    property bool lastResultLogout: false
    property string stagedLabel: ""

    property int progressIndex: 0
    property int progressTotal: 0
    property string progressText: ""
    property double progressAtMs: 0

    readonly property real progressFraction: root.progressTotal > 0 ? Math.min(1, root.progressIndex / root.progressTotal) : 0

    readonly property string stateDir: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/caelestia`

    property string _localCommit: ""
    property bool loaded: false
    property bool checkingUpdates: false

    property double lastCheckMs: 0
    property double lastCheckSuccessMs: 0
    property string checkError: ""

    property double latestReleaseMs: 0
    property double deferredUntilMs: 0
    property string deferredTarget: ""
    property string verifyStatus: ""
    property string verifyCheck: ""
    property var logLines: []
    property bool localOffBranch: false

    property int checkIntervalMs: 1800000

    property int devCommitLimit: 10
    property int devCommitOffset: 0
    property bool hasMoreCommits: false
    property bool loadingMoreCommits: false

    property int handoff: UpdateChecker.Handoff.None
    property string handoffVersion: ""
    property double _handoffStartedMs: 0
    property bool _reloadQueued: false

    readonly property int handoffProbeIntervalMs: 2000
    readonly property int handoffGraceMs: 10000
    readonly property bool checkingEnabled: GlobalConfig.general.checkUpdates
    readonly property bool checkFailed: root.checkError !== ""
    readonly property bool everChecked: root.lastCheckSuccessMs > 0

    readonly property bool securityUpdate: {
        const pattern = /cve-\d+|(?:^|[^a-z])security/i;
        const count = root.versionSummaryMode ? Math.min(1, root.commits.length) : Math.min(root.commits.length, root.pendingCount);
        for (let i = 0; i < count; i++) {
            const commit = root.commits[i] || {};
            if (pattern.test(commit.subject || "") || pattern.test(commit.details || ""))
                return true;
        }
        return false;
    }

    readonly property bool internalOnly: {
        if (root.versionSummaryMode || root.pendingCount === 0)
            return false;
        const internal = /^(refactor|style|docs|test|build|ci|chore)(\(|!?:)/;
        const count = Math.min(root.commits.length, root.pendingCount);
        for (let i = 0; i < count; i++) {
            const subject = root.commits[i].subject || "";
            if (!/^Merge pull request/.test(subject) && !internal.test(subject))
                return false;
        }
        return count > 0;
    }

    function clampBranch(branch: string): string {
        return (branch === "dev" || branch === "main") ? branch : "main";
    }

    function updaterArgs(version): list<string> {
        const branch = root.clampBranch(root.currentBranch);
        const ref = version === undefined ? root.handoffVersion : version;
        return ref !== "" ? ["caelestia-update", branch, ref] : ["caelestia-update", branch];
    }

    function stageArgs(version): list<string> {
        const args = root.updaterArgs(version);
        return [args[0], "--stage", ...args.slice(1)];
    }

    function defer(target, untilMs, reason): void {
        Quickshell.execDetached(["sh", "-c",
            'mkdir -p "$1" && printf "%s|%s|%s\\n" "$2" "$3" "$4" > "$1/deferral"',
            "--", root.stateDir, target || "", String(Math.floor((untilMs || 0) / 1000)), reason || ""]);
    }

    function clearResult(): void {
        root.lastResultStatus = "";
        root.lastResultLabel = "";
        root.lastResultCode = "";
        root.lastResultLogout = false;
        Quickshell.execDetached(["rm", "-f", `${root.stateDir}/last-update`]);
    }

    function parseRecord(line): var {
        const parts = line.trim().split("|");
        if (parts.length < 2 || parts[0] === "")
            return null;
        return {
            status: parts[0],
            label: parts[1],
            code: parts.length > 2 ? parts[2] : "",
            logout: parts.length > 3 && parts[3] === "1"
        };
    }

    function markHandoff(version): void {
        root.handoffVersion = version === undefined ? "" : version;
        root.handoff = UpdateChecker.Handoff.Pending;
        root._handoffStartedMs = Date.now();
        root.probeHandoff();
    }

    function dismissHandoff(): void {
        root.handoff = UpdateChecker.Handoff.None;
        root.handoffVersion = "";
    }

    function probeHandoff(): void {
        if (handoffProbe.running)
            return;
        handoffProbe.running = true;
    }

    function checkNow(branch): void {
        root.startCheck(branch === undefined ? "" : branch, true);
    }

    function checkInBackground(): void {
        root.startCheck("", false);
    }

    function startCheck(branch, manual) {
        // Only an automatic check honours the periodic-check setting: a user who
        // presses Check must get an answer even with checking switched off,
        // otherwise the setting turns the whole page into a dead end.
        if (!manual && !root.checkingEnabled)
            return;
        // Only an explicit branch pick re-points the tracked update channel;
        // background checks must not fight the channel the updater recorded from
        // the tree it actually installed (issue #565).
        if (branch !== "")
            root.currentBranch = root.clampBranch(branch);
        else
            root.currentBranch = root.clampBranch(root.currentBranch);
        const persistBranch = branch !== "";
        checkingUpdates = true;
        checkError = "";
        devCommitOffset = 0;
        hasMoreCommits = false;
        checkClaudeCodeUpdate();

        let bashCmd = `
    CURRENT_BRANCH="$1"
    LOCAL_COMMIT="$(cat \"$HOME/.config/quickshell/caelestia/.current_commit\" 2>/dev/null || true)"

ALLOWED_BRANCHES="main dev"
# One lookup for every channel: asking per branch meant a single failed
# request looked like the branch was gone, and the tracked channel was
# silently re-pointed at main (#1327).
REMOTE_HEADS="$(git -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=20 ls-remote --heads https://github.com/caelestia-kde/caelestia.git $ALLOWED_BRANCHES 2>/dev/null)"
if [ -z "$REMOTE_HEADS" ]; then
    echo "FAIL|GitHub is unreachable"
    exit 1
fi
LIVE_ALLOWED_BRANCHES=""
for b in $ALLOWED_BRANCHES; do
    if printf '%s\n' "$REMOTE_HEADS" | grep -q "refs/heads/$b$"; then
        LIVE_ALLOWED_BRANCHES="$LIVE_ALLOWED_BRANCHES,$b"
    fi
done
LIVE_ALLOWED_BRANCHES="$(printf '%s' "$LIVE_ALLOWED_BRANCHES" | sed 's/^,//')"
if [ -z "$LIVE_ALLOWED_BRANCHES" ]; then
    echo "FAIL|None of the update channels exist upstream"
    exit 1
fi
echo "BRANCHES|$LIVE_ALLOWED_BRANCHES"

if ! echo ",$LIVE_ALLOWED_BRANCHES," | grep -q ",$CURRENT_BRANCH,"; then
    CURRENT_BRANCH="main"
fi

if ! echo ",main,dev," | grep -q ",$CURRENT_BRANCH,"; then
    CURRENT_BRANCH="main"
fi

STATE_HELPER=""
for candidate in \
    "\${CAELESTIA_LIB_DIR:-}/update-state.sh" \
    "$HOME/.local/lib/caelestia/update-state.sh" \
    "/usr/share/caelestia/scripts/lib/update-state.sh"; do
    if [ -r "$candidate" ]; then
        STATE_HELPER="$candidate"
        break
    fi
done
if [ -n "$STATE_HELPER" ]; then
    . "$STATE_HELPER"
fi
if [ "$2" = "1" ] && command -v update_state_set_branch >/dev/null 2>&1; then
    update_state_set_branch "$HOME/.config/quickshell/caelestia" "$CURRENT_BRANCH" || true
fi
REPO="$HOME/.cache/caelestia-update-repo"
if [ ! -d "$REPO" ]; then
    if ! git clone --bare --filter=blob:none https://github.com/caelestia-kde/caelestia.git "$REPO" >/dev/null 2>&1; then
        echo "FAIL|Couldn't clone the update repository"
        exit 1
    fi
else
    if ! git -C "$REPO" fetch --force origin "$CURRENT_BRANCH:$CURRENT_BRANCH" >/dev/null 2>&1; then
        echo "FAIL|Couldn't fetch the latest commits"
        exit 1
    fi
fi

normalize_version() {
    printf '%s' "\${1#v}"
}

resolve_version() {
    local ref="$1"
    local ver
    ver="$(git -C "$REPO" show "$ref:.github/version.env" 2>/dev/null | sed -nE 's/^VERSION[[:space:]]*=[[:space:]]*([A-Za-z0-9._-]+).*/\\1/p' | head -n 1)"
    if [ -n "$ver" ]; then
        printf '%s' "$ver"
        return
    fi
    ver="$(git -C "$REPO" describe --tags --abbrev=0 "$ref" 2>/dev/null || true)"
    if [ -z "$ver" ]; then
        ver="$(git -C "$REPO" show "$ref:shell/CMakeLists.txt" 2>/dev/null | sed -nE 's/.*VERSION +"?([0-9]+\\.[0-9]+\\.[0-9]+).*/\\1/p' | head -n 1)"
    fi
    if [ -z "$ver" ]; then
        ver="unknown"
    fi
    printf '%s' "$ver"
}

if [ "$CURRENT_BRANCH" = "main" ]; then
    git -C "$REPO" fetch --tags origin >/dev/null 2>&1 || true

    CURRENT_VERSION_FILE="$HOME/.config/quickshell/caelestia/.current_version"
    FROM_VERSION=""
    if [ -f "$CURRENT_VERSION_FILE" ]; then
        FROM_VERSION="$(sed -nE 's/^VERSION[[:space:]]*=[[:space:]]*([A-Za-z0-9._-]+).*/\\1/p' "$CURRENT_VERSION_FILE" | head -n 1)"
    fi
    if [ -z "$FROM_VERSION" ] && [ -n "$LOCAL_COMMIT" ]; then
        FROM_VERSION="$(resolve_version "$LOCAL_COMMIT")"
    fi
    if [ -z "$FROM_VERSION" ] && [ -f "$HOME/.config/quickshell/caelestia/.github/version.env" ]; then
        FROM_VERSION="$(sed -nE 's/^VERSION[[:space:]]*=[[:space:]]*([A-Za-z0-9._-]+).*/\\1/p' "$HOME/.config/quickshell/caelestia/.github/version.env" | head -n 1)"
    fi
    VER_HELPER_DIR="$CAELESTIA_LIB_DIR"
    if [ -z "$VER_HELPER_DIR" ]; then
        VER_HELPER_DIR=/usr/lib/caelestia
    fi
    if [ -z "$FROM_VERSION" ] && [ -x "$VER_HELPER_DIR/version" ]; then
        FROM_VERSION="$("$VER_HELPER_DIR/version" -s 2>/dev/null | awk '{ sub(/,/, "", $2); print $2 }')"
    fi
    [ -n "$FROM_VERSION" ] || FROM_VERSION="unknown"
    FROM_VERSION="$(normalize_version "$FROM_VERSION")"

    TAG_LINES="$(git -C "$REPO" for-each-ref --sort=-creatordate --format='%(refname:short)|%(creatordate:iso8601-strict)' 'refs/tags/v*' 2>/dev/null || true)"
    LATEST_VERSION="$(printf '%s\n' "$TAG_LINES" | sed -n '1s/|.*//p')"
    PREVIOUS_VERSION="$(printf '%s\n' "$TAG_LINES" | sed -n '2s/|.*//p')"
    [ -n "$LATEST_VERSION" ] || LATEST_VERSION="$FROM_VERSION"
    [ -n "$PREVIOUS_VERSION" ] || PREVIOUS_VERSION="$LATEST_VERSION"
    LATEST_VERSION="$(normalize_version "$LATEST_VERSION")"
    PREVIOUS_VERSION="$(normalize_version "$PREVIOUS_VERSION")"
    echo "META|$FROM_VERSION|$LATEST_VERSION|$PREVIOUS_VERSION"

    if [ "$FROM_VERSION" != "$LATEST_VERSION" ] && [ "$FROM_VERSION" != "unknown" ] && [ -n "$LATEST_VERSION" ]; then
        DISTANCE="$(printf '%s\n' "$TAG_LINES" | cut -d'|' -f1 | nl -v0 | awk -v local="$FROM_VERSION" '
            { tag = $2; sub(/^v/, "", tag) }
            tag == local { print $1; found = 1; exit }
            END { if (!found) print -1 }
        ')"
        if ! [[ "$DISTANCE" =~ ^[0-9]+$ ]] || [ "$DISTANCE" -lt 1 ]; then
            DISTANCE=0
        fi
        if [ "$DISTANCE" -ge 1 ]; then
            echo "VERSION|$FROM_VERSION|$LATEST_VERSION|$DISTANCE"
        fi
    fi

    printf '%s\n' "$TAG_LINES" | while IFS='|' read -r tag created; do
        [ -n "$tag" ] || continue
        echo "RELEASE_TAG|$tag|$created"
    done

    PYTHON_BIN="$(command -v python3 || command -v python || true)"
    [ -n "$PYTHON_BIN" ] || exit 0

    FROM_VERSION="$FROM_VERSION" REPO="$REPO" "$PYTHON_BIN" - <<'PY'
import json
import os
import re
import subprocess
import sys
import urllib.request

def parse_whats_changed(text: str) -> str:
    txt = (text or "").replace("\\r", "")

    m = re.search(r"^#{2,3}\\s*What's Changed\\s*$", txt, flags=re.IGNORECASE | re.MULTILINE)
    if m:
        rest = txt[m.end():]
        next_header = re.search(r"^#{2,3}\\s+", rest, flags=re.MULTILINE)
        if next_header:
            txt = rest[:next_header.start()]
        else:
            txt = rest
    else:
        return ""

    txt = txt.strip()
    txt = re.sub(r"\\n{3,}", "\\n\\n", txt)
    txt = re.sub(r"[ \\t]+\\n", "\\n", txt)
    return txt[:1600]

def run_git(*args: str) -> str:
    repo = os.getenv("REPO") or ""
    cmd = ["git", "-C", repo, *args]
    return subprocess.check_output(cmd, text=True, stderr=subprocess.DEVNULL)

def fetch_releases() -> list:
    url = "https://api.github.com/repos/caelestia-kde/caelestia/releases?per_page=100"
    req = urllib.request.Request(url, headers={"User-Agent": "caelestia-update-checker"})
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            return json.loads(resp.read().decode("utf-8") or "[]")
    except Exception:
        return []

try:
    raw_tags = run_git("for-each-ref", "--sort=-creatordate", "--format=%(refname:short)|%(creatordate:iso8601-strict)", "refs/tags/v*")
except Exception:
    raise SystemExit(0)

tags = []
for line in (raw_tags or "").splitlines():
    if not line.strip() or "|" not in line:
        continue
    tag, created = line.split("|", 1)
    tag = tag.strip()
    if tag:
        tags.append({"tag": tag, "created": created.strip()})

if not tags:
    raise SystemExit(0)

release_map = {}
for rel in fetch_releases():
    if rel.get("draft") or rel.get("prerelease"):
        continue
    tag = (rel.get("tag_name") or "").strip()
    if not tag:
        continue
    release_map[tag] = {
        "published": (rel.get("published_at") or "").strip(),
        "body": parse_whats_changed(rel.get("body") or "")
    }

from_version = (os.getenv("FROM_VERSION") or "unknown").strip()
latest = tags[0]["tag"]
previous = tags[1]["tag"] if len(tags) > 1 else latest

def norm(v):
    return (v or "").lstrip("vV")

from_version = norm(from_version)
latest = norm(latest)
previous = norm(previous)

print(f"META|{from_version}|{latest}|{previous}")

tag_names = [norm(t["tag"]) for t in tags]
if from_version != latest and from_version != "unknown" and from_version in tag_names:
    distance = tag_names.index(from_version)
    if distance > 0:
        print(f"VERSION|{from_version}|{latest}|{distance}")

for t in tags:
    tag = t["tag"]
    rel = release_map.get(tag, {})
    out = {
        "tag": tag,
        "published": rel.get("published") or t.get("created") or "",
        "body": rel.get("body") or ""
    }
    print("RELEASE_JSON|" + json.dumps(out, separators=(",", ":"), ensure_ascii=False))
PY
else
    DEV_LOG_LIMIT=10
    DEV_SKIP=0
    git -C "$REPO" log --format="COMMIT%x1f%H%x1f%h%x1f%s%x1f%an%x1f%cI%x1f%P%x1f%d" --name-only --skip="$DEV_SKIP" -n "$DEV_LOG_LIMIT" "$CURRENT_BRANCH" 2>/dev/null | awk '/^COMMIT/ {print; next} NF {print "PATH\t" $0}'
    git -C "$REPO" log --merges --format="%H" --skip="$DEV_SKIP" -n "$DEV_LOG_LIMIT" "$CURRENT_BRANCH" 2>/dev/null | while IFS= read -r merge; do
        [ -n "$merge" ] || continue
        MERGE_COUNT="$(git -C "$REPO" rev-list --count --no-merges "$merge^1..$merge" 2>/dev/null || echo 0)"
        printf 'PRCOUNT\\037%s\\037%s\\n' "$merge" "$MERGE_COUNT"
        git -C "$REPO" log --no-merges --format="PRCHILD%x1f$merge%x1f%h%x1f%s%x1f%an" -n 6 "$merge^1..$merge" 2>/dev/null
        git -C "$REPO" diff --name-only "$merge^1" "$merge" 2>/dev/null | head -n 40 | awk -v m="$merge" '{ print "MPATH\t" m "\t" $0 }'
        MERGE_FILES="$(git -C "$REPO" diff --name-only "$merge^1" "$merge" 2>/dev/null | wc -l)"
        printf 'MFILECOUNT\\037%s\\037%s\\n' "$merge" "$((MERGE_FILES + 0))"
    done
    if [ -n "$LOCAL_COMMIT" ] && git -C "$REPO" merge-base --is-ancestor "$LOCAL_COMMIT" "$CURRENT_BRANCH" 2>/dev/null; then
        AHEAD_COUNT="$(git -C "$REPO" rev-list --count "$LOCAL_COMMIT..$CURRENT_BRANCH" 2>/dev/null || echo 0)"
    else
        AHEAD_COUNT=0
    fi
    [ -n "$AHEAD_COUNT" ] || AHEAD_COUNT=0
    echo "AHEAD|$AHEAD_COUNT"
    if [ "$AHEAD_COUNT" -gt "$DEV_LOG_LIMIT" ]; then echo "MORE|1"; else echo "MORE|0"; fi
    if [ "$AHEAD_COUNT" -gt 0 ] && [ -n "$LOCAL_COMMIT" ]; then
        git -C "$REPO" log --no-merges --format='%s' "$LOCAL_COMMIT..$CURRENT_BRANCH" 2>/dev/null | awk -F'[(:!]' '
            { n++; t = $1; if (t == "feat") f++; else if (t == "fix") x++; else if (t == "perf") p++; else o++ }
            END { printf "DIGEST|%d|%d|%d|%d|%d\\n", n+0, f+0, x+0, p+0, o+0 }
        '
    fi
    SINCE_TAG="$(git -C "$REPO" describe --tags --abbrev=0 "$CURRENT_BRANCH" 2>/dev/null || true)"
    if [ -n "$SINCE_TAG" ]; then
        echo "SINCE|$SINCE_TAG|$(git -C "$REPO" rev-list --count "$SINCE_TAG..$CURRENT_BRANCH" 2>/dev/null || echo 0)"
    fi
    LOCAL_FULL="$(git -C "$REPO" rev-parse --verify --quiet "$LOCAL_COMMIT^{commit}" 2>/dev/null || true)"
    if [ -n "$LOCAL_FULL" ] && git -C "$REPO" merge-base --is-ancestor "$LOCAL_FULL" "$CURRENT_BRANCH" 2>/dev/null; then
        if ! git -C "$REPO" rev-list -n "$DEV_LOG_LIMIT" "$CURRENT_BRANCH" 2>/dev/null | grep -qx "$LOCAL_FULL"; then
            git -C "$REPO" log -1 --format="LOCAL_COMMIT%x1f%H%x1f%h%x1f%s%x1f%an%x1f%cI%x1f%P%x1f%d" "$LOCAL_FULL" 2>/dev/null || true
        fi
    fi
    echo "LOCAL|$LOCAL_COMMIT"
fi
`
    gitProcess.command = ["bash", "-c", bashCmd, "update-check", currentBranch, persistBranch ? "1" : "0"];
        gitProcess.running = true;
    }

    function reload() {
        loaded = false;
        if (localCommitProcess.running) {
            root._reloadQueued = true;
            return;
        }
        localCommitProcess.running = true;
    }

    function loadMoreCommits(): void {
        if (root.loadingMoreCommits || !root.hasMoreCommits || root.currentBranch !== "dev")
            return;
        root.loadingMoreCommits = true;
        const moreCmd = `
REPO="$HOME/.cache/caelestia-update-repo"
BRANCH="$1"
SKIP="$2"
LIMIT="$3"
[ -d "$REPO" ] || exit 0
git -C "$REPO" log --format="COMMIT%x1f%H%x1f%h%x1f%s%x1f%an%x1f%cI%x1f%P%x1f%d" --name-only --skip="$SKIP" -n "$LIMIT" "$BRANCH" 2>/dev/null | awk '/^COMMIT/ {print; next} NF {print "PATH\t" $0}'
git -C "$REPO" log --merges --format="%H" --skip="$SKIP" -n "$LIMIT" "$BRANCH" 2>/dev/null | while IFS= read -r merge; do
    [ -n "$merge" ] || continue
    MERGE_COUNT="$(git -C "$REPO" rev-list --count --no-merges "$merge^1..$merge" 2>/dev/null || echo 0)"
    printf 'PRCOUNT\\037%s\\037%s\\n' "$merge" "$MERGE_COUNT"
    git -C "$REPO" log --no-merges --format="PRCHILD%x1f$merge%x1f%h%x1f%s%x1f%an" -n 6 "$merge^1..$merge" 2>/dev/null
    git -C "$REPO" diff --name-only "$merge^1" "$merge" 2>/dev/null | head -n 40 | awk -v m="$merge" '{ print "MPATH\t" m "\t" $0 }'
    MERGE_FILES="$(git -C "$REPO" diff --name-only "$merge^1" "$merge" 2>/dev/null | wc -l)"
    printf 'MFILECOUNT\\037%s\\037%s\\n' "$merge" "$((MERGE_FILES + 0))"
done
TOTAL="$(git -C "$REPO" rev-list --count "$BRANCH" 2>/dev/null || echo 0)"
if [ "$TOTAL" -gt "$((SKIP + LIMIT))" ]; then echo "MORE|1"; else echo "MORE|0"; fi
`;
        moreCommitsProcess.command = ["bash", "-c", moreCmd, "load-more", root.currentBranch, String(root.devCommitOffset), String(root.devCommitLimit)];
        moreCommitsProcess.running = true;
    }

    Component.onCompleted: {
        localCommitProcess.running = true;
        root.probeHandoff();
    }

    Process {
        id: localCommitProcess

        command: ["bash", "-c", `
CONFIG="$HOME/.config/quickshell/caelestia"
STATE_HELPER=""
for candidate in \
    "\${CAELESTIA_LIB_DIR:-}/update-state.sh" \
    "$HOME/.local/lib/caelestia/update-state.sh" \
    "/usr/share/caelestia/scripts/lib/update-state.sh"; do
    if [ -r "$candidate" ]; then
        STATE_HELPER="$candidate"
        break
    fi
done
if [ -n "$STATE_HELPER" ]; then
    . "$STATE_HELPER"
fi
if command -v update_state_read_commit >/dev/null 2>&1; then
    printf '%s|%s|%s|%s\\n' "$(update_state_read_commit "$CONFIG")" "$(update_state_read_branch "$CONFIG")" "$([ -x /usr/bin/caelestia-update ] && echo 1 || echo 0)" "$(sed -nE 's/^VERSION[[:space:]]*=[[:space:]]*//p' "$CONFIG/.current_version" 2>/dev/null | head -n 1)"
else
    printf '|main|%s|%s\\n' "$([ -x /usr/bin/caelestia-update ] && echo 1 || echo 0)" "$(sed -nE 's/^VERSION[[:space:]]*=[[:space:]]*//p' "$CONFIG/.current_version" 2>/dev/null | head -n 1)"
fi
`]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split("|");
                root._localCommit = parts[0];
                if (parts.length > 1 && parts[1] !== "") {
                    root.currentBranch = parts[1];
                }
                if (parts.length > 2)
                    root.packagedUpdate = parts[2] === "1";
                if (parts.length > 3 && parts[3] !== "")
                    root.currentVersion = parts[3];
                root.loaded = true;
                verifyProcess.running = true;
                root.checkInBackground();
            }
        }
        onExited: {
            if (root._reloadQueued) {
                root._reloadQueued = false;
                localCommitProcess.running = true;
            }
        }
    }

    Process {
        id: verifyProcess

        command: ["sh", "-c", 'H="$(command -v caelestia-verify-install 2>/dev/null || true)"; [ -n "$H" ] || H="$HOME/.local/bin/caelestia-verify-install"; [ -x "$H" ] && exec "$H"']
    }

    Process {
        id: gitProcess

        command: []
        onExited: code => {
            root.checkingUpdates = false;
            root.lastCheckMs = Date.now();
            if (root.checkError === "" && code !== 0)
                root.checkError = qsTr("The update check failed");
            if (root.checkError === "")
                root.lastCheckSuccessMs = Date.now();
        }

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const lines = text.trim().split("\n");
                    const parsedCommits = [];
                    const parsedVersions = [];
                    const byHash = new Map();
                    let lastCommit = null;
                    let parsedSinceTag = "";
                    let parsedSinceCount = 0;
                    let parsedRangeCounts = {
                        total: 0,
                        features: 0,
                        fixes: 0,
                        faster: 0,
                        other: 0
                    };
                    let parsedPendingCount = 0;
                    let parsedHasUpdate = false;
                    let parsedVersionSummaryMode = root.currentBranch === "main";
                    let parsedLocalCommitFull = "";
                    let parsedCommitCount = 0;
                    let parsedHasMore = false;
                    let parsedLatestMs = 0;
                    root.availableBranches = ["main", "dev"];

                    for (let i = 0; i < lines.length; i++) {
                        const line = lines[i].trim();
                        if (line === "") continue;
                        if (line.startsWith("FAIL|")) {
                            root.checkError = line.substring(5).trim() || qsTr("The update check failed");
                            continue;
                        }
                        if (line.startsWith("BRANCHES|")) {
                            root.availableBranches = line.substring(9).split(",").filter(b => b === "main" || b === "dev");
                            if (root.availableBranches.length === 0)
                                root.availableBranches = ["main"];
                            if (!root.availableBranches.includes(root.currentBranch)) {
                                root.currentBranch = "main";
                            }
                            continue;
                        }
                        if (line.startsWith("VERSION|")) {
                            const parts = line.split("|");
                            const count = parseInt(parts[3] || "0");
                            parsedVersionSummaryMode = true;
                            parsedPendingCount = isNaN(count) ? 1 : Math.max(1, count);
                            parsedHasUpdate = parsedPendingCount > 0;
                            continue;
                        }
                        if (line.startsWith("META|")) {
                            const parts = line.split("|");
                            root.currentVersion = parts[1] || "unknown";
                            root.previousVersion = parts[3] || parts[2] || "unknown";
                            parsedVersionSummaryMode = true;
                            continue;
                        }
                        if (line.startsWith("RELEASE_JSON|")) {
                            const payload = line.slice("RELEASE_JSON|".length);
                            parsedVersionSummaryMode = true;
                            try {
                                const rel = JSON.parse(payload);
                                const tag = rel.tag || "";
                                const published = rel.published || "";
                                const body = rel.body || "";
                                if (tag === "")
                                    continue;

                                const publishedMs = Date.parse(published);
                                if (!isNaN(publishedMs) && publishedMs > parsedLatestMs)
                                    parsedLatestMs = publishedMs;

                                parsedCommits.push({
                                    hash: qsTr("Release"),
                                    subject: tag,
                                    author: qsTr("GitHub release"),
                                    date: published ? new Date(published).toLocaleString(Qt.locale(), Locale.ShortFormat) : "",
                                    dateMs: isNaN(publishedMs) ? 0 : publishedMs,
                                    details: body
                                });
                                parsedVersions.push(tag);
                            } catch (_ignored) {
                            }
                            continue;
                        }
                        if (line.startsWith("RELEASE_TAG|")) {
                            const parts = line.split("|");
                            const tag = parts[1] || "";
                            const created = parts[2] || "";
                            parsedVersionSummaryMode = true;
                            if (tag === "")
                                continue;

                            const createdMs = Date.parse(created);
                            if (!isNaN(createdMs) && createdMs > parsedLatestMs)
                                parsedLatestMs = createdMs;

                            parsedCommits.push({
                                hash: qsTr("Release"),
                                subject: tag,
                                author: qsTr("Tag"),
                                date: created ? new Date(created).toLocaleString(Qt.locale(), Locale.ShortFormat) : "",
                                dateMs: isNaN(createdMs) ? 0 : createdMs,
                                details: ""
                            });
                            parsedVersions.push(tag);
                            continue;
                        }
                        if (line.startsWith("COMMIT\u001f") || line.startsWith("LOCAL_COMMIT\u001f")) {
                            const parts = line.split("\u001f");
                            parsedVersionSummaryMode = false;
                            const parentsField = (parts[6] || "").trim();
                            const parentCount = parentsField === "" ? 0 : parentsField.split(/\s+/).length;
                            const parsedDate = Date.parse(parts[5]);
                            const decorations = parts[7] || "";
                            const tags = [];
                            const tagPattern = /tag:\s*([^,)]+)/g;
                            let tagMatch;
                            while ((tagMatch = tagPattern.exec(decorations)) !== null)
                                tags.push(tagMatch[1].trim());
                            lastCommit = {
                                hash: parts[2] || "",
                                fullHash: parts[1] || "",
                                subject: parts[3] || "",
                                author: parts[4] || "",
                                date: isNaN(parsedDate) ? "" : new Date(parsedDate).toLocaleString(Qt.locale(), Locale.ShortFormat),
                                dateMs: isNaN(parsedDate) ? 0 : parsedDate,
                                isMerge: parentCount > 1,
                                tags: tags,
                                files: [],
                                fileCount: 0,
                                children: [],
                                childCount: 0
                            };
                            parsedCommits.push(lastCommit);
                            if (lastCommit.fullHash !== "")
                                byHash.set(lastCommit.fullHash, lastCommit);
                            if (line.startsWith("COMMIT\u001f"))
                                parsedCommitCount++;
                            continue;
                        }
                        if (line.startsWith("PATH\t")) {
                            if (lastCommit !== null)
                                lastCommit.files.push(line.substring(5));
                            continue;
                        }
                        if (line.startsWith("MPATH\t")) {
                            const parts = line.split("\t");
                            const target = byHash.get(parts[1]);
                            if (target !== undefined)
                                target.files.push(parts[2] || "");
                            continue;
                        }
                        if (line.startsWith("MFILECOUNT\u001f")) {
                            const parts = line.split("\u001f");
                            const target = byHash.get(parts[1]);
                            const count = parseInt(parts[2]);
                            if (target !== undefined)
                                target.fileCount = isNaN(count) ? 0 : count;
                            continue;
                        }
                        if (line.startsWith("PRCOUNT\u001f")) {
                            const parts = line.split("\u001f");
                            const target = byHash.get(parts[1]);
                            const count = parseInt(parts[2]);
                            if (target !== undefined)
                                target.childCount = isNaN(count) ? 0 : count;
                            continue;
                        }
                        if (line.startsWith("PRCHILD\u001f")) {
                            const parts = line.split("\u001f");
                            const target = byHash.get(parts[1]);
                            if (target !== undefined) {
                                target.children.push({
                                    hash: parts[2] || "",
                                    subject: parts[3] || "",
                                    author: parts[4] || ""
                                });
                                if (target.childCount < target.children.length)
                                    target.childCount = target.children.length;
                            }
                            continue;
                        }
                        if (line.startsWith("SINCE|")) {
                            const parts = line.split("|");
                            parsedSinceTag = parts[1] || "";
                            const count = parseInt(parts[2]);
                            parsedSinceCount = isNaN(count) ? 0 : count;
                            continue;
                        }
                        if (line.startsWith("DIGEST|")) {
                            const parts = line.split("|");
                            parsedRangeCounts = {
                                total: parseInt(parts[1]) || 0,
                                features: parseInt(parts[2]) || 0,
                                fixes: parseInt(parts[3]) || 0,
                                faster: parseInt(parts[4]) || 0,
                                other: parseInt(parts[5]) || 0
                            };
                            continue;
                        }
                        if (line.startsWith("LOCAL|")) {
                            parsedLocalCommitFull = line.substring(6).trim();
                            continue;
                        }
                        if (line.startsWith("AHEAD|")) {
                            const count = parseInt(line.substring(6).trim());
                            parsedVersionSummaryMode = false;
                            parsedPendingCount = isNaN(count) ? 0 : count;
                            parsedHasUpdate = parsedPendingCount > 0;
                            continue;
                        }
                        if (line.startsWith("MORE|")) {
                            parsedHasMore = line.substring(5).trim() === "1";
                            continue;
                        }
                        const parts = line.split("|");
                        if (parts.length >= 4) {
                            parsedVersionSummaryMode = false;
                            parsedCommits.push({
                                hash: parts[0],
                                subject: parts[1],
                                author: parts[2],
                                date: new Date(parts[3]).toLocaleString(Qt.locale(), Locale.ShortFormat)
                            });
                        }
                    }

                    if (!parsedVersionSummaryMode && parsedLocalCommitFull === "") {
                        parsedPendingCount = 0;
                        parsedHasUpdate = false;
                    }
                    root.installedCommitHash = parsedVersionSummaryMode ? "" : parsedLocalCommitFull;
                    root.sinceTag = parsedVersionSummaryMode ? "" : parsedSinceTag;
                    root.sinceCount = parsedVersionSummaryMode ? 0 : parsedSinceCount;
                    root.rangeCounts = parsedVersionSummaryMode ? {
                        total: 0,
                        features: 0,
                        fixes: 0,
                        faster: 0,
                        other: 0
                    } : parsedRangeCounts;

                    const byKey = new Map();
                    for (let i = 0; i < parsedCommits.length; i++) {
                        const commit = parsedCommits[i];
                        const key = commit.fullHash || `${commit.hash}|${commit.subject}`;
                        const seen = byKey.get(key);
                        if (seen === undefined)
                            byKey.set(key, commit);
                        else if (!seen.details && commit.details)
                            byKey.set(key, commit);
                    }
                    root.commits = Array.from(byKey.values());
                    let localFound = false;
                    if (parsedLocalCommitFull !== "") {
                        for (let i = 0; i < root.commits.length; i++) {
                            if (root.commits[i].fullHash === parsedLocalCommitFull) {
                                localFound = true;
                                break;
                            }
                        }
                    }
                    root.localOffBranch = !parsedVersionSummaryMode && parsedLocalCommitFull !== "" && !localFound;
                    if (parsedVersionSummaryMode) {
                        root.devCommitOffset = 0;
                        root.hasMoreCommits = false;
                    } else {
                        root.devCommitOffset = parsedCommitCount;
                        root.hasMoreCommits = parsedHasMore;
                    }
                    const uniqueVersions = [];
                    const seenVersions = new Set();
                    for (let i = 0; i < parsedVersions.length; i++) {
                        const v = parsedVersions[i];
                        if (seenVersions.has(v))
                            continue;
                        seenVersions.add(v);
                        uniqueVersions.push(v);
                    }
                    root.availableVersions = parsedVersionSummaryMode ? uniqueVersions : [];
                    if (parsedVersionSummaryMode) {
                        if (root.previousVersion === "unknown" && root.availableVersions.length > 1) {
                            root.previousVersion = root.availableVersions[1];
                        }
                    }
                    root.pendingCount = parsedPendingCount;
                    root.hasUpdate = parsedHasUpdate;
                    root.latestReleaseMs = parsedVersionSummaryMode ? parsedLatestMs : 0;
                    root.versionSummaryMode = parsedVersionSummaryMode;
                } catch(e) {
                    console.log("UpdateChecker git parse error:", e);
                }
            }
        }
    }

    Process {
        id: moreCommitsProcess

        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                root.loadingMoreCommits = false;
                try {
                    const lines = text.trim().split("\n");
                    const newCommits = [];
                    const byHash = new Map();
                    let lastCommit = null;
                    let hasMore = false;
                    for (let i = 0; i < lines.length; i++) {
                        const line = lines[i].trim();
                        if (line === "") continue;
                        if (line.startsWith("COMMIT\u001f")) {
                            const parts = line.split("\u001f");
                            const parentsField = (parts[6] || "").trim();
                            const parentCount = parentsField === "" ? 0 : parentsField.split(/\s+/).length;
                            const parsedDate = Date.parse(parts[5]);
                            const decorations = parts[7] || "";
                            const tags = [];
                            const tagPattern = /tag:\s*([^,)]+)/g;
                            let tagMatch;
                            while ((tagMatch = tagPattern.exec(decorations)) !== null)
                                tags.push(tagMatch[1].trim());
                            lastCommit = {
                                hash: parts[2] || "",
                                fullHash: parts[1] || "",
                                subject: parts[3] || "",
                                author: parts[4] || "",
                                date: isNaN(parsedDate) ? "" : new Date(parsedDate).toLocaleString(Qt.locale(), Locale.ShortFormat),
                                dateMs: isNaN(parsedDate) ? 0 : parsedDate,
                                isMerge: parentCount > 1,
                                tags: tags,
                                files: [],
                                fileCount: 0,
                                children: [],
                                childCount: 0
                            };
                            newCommits.push(lastCommit);
                            if (lastCommit.fullHash !== "")
                                byHash.set(lastCommit.fullHash, lastCommit);
                        } else if (line.startsWith("PATH\t")) {
                            if (lastCommit !== null)
                                lastCommit.files.push(line.substring(5));
                        } else if (line.startsWith("MPATH\t")) {
                            const parts = line.split("\t");
                            const target = byHash.get(parts[1]);
                            if (target !== undefined)
                                target.files.push(parts[2] || "");
                        } else if (line.startsWith("MFILECOUNT\u001f")) {
                            const parts = line.split("\u001f");
                            const target = byHash.get(parts[1]);
                            const count = parseInt(parts[2]);
                            if (target !== undefined)
                                target.fileCount = isNaN(count) ? 0 : count;
                        } else if (line.startsWith("PRCOUNT\u001f")) {
                            const parts = line.split("\u001f");
                            const target = byHash.get(parts[1]);
                            const count = parseInt(parts[2]);
                            if (target !== undefined)
                                target.childCount = isNaN(count) ? 0 : count;
                        } else if (line.startsWith("PRCHILD\u001f")) {
                            const parts = line.split("\u001f");
                            const target = byHash.get(parts[1]);
                            if (target !== undefined) {
                                target.children.push({
                                    hash: parts[2] || "",
                                    subject: parts[3] || "",
                                    author: parts[4] || ""
                                });
                                if (target.childCount < target.children.length)
                                    target.childCount = target.children.length;
                            }
                        } else if (line.startsWith("MORE|")) {
                            hasMore = line.substring(5).trim() === "1";
                        }
                    }

                    const seen = new Set();
                    for (let i = 0; i < root.commits.length; i++) {
                        const c = root.commits[i];
                        seen.add(c.fullHash || (c.hash + "|" + c.subject));
                    }
                    const unique = [];
                    for (let i = 0; i < newCommits.length; i++) {
                        const c = newCommits[i];
                        const key = c.fullHash || (c.hash + "|" + c.subject);
                        if (seen.has(key)) continue;
                        seen.add(key);
                        unique.push(c);
                    }
                    root.devCommitOffset += newCommits.length;
                    root.hasMoreCommits = hasMore;
                    root.commits = root.commits.concat(unique);
                } catch (e) {
                    console.log("UpdateChecker load-more parse error:", e);
                }
            }
        }
        onExited: _code => {
            root.loadingMoreCommits = false;
        }
    }

    property string claudeCodeVersion: ""

    property string claudeCodeLatestVersion: ""

    property bool claudeCodeChecking: false

    readonly property bool claudeCodeInstalled: claudeCodeVersion !== ""

    readonly property bool claudeCodeHasUpdate: claudeCodeInstalled
        && claudeCodeLatestVersion !== ""
        && claudeCodeLatestVersion !== claudeCodeVersion

    function checkClaudeCodeUpdate(): void {
        if (!GlobalConfig.ai.enableClaudeCode)
            return;
        claudeCodeChecking = true;
        claudeCodeProcess.running = false;
        claudeCodeProcess.running = true;
    }

    Process {
        id: claudeCodeProcess

        command: ["sh", "-c", `
BIN="$HOME/.local/bin/claude"
INSTALLED=""
[ -x "$BIN" ] && INSTALLED="$("$BIN" --version 2>/dev/null | grep -oE '[0-9]+\\.[0-9]+\\.[0-9]+' | head -1)"
LATEST="$(curl -fsSL --max-time 10 https://downloads.claude.ai/claude-code-releases/latest 2>/dev/null | head -1)"
case "$LATEST" in [0-9]*) ;; *) LATEST="" ;; esac
echo "$INSTALLED|$LATEST"
`]

        stdout: StdioCollector {
            onStreamFinished: {
                const parts = (text || "").trim().split("|");
                root.claudeCodeVersion = (parts[0] || "").trim();
                root.claudeCodeLatestVersion = (parts[1] || "").trim();
                root.claudeCodeChecking = false;
            }
        }
        onExited: root.claudeCodeChecking = false
    }

    Process {
        id: handoffProbe

        command: ["bash", "-c", `
LOCK="\${XDG_RUNTIME_DIR:-\${TMPDIR:-/tmp}}/caelestia-$UID/update.lock"
[ -e "$LOCK" ] || exit 0
command -v flock >/dev/null 2>&1 || exit 0
flock -n "$LOCK" true 2>/dev/null && exit 0
exit 1
`]
        onExited: code => {
            if (code === 1) {
                root.handoff = UpdateChecker.Handoff.Running;
                return;
            }
            if (root.handoff === UpdateChecker.Handoff.None)
                return;
            if (root.handoff === UpdateChecker.Handoff.Pending && Date.now() - root._handoffStartedMs <= root.handoffGraceMs)
                return;
            root.dismissHandoff();
            root.checkInBackground();
        }
    }

    Timer {
        interval: root.handoffProbeIntervalMs
        repeat: true
        running: root.handoff !== UpdateChecker.Handoff.None
        onTriggered: root.probeHandoff()
    }

    FileView {
        path: `${Quickshell.env("HOME")}/.config/quickshell/caelestia/.current_commit`
        watchChanges: true
        printErrors: false
        onFileChanged: root.reload()
    }

    // The account of the last run, written by caelestia-update as its final act. Read on
    // start because the update restarts the shell, which is the only moment it is news.
    FileView {
        id: resultFile

        path: `${root.stateDir}/last-update`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const record = root.parseRecord(text());
            root.lastResultStatus = record === null ? "" : record.status;
            root.lastResultLabel = record === null ? "" : record.label;
            root.lastResultCode = record === null ? "" : record.code;
            root.lastResultLogout = record !== null && record.logout;
        }
        onLoadFailed: {
            root.lastResultStatus = "";
            root.lastResultLabel = "";
            root.lastResultCode = "";
            root.lastResultLogout = false;
        }
    }

    FileView {
        id: stagedFile

        path: `${root.stateDir}/staged-update`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const record = root.parseRecord(text());
            root.stagedLabel = record === null ? "" : record.label;
        }
        onLoadFailed: root.stagedLabel = ""
    }

    FileView {
        id: progressFile

        path: `${root.stateDir}/progress`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const parts = text().trim().split("|");
            if (parts.length < 4) {
                root.progressTotal = 0;
                return;
            }
            root.progressIndex = parseInt(parts[0]) || 0;
            root.progressTotal = parseInt(parts[1]) || 0;
            root.progressText = parts[2] || "";
            root.progressAtMs = (parseFloat(parts[3]) || 0) * 1000;
        }
        onLoadFailed: root.progressTotal = 0
    }

    FileView {
        id: deferralFile

        path: `${root.stateDir}/deferral`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const parts = text().trim().split("|");
            root.deferredTarget = parts[0] || "";
            root.deferredUntilMs = (parseFloat(parts[1]) || 0) * 1000;
        }
        onLoadFailed: {
            root.deferredTarget = "";
            root.deferredUntilMs = 0;
        }
    }

    FileView {
        id: verifyFile

        path: `${root.stateDir}/verify`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const parts = text().trim().split("|");
            root.verifyStatus = parts[0] || "";
            root.verifyCheck = parts[1] || "";
        }
        onLoadFailed: {
            root.verifyStatus = "";
            root.verifyCheck = "";
        }
    }

    FileView {
        id: logFile

        path: `${root.stateDir}/update-log`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const lines = text().trim().split("\n").filter(line => line !== "");
            root.logLines = lines.slice(-10).reverse();
        }
        onLoadFailed: root.logLines = []
    }

    Timer {
        id: autoCheckTimer

        interval: root.checkIntervalMs
        repeat: true
        running: GlobalConfig.general.checkUpdates && root.loaded
        onTriggered: {
            if (!root.checkingUpdates)
                root.checkInBackground();
        }
    }
}
