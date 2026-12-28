#!/usr/bin/env bash
# suite: fast

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PAGE="$REPO_ROOT/shell/modules/nexus/pages/desktop/ContextMenuPage.qml"

test_custom_menu_meta_replaces_the_map() {
    check_qml_function "custom menu metadata must replace the map so its bindings re-read it" "$PAGE" rememberComponentMeta '
const before = { builtin: { icon: "i", name: "Builtin" } };
globalThis.root = { componentMeta: before };
rememberComponentMeta("custom_1", "star", "Shortcut");
assert.notStrictEqual(root.componentMeta, before, "the map must be a new object");
assert.deepStrictEqual(root.componentMeta.builtin, { icon: "i", name: "Builtin" }, "existing entries survive");
assert.deepStrictEqual(root.componentMeta.custom_1, { icon: "star", name: "Shortcut" }, "the new entry is stored");
assert.strictEqual(before.custom_1, undefined, "the old map is left untouched");
'
}

test_component_meta_is_never_mutated_in_place() {
    command -v python3 >/dev/null 2>&1 || { skip_test "python3 is not installed"; return 0; }

    python3 - "$PAGE" <<'PY' || fail "ContextMenuPage.qml mutates componentMeta in place"
import re
import sys

text = open(sys.argv[1], encoding="utf-8").read()
writes = re.findall(r"componentMeta\[[^\]]+\]\s*=(?!=)", text)
if writes:
    sys.exit("in-place writes: " + ", ".join(writes))
if "componentMeta = componentMeta" in text:
    sys.exit("the no-op self-assignment is back")
PY
}

run_tests
