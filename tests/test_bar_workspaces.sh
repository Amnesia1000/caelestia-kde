#!/usr/bin/env bash

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORKSPACE_QML="$REPO_ROOT/shell/modules/bar/components/workspaces/Workspace.qml"
WORKSPACES_JS="$REPO_ROOT/shell/services/Workspaces.js"

have_node() {
    command -v node >/dev/null 2>&1
}

test_the_bite_shaped_material_shapes_are_not_drawn() {
    local qml
    qml="$(cat "$WORKSPACE_QML")"

    local shape
    for shape in Cookie4Sided Cookie6Sided Cookie7Sided Cookie9Sided Cookie12Sided Clover4Leaf Clover8Leaf SoftBurst Ghostish; do
        assert_not_contains "$qml" "MaterialShape.$shape" "a $shape indicator reads as a Pac-Man rather than a workspace"
    done
}

test_the_focused_shape_comes_from_one_pool() {
    local qml
    qml="$(cat "$WORKSPACE_QML")"

    assert_eq "1" "$(printf '%s\n' "$qml" | grep -c 'readonly property list<int> focusShapes: \[')" "the pool of shapes should be defined once"
    assert_eq "2" "$(printf '%s\n' "$qml" | grep -c 'randShape = focusShapes\[Math.floor(Math.random() \* focusShapes.length)\]')" "and drawn from by both the activation and the swipe path"
    assert_contains "$qml" 'wsShape.shape = root.isOccupied ? MaterialShape.Square : MaterialShape.Circle' "while an unfocused workspace keeps the square it occupies and the circle it does not"
}

test_a_workspace_on_another_screen_is_marked_and_dimmed() {
    local qml
    qml="$(cat "$WORKSPACE_QML")"

    assert_contains "$qml" 'void DesktopPort.workspaces.activeByOutput;' \
        "the other-screen marker must track the per-screen workspace map"
    assert_contains "$qml" 'DesktopPort.workspaces.workspaceOnOtherScreen(root.ws, root.screenName)' \
        "the shared workspace strip marks a workspace whose active desktop is on another screen"
    assert_contains "$qml" 'root.onOtherMonitor ? root.offMonitorColour' \
        "and dims its indicator"
}

test_xwaylandvideobridge_is_filtered_from_kwin_and_workspaces() {
    local backend
    backend="$(cat "$REPO_ROOT/shell/plugin/src/Caelestia/Port/windowsbackend.cpp")"

    # The adapter is the only place the KWin bridge's window list is shaped; the
    # port's ignore rule for the same helper is contract-tested in caelestia-port-test.
    assert_contains "$backend" 'bool isXwaylandVideoBridge(const QVariantMap& window)' \
        "the KDE window adapter owns the xwaylandvideobridge helper"
    assert_contains "$backend" 'return isXwaylandVideoBridge(window) ? QVariantMap{} : window;' \
        "activeWindow filters out xwaylandvideobridge"
    assert_contains "$backend" 'return excludeXwaylandVideoBridge(bridge()->windowList());' \
        "windowList filters out xwaylandvideobridge"
    assert_contains "$backend" 'return excludeXwaylandVideoBridge(bridge()->windowsForWorkspace(workspace, includeAll));' \
        "windowsForWorkspace filters out xwaylandvideobridge"
}

test_the_strip_counts_windows_by_monitor_and_skips_ignored_ones() {
    have_node || { skip_test "node is not installed"; return 0; }

    check_js "occupied workspaces follow the monitor and ignored-window rules" "$WORKSPACES_JS" WorkspaceStrip '
const windows = [
    { output: "DP-1", workspace: { id: 2 } },
    { output: "HDMI-1", workspace: { id: 3 } },
    { output: "DP-1", workspace: { id: 4 }, ignored: true },
    { output: "DP-1", workspace: "named" }
];
const isIgnored = (w, tags) => tags === "skip" && w.ignored === true;
const spec = { ignoredTags: "skip", perMonitor: true, screenName: "DP-1", isIgnored };
assert.deepStrictEqual(WorkspaceStrip.occupied(5, windows, spec),
    { 1: false, 2: true, 3: false, 4: false, 5: false });
assert.strictEqual(WorkspaceStrip.occupied(5, windows, Object.assign({}, spec, { perMonitor: false }))[3], true);
assert.strictEqual(WorkspaceStrip.occupied(5, windows, Object.assign({}, spec, { ignoredTags: "other" }))[4], true);
assert.deepStrictEqual(WorkspaceStrip.occupied(2, null, spec), { 1: false, 2: false });
'
}

test_the_strip_window_keeps_the_active_desktop_in_view() {
    have_node || { skip_test "node is not installed"; return 0; }

    check_js "the visible workspace window follows the filled and empty modes" "$WORKSPACES_JS" WorkspaceStrip '
assert.deepStrictEqual(WorkspaceStrip.visible(5, 4, {}, { showUnoccupied: true, shown: 3 }), [4, 5]);
assert.deepStrictEqual(WorkspaceStrip.visible(5, 2, {}, { showUnoccupied: true, shown: 3 }), [1, 2, 3]);
const occ = { 1: false, 2: true, 3: false, 4: true, 5: false };
assert.deepStrictEqual(WorkspaceStrip.visible(5, 1, occ, { showUnoccupied: false, shown: 2 }), [1, 2]);
assert.deepStrictEqual(WorkspaceStrip.visible(5, 4, occ, { showUnoccupied: false, shown: 2 }), [2, 4]);
const full = { 1: true, 2: true, 3: true, 4: true, 5: true };
assert.deepStrictEqual(WorkspaceStrip.visible(5, 3, full, { showUnoccupied: false, shown: 2 }), [2, 3]);
assert.deepStrictEqual(WorkspaceStrip.visible(5, 9, occ, { showUnoccupied: false, shown: 2 }), []);
'
}

run_tests
