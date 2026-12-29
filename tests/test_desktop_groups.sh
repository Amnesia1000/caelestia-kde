#!/usr/bin/env bash
# suite: fast

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DESKTOP="$REPO_ROOT/shell/modules/background/desktopicons"
ENGINE="$DESKTOP/LayoutEngine.js"
GROUPS_JS="$DESKTOP/DesktopGroups.js"

have_node() {
    command -v node >/dev/null 2>&1
}

# Runs DesktopGroups.js against the real LayoutEngine.js: both are .pragma
# libraries without Qt, so their functions load into one script with the
# engine's namespace wired up.
check_groups_js() {
    local message="$1" script="$2" out
    out="$({
        sed -e '/^\.pragma library$/d' -e '/^\.import /d' "$ENGINE"
        sed -e '/^\.pragma library$/d' -e '/^\.import /d' "$GROUPS_JS"
        printf '%s\n' 'const assert = require("assert");' \
            'const Engine = { belongsToScreen, positionsOn, occupancy, markRect, nearestFree, firstFree };'
        printf '%s\n' "$script"
    } | node - 2>&1)" || fail_with_output "$message" "$out"
}

test_merging_two_files_into_a_new_group() {
    have_node || { skip_test "node is not installed"; return 0; }
    check_groups_js "two files merge into a new group at the requested cell" '
const out = merge({
    groups: { g1: { name: "Other", members: ["c.txt", "d.txt"] } },
    positions: {
        "f/a.txt": { col: 0, row: 0, screen: "DP-1" },
        "f/b.txt": { col: 1, row: 0, screen: "DP-1" }
    },
    keys: ["f/a.txt", "f/b.txt"],
    cell: { col: 2, row: 1 },
    intoGroup: "",
    screenName: "DP-1",
    newId: () => "new1",
    defaultName: names => "Group " + names.length
});
assert.strictEqual(out.key, "g/new1");
assert.deepStrictEqual(out.groups.new1, { name: "Group 2", members: ["a.txt", "b.txt"] });
assert.deepStrictEqual(out.positions, { "g/new1": { col: 2, row: 1, screen: "DP-1" } },
    "the files leave the layout and the group takes the cell");
assert.deepStrictEqual(out.groups.g1, { name: "Other", members: ["c.txt", "d.txt"] }, "other groups are untouched");
'
}

test_merging_takes_the_members_of_other_groups() {
    have_node || { skip_test "node is not installed"; return 0; }
    check_groups_js "merging two groups folds the other one into the survivor" '
const out = merge({
    groups: {
        g1: { name: "One", members: ["a.txt", "b.txt"] },
        g2: { name: "Two", members: ["b.txt", "c.txt"] }
    },
    positions: {
        "g/g1": { col: 0, row: 0, screen: "DP-1" },
        "g/g2": { col: 3, row: 0, screen: "DP-1" },
        "f/b.txt": { col: 1, row: 2, screen: "DP-1" }
    },
    keys: ["g/g1", "g/g2"],
    cell: { col: 2, row: 1 },
    intoGroup: "",
    screenName: "DP-1",
    newId: () => "unused",
    defaultName: () => "unused"
});
assert.strictEqual(out.key, "g/g1", "an existing group in the selection keeps its id");
assert.deepStrictEqual(out.groups, { g1: { name: "One", members: ["a.txt", "b.txt", "c.txt"] } },
    "the second group is folded away and its members join the first");
assert.deepStrictEqual(out.positions, { "g/g1": { col: 2, row: 1, screen: "DP-1" } },
    "both group cells and the loose member cell are released");
'
}

test_dissolving_a_group_puts_its_members_back_on_the_grid() {
    have_node || { skip_test "node is not installed"; return 0; }
    check_groups_js "dissolving a group lands each member nearest the group cell" '
const out = dissolve({
    groups: { g1: { name: "One", members: ["a.txt", "b.txt"] } },
    positions: { "g/g1": { col: 1, row: 1, screen: "DP-1" } },
    id: "g1",
    cols: 4,
    rows: 3,
    spans: { "g/g1": { w: 2, h: 1 } },
    screenName: "DP-1"
});
assert.deepStrictEqual(out.groups, {});
assert.deepStrictEqual(out.keys, ["f/a.txt", "f/b.txt"]);
assert.deepStrictEqual(out.positions, {
    "f/a.txt": { col: 1, row: 1, screen: "DP-1" },
    "f/b.txt": { col: 0, row: 1, screen: "DP-1" }
});
assert.strictEqual(dissolve({ groups: {}, positions: {}, id: "gone", cols: 4, rows: 3, spans: {}, screenName: "DP-1" }), null,
    "a group that is not there is left alone");
'
}

