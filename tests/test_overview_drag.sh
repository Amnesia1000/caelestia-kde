#!/usr/bin/env bash
# suite: fast

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OVERVIEW_DRAG="$REPO_ROOT/shell/modules/overview/overviewDrag.js"

have_node() {
    command -v node >/dev/null 2>&1
}

test_drop_scale_fits_target_and_guards_zero_source() {
    have_node || { skip_test "node is not installed"; return 0; }

    check_js "dropScale fits source inside target with 0.85 margin" "$OVERVIEW_DRAG" OverviewDrag '
assert.strictEqual(OverviewDrag.dropScale(200, 120, 400, 240), 0.425);
assert.strictEqual(OverviewDrag.dropScale(200, 120, 1000, 200), 0.17);
assert.strictEqual(OverviewDrag.dropScale(200, 120, 0, 0), 102);
'
}

test_stream_claim_respects_owning_screen_across_monitors() {
    have_node || { skip_test "node is not installed"; return 0; }

    check_js "3-monitor B->C transfer does not clear C claim when B releases late" "$OVERVIEW_DRAG" OverviewDrag '
let state = OverviewDrag.nextStreamClaim("", "", "DP-2", "win-1", true);
assert.deepStrictEqual(state, { claim: "win-1", owner: "DP-2" });
state = OverviewDrag.nextStreamClaim(state.claim, state.owner, "DP-3", "win-1", true);
assert.deepStrictEqual(state, { claim: "win-1", owner: "DP-3" });
state = OverviewDrag.nextStreamClaim(state.claim, state.owner, "DP-2", "", false);
assert.deepStrictEqual(state, { claim: "win-1", owner: "DP-3" });
state = OverviewDrag.nextStreamClaim(state.claim, state.owner, "DP-3", "", false);
assert.deepStrictEqual(state, { claim: "", owner: "" });
'
}

test_pending_output_moves_handle_rapid_drops_expiry_and_closed_windows() {
    have_node || { skip_test "node is not installed"; return 0; }

    check_js "pending output moves queue per window and prune closed/expired entries" "$OVERVIEW_DRAG" OverviewDrag '
let moves = OverviewDrag.enqueuePendingMove([], "a", "DP-2", 3, 1000, 1500);
moves = OverviewDrag.enqueuePendingMove(moves, "b", "DP-2", 2, 1100, 1500);
assert.strictEqual(moves.length, 2);

// Re-drop replaces only that window target.
moves = OverviewDrag.enqueuePendingMove(moves, "b", "DP-3", 4, 1200, 1500);
assert.strictEqual(moves.length, 2);
assert.strictEqual(moves[1].output, "DP-3");
assert.strictEqual(moves[1].workspace, 4);

// Out-of-order completion: b arrives first, a stays pending.
let res = OverviewDrag.reconcilePendingMoves(moves, [
    null,
    { address: "a", output: "DP-1" },
    { address: "b", output: "DP-3" }
], 1300);
assert.deepStrictEqual(res.ready.map(m => [m.address, m.workspace]), [["b", 4]]);
assert.deepStrictEqual(res.remaining.map(m => m.address), ["a"]);

// Closed window pruned immediately.
res = OverviewDrag.reconcilePendingMoves(res.remaining, [], 1400);
assert.strictEqual(res.ready.length, 0);
assert.strictEqual(res.remaining.length, 0);

// Expired move dropped even if window later appears on target output.
const expired = OverviewDrag.enqueuePendingMove([], "c", "DP-2", 5, 1000, 1500);
res = OverviewDrag.reconcilePendingMoves(expired, [{ address: "c", output: "DP-2" }], 2501);
assert.strictEqual(res.ready.length, 0);
assert.strictEqual(res.remaining.length, 0);
'
}

