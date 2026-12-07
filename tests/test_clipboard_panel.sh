#!/usr/bin/env bash
# suite: fast

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HARNESS="$REPO_ROOT/tests/qml/clipboard_filter/run.qml"
VISIBILITIES="$REPO_ROOT/shell/services/Visibilities.qml"
SHORTCUTS="$REPO_ROOT/shell/modules/Shortcuts.qml"
WRAPPER="$REPO_ROOT/shell/modules/launcher/Wrapper.qml"
CONTENT="$REPO_ROOT/shell/modules/clipboard/Content.qml"

test_the_filter_matches_previews_case_insensitively() {
    if ! command -v qml6 >/dev/null 2>&1; then
        skip_test "qml6 is not installed"
        return 0
    fi

    local output status
    output="$(QT_QPA_PLATFORM=offscreen qml6 "$HARNESS" 2>&1)"
    status="$?"
    assert_status 0 "$status" "the clipboard filter must match previews case-insensitively"
    [[ $status -eq 0 ]] || fail_with_output "clipboard filter checks failed" "$output"
}

test_meta_v_opens_the_clipboard_panel_without_the_launcher_search() {
    assert_file_contains "$SHORTCUTS" 'onPressed: Visibilities.toggleClipboard()' \
        "the clipboard shortcut must open the history panel itself"
    assert_file_contains "$VISIBILITIES" 'property bool clipboardPanel: false' \
        "the launcher surface needs to know it is showing the clipboard"
    assert_file_contains "$VISIBILITIES" 'clipboardPanel = true;' \
        "opening the clipboard panel must switch the launcher surface"
    assert_file_contains "$VISIBILITIES" 'function toggleClipboard(): void {' \
        "the shortcut needs a toggle that closes the panel when it is already open"
    assert_file_contains "$CONTENT" 'Clipboard.getSortedItems()' \
        "the panel must show the same entries as the launcher's clipboard mode"
    assert_file_contains "$CONTENT" 'Keys.onEscapePressed: root.close()' \
        "Escape must close the panel"
    assert_file_contains "$CONTENT" 'target: Visibilities' \
        "the clipboard panel must listen to Visibilities.clipboardPanelChanged on the singleton"
}

test_opening_the_launcher_again_returns_to_the_app_grid() {
    assert_file_contains "$VISIBILITIES" 'clipboardPanel = false;
        launcherMode = mode;' \
        "opening the launcher normally must leave clipboard mode"
    assert_file_contains "$VISIBILITIES" 'clipboardPanel = false;
        launcherScreen = null;' \
        "closing the surface by any route must clear clipboard mode"
    assert_file_contains "$WRAPPER" 'sourceComponent: root.showingClipboard ? clipboardContent : launcherContent' \
        "the launcher surface must pick the latched clipboard card when the flag is set"
}

test_clearing_the_history_respects_the_confirmation_setting() {
    assert_file_contains "$CONTENT" 'GlobalConfig.launcher.confirmClearClipboard' \
        "clearing from the panel must honour the existing confirmation setting"
    assert_file_contains "$CONTENT" 'Clipboard.clearHistory()' \
        "the panel must clear through the clipboard service"
}

run_tests
