pragma Singleton

import qs.services.api
import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Services

Item {
    id: storeRoot

    property bool loading: false
    property bool error: false
    property string errorMessage: ""

    property bool installing: false
    property string installProgress: ""
    property string installError: ""

    // id of the plugin currently being installed, for per-row progress feedback
    property string installingId: ""
    property var updatesAvailable: []

    // The branch every part of the store reads. It lives here rather than on the page so
    // a check made before the settings page exists uses the same one the page shows.
    property string branch: "main"

    // An update run installs one plugin at a time, because the install process is shared.
    // The queue is what is left to install, and the counts are what the button reads.
    property bool updatingAll: false
    property var updateQueue: []
    property int updateTotal: 0
    property int updateDone: 0

    property bool restartRequired: false

    property var installedPluginIds: []
    property bool baselineLoaded: false

    property var indexData: null
    property ListModel storePlugins: ListModel {}

    signal indexFetched()
    signal installedStateChanged()

    function compareVersions(a, b) {
        const pa = String(a || "").split(".");
        const pb = String(b || "").split(".");
        const len = Math.max(pa.length, pb.length);
        for (let i = 0; i < len; i++) {
            const na = parseInt(pa[i], 10);
            const va = isNaN(na) ? 0 : na;
            const nb = parseInt(pb[i], 10);
            const vb = isNaN(nb) ? 0 : nb;
            if (va !== vb)
                return va < vb ? -1 : 1;
        }
        return 0;
    }

    function checkForUpdates() {
        const installed = {};
        for (let i = 0; i < CaelestiaApi.plugins.available.count; i++) {
            const p = CaelestiaApi.plugins.available.get(i);
            installed[p.id || p.name] = p.version || "";
        }
        const updates = [];
        for (let i = 0; i < storePlugins.count; i++) {
            const sp = storePlugins.get(i);
            const id = sp.pluginId || sp.id;
            if (id && installed[id] !== undefined && compareVersions(installed[id], sp.version) < 0)
                updates.push(id);
        }
        const previous = updatesAvailable;
        const fresh = updates.filter(id => previous.indexOf(id) === -1);
        updatesAvailable = updates;
        // Only what this check turned up is worth a notification: the check runs again on
        // every index fetch, and the same three updates every few hours is noise.
        if (fresh.length === 1) {
            Toaster.toast(qsTr("Plugin update available"), qsTr("1 plugin can be updated"), "update");
        } else if (fresh.length > 1) {
            Toaster.toast(qsTr("Plugin updates available"), qsTr("%1 plugins can be updated").arg(fresh.length), "update");
        }
    }

    // Installs every plugin the index has a newer version of, one at a time. The queue is
    // taken now rather than followed live: a check landing mid-run must not add to it.
    function updateAll() {
        if (installing || updatingAll)
            return;

        const queue = [];
        for (let i = 0; i < updatesAvailable.length; i++) {
            const id = updatesAvailable[i];
            let path = "";
            let restart = false;
            for (let j = 0; j < storePlugins.count; j++) {
                const sp = storePlugins.get(j);
                if ((sp.pluginId || sp.id) === id) {
                    path = sp.path || "";
                    restart = sp.restart === true || sp.restart === "true";
                    break;
                }
            }
            queue.push({ id: id, path: path, restart: restart });
        }
        if (queue.length === 0)
            return;

        updateQueue = queue;
        updateTotal = queue.length;
        updateDone = 0;
        updatingAll = true;
        startNextUpdate();
    }

    function startNextUpdate() {
        if (updateQueue.length === 0) {
            updatingAll = false;
            return;
        }
        const next = updateQueue[0];
        updateQueue = updateQueue.slice(1);
        installPlugin(next.id, next.path, storeRoot.branch, next.restart);
    }

    function fetchIndex(branch, quiet) {
        let fetchBranch = isValidRef(branch) ? branch : storeRoot.branch;
        loading = true;
        error = false;
        errorMessage = "";
        fetchProc.quiet = quiet === true;

        // Seed installed IDs from disk baseline if not done yet
        // (handles the race condition where fetchIndex resolves before PluginLoader's pluginsReloaded)
        if (!baselineLoaded && CaelestiaApi.plugins.available.count > 0) {
            baselineLoaded = true;
            let ids = [];
            let av = CaelestiaApi.plugins.available;
            for (let i = 0; i < av.count; i++)
                ids.push(av.get(i).id);
            installedPluginIds = ids;
            console.log("PluginStore: baseline seeded in fetchIndex:", JSON.stringify(ids));
        }

        fetchProc.command = ["curl", "-sfL", "https://raw.githubusercontent.com/caelestia-kde/plugins/" + fetchBranch + "/index.json"];
        fetchProc.running = true;
    }

    // Store ids come from a remote index and become filesystem paths, so only
    // plain directory names are accepted.
    function isValidPluginId(id) {
        return typeof id === "string" && /^[A-Za-z0-9][A-Za-z0-9._-]*$/.test(id) && !id.includes("..");
    }

    // The ref comes from the same remote index and is handed to git as a refspec. A name
    // git would read as an option, or one carrying a range, is not a branch anyone
    // publishes, so it is refused before it reaches the command line.
    function isValidRef(ref) {
        return typeof ref === "string" && ref.length <= 128 && /^[A-Za-z0-9][A-Za-z0-9._\/-]*$/.test(ref) && !ref.includes("..");
    }

    // A plugin is cloned from a URL the user typed. Only the two transports that name a
    // host are offered, and nothing git or the shell would treat as an option.
    function isValidGitUrl(url) {
        if (typeof url !== "string" || url === "" || url.length > 2048)
            return false;
        if (/[\s]/.test(url) || url.startsWith("-") || url.includes(".."))
            return false;
        return /^https:\/\/[A-Za-z0-9._~:\/?#\[\]@!$&'()*+,;=%-]+$/.test(url)
            || /^git@[A-Za-z0-9._-]+:[A-Za-z0-9._\/-]+$/.test(url);
    }

    function installPlugin(id, repoPath, branch, restart) {
        if (!isValidPluginId(id)) {
            console.warn("PluginStore: refusing to install plugin with unsafe id:", id);
            return;
        }

        let installBranch = isValidRef(branch) ? branch : "main";
        if (installBranch !== (branch || "main"))
            console.warn("PluginStore: refusing unsafe branch name, using main instead:", branch);

        // repoPath must be a relative path inside the store repo. Installed plugins
        // report an absolute *install* dir as their path, which must never be used
        // here - it would make the clone step target itself and wipe the plugin.
        let actualRepoPath = (typeof repoPath === "string" && repoPath !== "" && !repoPath.startsWith("/") && !repoPath.includes("..")) ? repoPath : ("plugins/" + id);

        installing = true;
        installingId = id;
        installProgress = "Cloning plugin '" + id + "'...";

        let targetDir = (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/caelestia/plugins/" + id;

        let script = `set -e
TMP_DIR=$(mktemp -d)
cd "$TMP_DIR"
git init -q
git remote add origin https://github.com/caelestia-kde/plugins.git
git config core.sparseCheckout true
echo "$2/*" >> .git/info/sparse-checkout
git fetch -q --depth 1 --filter=blob:none origin "$3"
git reset --hard -q "origin/$3"
test -d "$2"
# The row the user approved named this id; a plugin whose own metadata claims another
# one would be loaded under an identity nobody was shown.
INSTALLED_ID=$(jq -r '.id // empty' "$2/metadata.json" 2>/dev/null || true)
if [ "$INSTALLED_ID" != "$1" ]; then
    echo "metadata.json names '$INSTALLED_ID', not '$1'" >&2
    rm -rf "$TMP_DIR"
    exit 1
fi
mkdir -p "$(dirname "$4")"
rm -rf "$4"
mv "$2" "$4"
rm -rf "$TMP_DIR"
echo "DONE"`;

        installProc.pendingId = id;
        installProc.pendingTargetDir = targetDir;
        installProc.pendingRestart = (restart === "true" || restart === true);
        installProc.command = ["bash", "-c", script, "--", id, actualRepoPath, installBranch, targetDir];
        installProc.running = true;
    }

    function removePlugin(id) {
        if (!isValidPluginId(id)) {
            console.warn("PluginStore: refusing to remove plugin with unsafe id:", id);
            return;
        }
        let targetDir = (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/caelestia/plugins/" + id;
        removeProc.pendingId = id;
        let requiresRestart = false;
        for (let i = 0; i < CaelestiaApi.plugins.available.count; i++) {
            let p = CaelestiaApi.plugins.available.get(i);
            if ((p.id || p.name) === id) {
                requiresRestart = (p.restart === "true" || p.restart === true);
                break;
            }
        }
        removeProc.pendingRestart = requiresRestart;
        removeProc.command = ["rm", "-rf", targetDir];
        removeProc.running = true;
    }

    Connections {
        target: PluginLoader

        function onPluginsReloaded() {
            if (!storeRoot.baselineLoaded) {
                storeRoot.baselineLoaded = true;
                let ids = [];
                let av = CaelestiaApi.plugins.available;
                for (let i = 0; i < av.count; i++)
                    ids.push(av.get(i).id);
                storeRoot.installedPluginIds = ids;
                console.log("PluginStore: baseline loaded, installed:", JSON.stringify(ids));
            }
            // The index and the installed list arrive independently, and a check that ran
            // before the plugins were known compared against nothing: whichever of the two
            // arrives second is the one that can compare them.
            if (storeRoot.indexData)
                storeRoot.checkForUpdates();
        }
    }

    // A plugin with a newer version should say so before the settings page is opened, so
    // the index is fetched once the shell is up and again every few hours. The page still
    // fetches for itself when it opens, which is what Refresh does too.
    Component.onCompleted: storeRoot.fetchIndex(storeRoot.branch, true)
    Timer {
        interval: 4 * 60 * 60 * 1000
        running: true
        repeat: true

        onTriggered: storeRoot.fetchIndex(storeRoot.branch, true)
    }

    Process {
        id: fetchProc

        // Set by fetchIndex: a check the shell makes on its own must not leave the page's
        // error banner describing a fetch the user never asked for.
        property bool quiet: false

        stdout: StdioCollector { id: fetchOut }
        stderr: StdioCollector { id: fetchErr }

        onExited: (code) => {
            storeRoot.loading = false;
            if (code !== 0) {
                if (fetchProc.quiet) {
                    console.log("PluginStore: background index check failed (curl exit " + code + "):", fetchErr.text);
                    return;
                }
                storeRoot.error = true;
                storeRoot.errorMessage = "Failed to fetch plugins index (curl exit " + code + "): " + fetchErr.text;
            } else {
                try {
                    storeRoot.indexData = JSON.parse(fetchOut.text);
                    storeRoot.storePlugins.clear();
                    let plugins = storeRoot.indexData.plugins || [];
                    for (let i = 0; i < plugins.length; i++) {
                        let p = plugins[i];
                        p.pluginId = p.id;
                        p.path = p.path || ("plugins/" + p.id);
                        p.mediaurl = p.mediaurl || "";
                        p.authorName = p.author ? (p.author.name || "") : "";
                        let aUrl = p.author ? (p.author.url || "") : "";
                        p.icon = p.icon || "extension";
                        p.restart = (p.restart === "true" || p.restart === true);
                        storeRoot.storePlugins.append(p);
                    }
                    storeRoot.indexFetched();
                    storeRoot.checkForUpdates();
                } catch (e) {
                    storeRoot.error = true;
                    storeRoot.errorMessage = "Failed to parse index JSON: " + e;
                }
            }
        }
    }


    function installFromUrl(url) {
        if (!isValidGitUrl(url)) {
            installError = qsTr("Enter a valid git URL");
            return;
        }

        installing = true;
        installError = "";
        installProgress = qsTr("Cloning plugin...");

        const targetBase = (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/caelestia/plugins";
        const script = `set -e
TMP_DIR=$(mktemp -d)
git clone -q --depth 1 "$1" "$TMP_DIR"
ID=$(jq -r .id "$TMP_DIR/metadata.json")
if ! [[ "$ID" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || [[ "$ID" == *..* ]]; then echo "invalid plugin id: $ID" >&2; rm -rf "$TMP_DIR"; exit 1; fi
mkdir -p "$2"
rm -rf "$2/$ID"
mv "$TMP_DIR" "$2/$ID"
echo "INSTALLED:$ID:$2/$ID"`;

        sourceProc.command = ["bash", "-c", script, "--", url, targetBase];
        sourceProc.running = true;
    }

    Process {
        id: sourceProc

        stdout: StdioCollector { id: sourceOut }
        stderr: StdioCollector { id: sourceErr }

        onExited: (code) => {
            storeRoot.installing = false;
            if (code !== 0) {
                const err = (sourceErr.text || sourceOut.text || "").trim().split("\n");
                storeRoot.installError = err[err.length - 1] || qsTr("Install failed");
                console.log("PluginStore: source install error:", sourceErr.text, sourceOut.text);
            } else {
                const match = /INSTALLED:([^:]+):(.+)/.exec(sourceOut.text || "");
                if (!match) {
                    storeRoot.installError = qsTr("Install failed");
                    return;
                }
                console.log("PluginStore: source install success for", match[1]);
                storeRoot.restartRequired = true;
                let ids = storeRoot.installedPluginIds.slice();
                if (ids.indexOf(match[1]) === -1)
                    ids.push(match[1]);
                storeRoot.installedPluginIds = ids;
                PluginLoader.addPluginToAvailable(match[1], match[2], "user");
            }
        }
    }

    Process {
        id: installProc

        property string pendingId: ""
        property string pendingTargetDir: ""
        property bool pendingRestart: false

        stdout: StdioCollector { id: installOut }
        stderr: StdioCollector { id: installErr }

        onExited: (code) => {
            storeRoot.installing = false;
            storeRoot.installingId = "";
            if (code !== 0) {
                console.log("PluginStore: install error for", installProc.pendingId, ":", installErr.text, installOut.text);
            } else {
                console.log("PluginStore: install success for", installProc.pendingId);
                if (installProc.pendingRestart)
                    storeRoot.restartRequired = true;
                let ids = storeRoot.installedPluginIds.slice();
                if (ids.indexOf(installProc.pendingId) === -1)
                    ids.push(installProc.pendingId);
                storeRoot.installedPluginIds = ids;
                console.log("PluginStore: installedPluginIds now:", JSON.stringify(ids));
                PluginLoader.addPluginToAvailable(installProc.pendingId, installProc.pendingTargetDir, "user");
            }
            // The install process is shared, so an update run hands it the next plugin only
            // once this one is done, whatever the outcome: one failure must not strand the
            // rest of the queue.
            if (storeRoot.updatingAll) {
                storeRoot.updateDone++;
                storeRoot.startNextUpdate();
            }
        }
    }

    Process {
        id: removeProc

        property string pendingId: ""
        property bool pendingRestart: false

        onExited: (code) => {
            if (removeProc.pendingRestart)
                storeRoot.restartRequired = true;
            let ids = storeRoot.installedPluginIds.slice();
            let idx = ids.indexOf(removeProc.pendingId);
            if (idx !== -1) ids.splice(idx, 1);
            storeRoot.installedPluginIds = ids;
            console.log("PluginStore: removed", removeProc.pendingId, "installedPluginIds now:", JSON.stringify(ids));
            PluginLoader.removePluginFromAvailable(removeProc.pendingId);
        }
    }
}