test_reorder_moves_only_rearranges_current_screen_and_skips_sticky() {
    have_node || { skip_test "node is not installed"; return 0; }

    check_js "reorderMoves isolates screenName, ignores sticky windows, and shifts forward/back" "$OVERVIEW_DRAG" OverviewDrag '
const workspaces = [
    { id: "ws-1", index: 1 },
    { id: "ws-2", index: 2 },
    { id: "ws-3", index: 3 }
];
const windows = [
    { address: "a1", output: "DP-1", workspace: { index: 1 } },
    { address: "a2", output: "DP-1", workspace: { id: "ws-2" } },
    { address: "a3", output: "DP-1", workspace: { id: 3 } },
    { address: "sticky", output: "DP-1", workspace: { id: -1 } },
    { address: "zero", output: "DP-1", workspace: { id: 0 } },
    { address: "other1", output: "DP-2", workspace: { index: 1 } },
    { address: "other2", output: "DP-2", workspace: { index: 2 } }
];

// Forward: 1 -> 3
const fwd = OverviewDrag.reorderMoves(windows, workspaces, "DP-1", 1, 3, 1);
assert.deepStrictEqual(fwd.moves, [
    { address: "a2", workspace: 1 },
    { address: "a3", workspace: 2 },
    { address: "a1", workspace: 3 }
]);
assert.strictEqual(fwd.nextActiveWs, 3);

// Backward: 3 -> 1 while active on 2
const bwd = OverviewDrag.reorderMoves(windows, workspaces, "DP-1", 3, 1, 2);
assert.deepStrictEqual(bwd.moves, [
    { address: "a2", workspace: 3 },
    { address: "a1", workspace: 2 },
    { address: "a3", workspace: 1 }
]);
assert.strictEqual(bwd.nextActiveWs, 3);

// No-op
const noop = OverviewDrag.reorderMoves(windows, workspaces, "DP-1", 2, 2, 2);
assert.deepStrictEqual(noop, { moves: [], nextActiveWs: 2 });
'
}

test_list_like_qt_sequences_are_supported() {
    have_node || { skip_test "node is not installed"; return 0; }

    check_js "handles Qt 6 QVariantList sequence objects where Array.isArray is false" "$OVERVIEW_DRAG" OverviewDrag '
const seq = items => Object.assign({ length: items.length }, items);
const windows = seq([
    { address: "a1", output: "DP-2", workspace: { id: "ws-1" } },
    { address: "a2", output: "DP-2", workspace: { id: "ws-2" } }
]);
const workspaces = seq([
    { id: "ws-1", index: 1 },
    { id: "ws-2", index: 2 }
]);
assert.strictEqual(Array.isArray(windows), false);

const pending = OverviewDrag.enqueuePendingMove(seq([]), "a1", "DP-2", 2, 1000, 1500);
const rec = OverviewDrag.reconcilePendingMoves(seq(pending), windows, 1200);
assert.deepStrictEqual(rec.ready.map(m => [m.address, m.workspace]), [["a1", 2]]);
assert.strictEqual(rec.remaining.length, 0);

const reordered = OverviewDrag.reorderMoves(windows, workspaces, "DP-2", 1, 2, 1);
assert.deepStrictEqual(reordered.moves, [
    { address: "a2", workspace: 1 },
    { address: "a1", workspace: 2 }
]);
assert.strictEqual(reordered.nextActiveWs, 2);

// Strings have .length but must not be treated as window lists.
assert.deepStrictEqual(OverviewDrag.reconcilePendingMoves(pending, "bad", 1200), { remaining: [], ready: [] });
assert.deepStrictEqual(OverviewDrag.reorderMoves("bad", workspaces, "DP-2", 1, 2, 1), { moves: [], nextActiveWs: 1 });
'
}

test_overview_targets_respects_per_screen_only() {
    have_node || { skip_test "node is not installed"; return 0; }

    check_js "overviewTargets opens all screens by default and single target when perScreenOnly is on" "$OVERVIEW_DRAG" OverviewDrag '
const seq = items => Object.assign({ length: items.length }, items);
const screens = seq(["DP-1", "DP-2"]);
assert.deepStrictEqual(OverviewDrag.overviewTargets(screens, "DP-2", "DP-1", false), ["DP-1", "DP-2"]);
assert.deepStrictEqual(OverviewDrag.overviewTargets(screens, "DP-2", "DP-1", true), ["DP-2"]);
assert.deepStrictEqual(OverviewDrag.overviewTargets(screens, "", "DP-1", true), ["DP-1"]);
assert.deepStrictEqual(OverviewDrag.overviewTargets(screens, "MISSING", "DP-1", true), ["DP-1"]);
assert.deepStrictEqual(OverviewDrag.overviewTargets(screens, "MISSING", "GONE", true), []);
assert.deepStrictEqual(OverviewDrag.overviewTargets([], "DP-1", "DP-1", true), []);
'
}

run_tests
