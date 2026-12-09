#!/usr/bin/env bash
# suite: fast
#
# The plugin store is what tells a session that an installed plugin has a newer version,
# and what installs them. What is checked here is when it looks, what it says about what
# it found, and how a run that updates several plugins shares the one install process.

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STORE="$REPO_ROOT/shell/services/PluginStore.qml"
PAGE="$REPO_ROOT/shell/modules/nexus/pages/PluginsPage.qml"
REGISTRY="$REPO_ROOT/shell/modules/nexus/PageCompRegistry.qml"
SHELL_ROOT="$REPO_ROOT/shell/shell.qml"

test_the_index_is_checked_without_the_settings_page() {
    local store
    store="$(cat "$STORE")"

    assert_contains "$store" 'Component.onCompleted: storeRoot.fetchIndex(storeRoot.branch, true)' \
        "the store has to look once the shell is up, not when the page that shows it is opened"
    assert_contains "$store" 'onTriggered: storeRoot.fetchIndex(storeRoot.branch, true)' \
        "and again on its own timer, so a session that stays open still hears about an update"
    assert_file_contains "$SHELL_ROOT" 'root._pluginStoreInit = PluginStore;' \
        "which only happens if the shell holds the store from startup"
}

test_a_background_failure_leaves_the_page_alone() {
    local store
    store="$(cat "$STORE")"

    assert_contains "$store" 'if (fetchProc.quiet)' \
        "a check nobody asked for must not open the store tab on an error banner"
}

test_only_new_updates_are_announced() {
    local store
    store="$(cat "$STORE")"

    assert_contains "$store" 'const fresh = updates.filter(id => previous.indexOf(id) === -1);' \
        "the same updates found again on the next check are not news"
}

test_update_all_installs_one_plugin_at_a_time() {
    local store
    store="$(cat "$STORE")"

    assert_contains "$store" 'function updateAll()' \
        "updating them all belongs to the store, not to the page"
    assert_contains "$store" 'if (storeRoot.updatingAll) {' \
        "the shared install process is handed the next plugin only once the last one finished"
    assert_contains "$store" 'storeRoot.startNextUpdate();' \
        "and a failed install must not strand the rest of the queue"
}

test_the_header_carries_the_update_all_button() {
    local page
    page="$(cat "$PAGE")"

    assert_contains "$page" 'onClicked: PluginStore.updateAll()' \
        "the header is where the button that updates them all belongs"
    assert_contains "$page" 'qsTr("Update all (%1)")' \
        "and it says how many plugins it is about to update"
}

test_the_branch_is_the_store_s() {
    local store page
    store="$(cat "$STORE")"
    page="$(cat "$PAGE")"

    assert_contains "$store" 'property string branch: "main"' \
        "the branch a check runs against belongs to the store"
    assert_not_contains "$page" 'storeBranch' \
        "so the page asks the store instead of keeping a second copy of it"
}

test_plugins_are_a_root_category() {
    # A category of its own is a root entry: the root list is the category list.
    assert_eq 2 "$(grep -c 'key: "plugins"' "$REGISTRY")" \
        "the plugins page needs a category keyed plugins as well as the page itself"
}

run_tests
