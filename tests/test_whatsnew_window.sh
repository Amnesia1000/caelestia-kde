#!/usr/bin/env bash
# suite: fast

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WINDOW="$REPO_ROOT/shell/modules/whatsnew/WhatsNewWindow.qml"

test_the_window_stays_hidden_until_the_state_file_is_read() {
    local window
    window="$(cat "$WINDOW")"

    assert_contains "$window" 'visible: root.loaded && root.shown' \
        "a window is visible unless told otherwise, so what it shows must be bound, not assigned once the file has been read"
    assert_not_contains "$window" 'root.visible =' \
        "assigning visible after the state file loads leaves the window mapped for as long as the read takes"
}

run_tests