test_removing_a_member_keeps_or_dissolves_the_group() {
    have_node || { skip_test "node is not installed"; return 0; }
    check_groups_js "a group below two members dissolves and a lone survivor inherits its cell" '
const kept = eject({
    groups: { g1: { name: "One", members: ["a.txt", "b.txt", "c.txt"] } },
    positions: { "g/g1": { col: 1, row: 1, screen: "DP-1" } },
    id: "g1",
    names: ["c.txt"],
    cell: null,
    cols: 4,
    rows: 3,
    spans: {},
    screenName: "DP-1"
});
assert.strictEqual(kept.dissolved, false);
assert.deepStrictEqual(kept.groups.g1.members, ["a.txt", "b.txt"]);
assert.deepStrictEqual(kept.positions["f/c.txt"], { col: 0, row: 1, screen: "DP-1" },
    "the removed file lands next to the group");

const split = eject({
    groups: { g1: { name: "One", members: ["a.txt", "b.txt"] } },
    positions: { "g/g1": { col: 1, row: 1, screen: "DP-1" } },
    id: "g1",
    names: ["b.txt"],
    cell: { col: 3, row: 2 },
    cols: 4,
    rows: 3,
    spans: {},
    screenName: "DP-1"
});
assert.strictEqual(split.dissolved, true);
assert.deepStrictEqual(split.groups, {});
assert.deepStrictEqual(split.positions, {
    "f/a.txt": { col: 1, row: 1, screen: "DP-1" },
    "f/b.txt": { col: 3, row: 2, screen: "DP-1" }
}, "the survivor inherits the group cell and the removed member follows the drop cell");
'
}

test_another_screen_does_not_crowd_dissolve_or_eject() {
    have_node || { skip_test "node is not installed"; return 0; }
    check_groups_js "a foreign screen at the same cell must not push a dissolve or re-home a survivor" '
const out = dissolve({
    groups: { g1: { name: "One", members: ["a.txt", "b.txt"] } },
    positions: {
        "g/g1": { col: 1, row: 1, screen: "DP-1" },
        "f/other": { col: 1, row: 1, screen: "DP-2" }
    },
    id: "g1",
    cols: 4,
    rows: 3,
    spans: {},
    screenName: "DP-1",
    isPrimaryScreen: false
});
assert.deepStrictEqual(out.positions["f/a.txt"], { col: 1, row: 1, screen: "DP-1" },
    "the first member takes the group cell even though DP-2 has an item on those coordinates");
assert.deepStrictEqual(out.positions["f/other"], { col: 1, row: 1, screen: "DP-2" },
    "the other screen item is left alone");

const split = eject({
    groups: { g1: { name: "One", members: ["a.txt", "b.txt"] } },
    positions: { "g/g1": { col: 2, row: 1, screen: "DP-1" } },
    id: "g1",
    names: ["b.txt"],
    cell: { col: 0, row: 0 },
    cols: 4,
    rows: 3,
    spans: {},
    screenName: "DP-2",
    isPrimaryScreen: false
});
assert.deepStrictEqual(split.positions["f/a.txt"], { col: 2, row: 1, screen: "DP-1" },
    "a lone survivor keeps the screen its group was on");
assert.deepStrictEqual(split.positions["f/b.txt"], { col: 0, row: 0, screen: "DP-2" },
    "the dismissed member lands on the screen it was dropped on");
'
}

test_merge_ignores_inherited_group_keys() {
    have_node || { skip_test "node is not installed"; return 0; }
    check_groups_js "inherited groups must not be edited by a merge" '
Object.defineProperty(Object.prototype, "ghost", {
    value: { name: "Ghost", members: ["a.txt", "b.txt"] },
    enumerable: true,
    configurable: true
});
let out;
try {
    out = merge({
        groups: { g1: { name: "One", members: ["a.txt", "b.txt", "c.txt"] } },
        positions: { "g/g1": { col: 0, row: 0, screen: "DP-1" } },
        keys: ["f/a.txt"],
        cell: null,
        intoGroup: "",
        screenName: "DP-1",
        newId: () => "new1",
        defaultName: () => "Group"
    });
} finally {
    delete Object.prototype.ghost;
}
assert.ok(!Object.prototype.hasOwnProperty.call(out.groups, "ghost"),
    "the inherited group must not be captured into the result");
assert.deepStrictEqual(out.groups.g1.members, ["b.txt", "c.txt"], "the own group still loses the merged member");
'
}

test_group_names_and_order() {
    have_node || { skip_test "node is not installed"; return 0; }
    check_groups_js "renaming trims, ignores no-ops and reordering moves the named members" '
const groups = { g1: { name: "One", members: ["a", "b", "c"] } };
assert.deepStrictEqual(rename(groups, "g1", "  Two  ").g1, { name: "Two", members: ["a", "b", "c"] });
assert.strictEqual(rename(groups, "g1", "One"), null, "an unchanged name is no edit");
assert.strictEqual(rename(groups, "g1", "   "), null, "an empty name is no edit");
assert.strictEqual(rename(groups, "g9", "Two"), null, "a missing group is no edit");
assert.deepStrictEqual(reorder(groups, "g1", ["c"], 0).g1.members, ["c", "a", "b"]);
assert.deepStrictEqual(reorder(groups, "g1", ["a"], 9).g1.members, ["b", "c", "a"], "an index past the end goes last");
assert.strictEqual(reorder(groups, "g9", ["a"], 0), null, "a missing group is no edit");
'
}

run_tests
