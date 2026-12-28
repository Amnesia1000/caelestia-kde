#!/usr/bin/env bash
# suite: fast

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONTENT_WINDOW="$REPO_ROOT/shell/modules/drawers/ContentWindow.qml"

have_node() {
    command -v node >/dev/null 2>&1
}

test_all_desktop_windows_clear_the_edge_drag_padding() {
    have_node || { skip_test "node is not installed"; return 0; }

    local out
    out="$(CONTENT_WINDOW="$CONTENT_WINDOW" node -e '
const fs = require("fs");
const assert = require("assert");
const src = fs.readFileSync(process.env.CONTENT_WINDOW, "utf8");
const match = src.match(/readonly property int dragMaskPadding: \{([\s\S]*?)\n    \}/);
if (!match) {
    console.log("dragMaskPadding not found");
    process.exit(1);
}
const body = match[1];
const paddingFor = (windows) => {
    const root = {
        focusGrabState: { active: false },
        panels: { popouts: { isDetached: false } },
        monitor: { name: "HDMI-A-2" }
    };
    const DesktopPort = {
        workspaces: {
            list: [],
            activeId: 1,
            activeByOutput: { "HDMI-A-2": 1 },
            activeWorkspaceFor: () => 1
        },
        monitors: { count: 1 },
        windows: {
            windowList: windows,
            filterWindows: (list, ws, screenName, includeAll) => list.filter(win => {
                const workspace = win.workspace || {};
                const id = workspace.id ?? -1;
                const uuid = workspace.uuid || "";
                if (id <= 0 && uuid === "")
                    return includeAll;
                if (ws > 0 && id > 0 && id !== ws)
                    return false;
                if (screenName && win.output && win.output !== screenName)
                    return false;
                return true;
            })
        }
    };
    const Config = {
        dashboard: { enabled: true, dragThreshold: 50 },
        launcher: { enabled: true, dragThreshold: 20 },
        session: { enabled: false, dragThreshold: 20 },
        sidebar: { enabled: true, dragThreshold: 30 }
    };
    return new Function("DesktopPort", "Config", "monitor", "focusGrabState", "panels", body)(
        DesktopPort, Config, root.monitor, root.focusGrabState, root.panels);
};

assert.strictEqual(paddingFor([]), 50, "an empty desktop keeps the edge drag band");
assert.strictEqual(paddingFor([{
    output: "HDMI-A-2",
    workspace: { id: -1, uuid: "" }
}]), 0, "a window on every desktop still occupies this desktop");
assert.strictEqual(paddingFor([{
    output: "HDMI-A-2",
    workspace: { id: 2, uuid: "ws-2" }
}]), 50, "a window on another desktop does not occupy this one");
console.log("ok");
' 2>&1)"
    [[ "$out" == "ok" ]] || fail_with_output "all-desktop windows should clear drawer edge padding" "$out"
}

run_tests
