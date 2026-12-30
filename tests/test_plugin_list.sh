#!/usr/bin/env bash
# suite: fast
#
# The installed plugin list is one record (PluginLoader.plugins) and one plugin-facing
# ListModel derived from it. PluginList.js is the collection's rule: the key a plugin
# answers to, the row the plugin-facing list shows, and the edits that replace or drop a
# record. What is checked here is that the projection and the record cannot disagree.

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LIST="$REPO_ROOT/shell/modules/nexus/common/PluginList.js"

run_list() {
    local script="$1" out dir
    dir="$(new_tmpdir)"
    cat > "$dir/run.cjs" <<'NODE'
const fs = require("fs");
const assert = require("assert");

const source = fs.readFileSync(process.env.LIST_FILE, "utf8")
    .replace(/^\.pragma library[^\n]*\n/, "")
    .replace(/^\.?import [^\n]*\n/gm, "");
const names = [...source.matchAll(/^(?:function|var) (\w+)/gm)].map(match => match[1]);
const List = new Function(source + "\nreturn {" + names.join(",") + "};")();

new Function("assert", "List", process.env.TEST_SCRIPT)(assert, List);
console.log("ok");
NODE
    out="$(LIST_FILE="$LIST" TEST_SCRIPT="$script" node "$dir/run.cjs" 2>&1)"
    [[ "$out" == "ok" ]] || fail_with_output "the plugin list harness failed" "$out"
}

test_a_plugin_is_known_by_its_id_or_its_name() {
    run_list '
assert.strictEqual(List.keyOf({ id: "alpha", name: "Alpha" }), "alpha", "a plugin with an id answers to it");
assert.strictEqual(List.keyOf({ name: "Beta" }), "Beta", "a plugin with only a name answers to its name");
assert.strictEqual(List.keyOf({ id: "", name: "Beta" }), "Beta", "an empty id falls back to the name");
assert.strictEqual(List.keyOf(null), "", "no plugin has no key");
'
}

test_every_installed_plugin_gets_one_derived_row() {
    run_list '
const records = [
    {
        id: "snow",
        name: "Snowfall",
        version: "1.2.0",
        enabled: true,
        capabilities: ["theme"],
        settings: [
            { id: "amount", type: "number", defaultValue: 5 },
            { id: "drift", type: "toggle" }
        ]
    },
    { name: "Plain", version: "0.1.0", enabled: false, settings: [] }
];
const rows = List.availableRows(records);

assert.strictEqual(rows.length, 2, "one row per installed plugin");
assert.deepStrictEqual(rows.map(row => row.name), ["Snowfall", "Plain"], "in the installed list\x27s order");
assert.strictEqual(rows[0].version, "1.2.0", "the row carries the record\x27s facts");
assert.strictEqual(rows[0].enabled, true, "including whether it is switched on");
assert.deepStrictEqual(rows[0].capabilities, ["theme"], "and what it can reach");
assert.strictEqual(rows[0].settings[0].id, "amount", "a setting row keeps its declaration");
assert.strictEqual(rows[0].settings[0].defaultValue, undefined, "but drops the default a ListModel cannot carry");
assert.strictEqual(records[0].settings[0].defaultValue, 5, "while the record keeps its own default");
assert.deepStrictEqual(rows[1].settings, [], "a plugin with no settings still has a settings list");
assert.deepStrictEqual(List.availableRows([]), [], "an empty list projects to nothing");

assert.notStrictEqual(rows[0], records[0], "a row is a copy of its record");
assert.notStrictEqual(rows[0].settings, records[0].settings, "and so is its settings list");
assert.notStrictEqual(rows[0].settings[0], records[0].settings[0], "and so is each setting row");
'
}

test_switching_a_plugin_replaces_only_its_record() {
    run_list '
const records = [
    { id: "alpha", name: "Alpha", enabled: true },
    { name: "Beta", enabled: true },
    { name: "Delta", enabled: true },
    { id: "gamma", name: "Gamma", enabled: false }
];

const next = List.withEnabled(records, "alpha", false);
assert.notStrictEqual(next, records, "an edit returns a new list");
assert.strictEqual(next[0].enabled, false, "the named plugin is switched off");
assert.strictEqual(next[0].id, "alpha", "and its record keeps its other facts");
assert.strictEqual(next[1], records[1], "the other records are kept as they were");
assert.strictEqual(records[0].enabled, true, "the record handed in is not mutated");

const nameOnly = List.withEnabled(records, "Beta", false);
assert.strictEqual(nameOnly[1].enabled, false, "a plugin without an id is found by its name");
assert.strictEqual(nameOnly[2].enabled, true, "and its neighbour without an id keeps its answer");
assert.strictEqual(nameOnly[0].enabled, true, "and so does a plugin that has an id");

assert.strictEqual(List.availableRows(next)[0].enabled, false, "the plugin-facing row follows the record");
assert.strictEqual(List.availableRows(nameOnly)[1].enabled, false, "for a name-only plugin too");
'
}

test_removing_a_plugin_drops_only_its_record() {
    run_list '
const records = [
    { id: "alpha", name: "Alpha" },
    { name: "Beta" },
    { name: "Delta" },
    { id: "gamma", name: "Gamma" }
];
const keys = list => list.map(plugin => List.keyOf(plugin));

const after = List.without(records, "alpha");
assert.deepStrictEqual(keys(after), ["Beta", "Delta", "gamma"], "only the named plugin leaves the list");
assert.deepStrictEqual(keys(records), ["alpha", "Beta", "Delta", "gamma"], "the list handed in is untouched");

const byName = List.without(records, "Beta");
assert.deepStrictEqual(keys(byName), ["alpha", "Delta", "gamma"], "a plugin without an id is removed by its name, and its neighbour stays");
assert.strictEqual(List.availableRows(byName).length, 3, "the plugin-facing list follows");

assert.deepStrictEqual(keys(List.without(records, "missing")), keys(records), "removing something that is not there changes nothing");
'
}

run_tests
