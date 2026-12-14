#!/usr/bin/env bash

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOADER="$REPO_ROOT/shell/services/PluginLoader.qml"
MANIFEST="$REPO_ROOT/shell/modules/nexus/common/PluginManifest.js"
PAGE="$REPO_ROOT/shell/modules/nexus/pages/PluginsPage.qml"
FORM="$REPO_ROOT/shell/modules/nexus/common/PluginSettingsForm.qml"
NEXUS_STATE="$REPO_ROOT/shell/modules/nexus/NexusState.qml"
DETAIL="$REPO_ROOT/shell/modules/nexus/pages/plugins/PluginDetailPage.qml"
README="$REPO_ROOT/shell/modules/plugins/README.md"

# Prints the lookup out of the loader so the test drives the real implementation
# rather than a copy of it. QML closes its functions with an indented brace, so
# the helper for shell functions does not apply here.
# Prints the lookup out of the loader so the test drives the real implementation
# rather than a copy of it. QML closes its functions with an indented brace, so
# the helper for shell functions does not apply here.
extract_lookup() {
    python3 - "$LOADER" "$@" <<'PYEOF'
import re
import sys

text = open(sys.argv[1]).read()
out = []
for name in sys.argv[2:]:
    match = re.search(r"\n    function %s\((\w+)\)(?:: \w+)? \{\n(.*?)\n    \}\n" % name, text, re.S)
    if not match:
        sys.exit(1)
    out.append("function %s(%s) {\n%s\n}\n" % (name, match.group(1), match.group(2)))
sys.stdout.write("\n".join(out))
PYEOF
}

test_the_loader_keeps_a_count_the_plugin_list_can_carry() {
    local loader
    loader="$(cat "$LOADER")"

    assert_eq "$(grep -cF 'settingsCount: settings.length,' "$MANIFEST")" "1" \
        "one function reads every manifest, so the count is recorded once"
    assert_contains "$loader" 'function settingsSchemaFor(idOrName)' \
        "and the schema, which the model drops, should stay reachable through a lookup"
    assert_file_contains "$LOADER" 'plugin.id === idOrName || plugin.name === idOrName' \
        "the lookup should match the same id the settings form is opened with"
}

test_a_plugin_opens_its_own_settings_page() {
    assert_file_contains "$PAGE" 'onActivated: root.nState.openPluginDetail(modelData.id)' \
        "a row opens the page for the plugin it names"
    assert_file_contains "$NEXUS_STATE" 'function openPluginDetail(pluginId: string): void' \
        "which is a sub-page, so the back button comes back to the list"
    assert_file_contains "$DETAIL" 'PluginSettingsForm {' "the settings live on that page"
    assert_file_contains "$DETAIL" 'visible: root.installed && root.plugin.settingsCount > 0' \
        "and only when the manifest declares any"
    assert_file_not_contains "$PAGE" 'settingsPopup' \
        "the list keeps no second way of opening them"
}
test_the_schema_lookup_finds_a_plugin_by_id_or_name() {
    if ! command -v node >/dev/null 2>&1; then
        skip_test "node is not available"
        return 0
    fi

    local body result
    body="$(extract_lookup pluginById settingsSchemaFor)" || {
        fail "the schema lookup could not be read out of the loader"
        return 0
    }

    result="$({
        printf 'const root = { plugins: [\n'
        printf '    { id: "alpha", name: "Alpha", settings: [{ id: "a" }, { id: "b" }] },\n'
        printf '    { name: "Beta", settings: [{ id: "c" }] },\n'
        printf '    { id: "gamma", name: "Gamma", settings: [] },\n'
        printf '] };\n'
        printf '%s\n' "$body"
        printf 'root.pluginById = pluginById;\n'
        cat <<'JSEOF'
console.log([
    settingsSchemaFor("alpha").length,
    settingsSchemaFor("Beta").length,
    settingsSchemaFor("Gamma").length,
    settingsSchemaFor("missing").length,
].join(" "));
JSEOF
    } | node -)"

    assert_eq "$result" "2 1 0 0" \
        "a plugin should be found by id or by name, and a manifest without settings should come back empty"
}
test_the_form_renders_every_type_a_manifest_can_declare() {
    local form
    form="$(cat "$FORM")"

    assert_contains "$form" 'visible: delegateRow.modelData.type === "enum"' \
        "the choices should still be offered"
    assert_contains "$form" 'visible: delegateRow.modelData.type === "toggle"' \
        "a switch should be drawn for a toggle"
    assert_contains "$form" 'visible: delegateRow.modelData.type === "text"' \
        "a field for a text setting"
    assert_contains "$form" 'visible: delegateRow.modelData.type === "number"' \
        "and a spinner for a number"
    assert_contains "$form" 'root.setValue(delegateRow.modelData.id' \
        "every row should store its value under the setting's own id"
    assert_contains "$form" 'root.valueOf(delegateRow.modelData.id' \
        "and read it back from the values the form keeps, so the row follows the change"
}

test_the_settings_schema_is_documented() {
    assert_file_contains "$README" '`toggle`, `text`, `number` or `enum`' \
        "the types a row can be should be documented"
    assert_file_contains "$README" '`Plugin_<plugin id>`' \
        "along with the category a plugin reads its values back from"
}

run_tests
