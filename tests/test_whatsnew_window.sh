#!/usr/bin/env bash
# suite: fast

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_QML="$REPO_ROOT/shell/shell.qml"
GATE="$REPO_ROOT/shell/modules/whatsnew/WhatsNewGate.qml"
WINDOW="$REPO_ROOT/shell/modules/whatsnew/WhatsNewWindow.qml"

test_the_window_stays_hidden_until_the_state_file_is_read() {
    local window
    window="$(cat "$WINDOW")"

    assert_contains "$window" 'visible: root.loaded && root.shown' \
        "a window is visible unless told otherwise, so what it shows must be bound, not assigned once the file has been read"
    assert_not_contains "$window" 'root.visible =' \
        "assigning visible after the state file loads leaves the window mapped for as long as the read takes"
}

test_shell_uses_lazy_whatsnew_gate() {
    local shell_src gate_src
    shell_src="$(cat "$SHELL_QML")"
    gate_src="$(cat "$GATE")"

    assert_contains "$shell_src" 'WhatsNew.WhatsNewGate {}' \
        "shell.qml must mount WhatsNewGate instead of eager WhatsNewWindow"
    assert_not_contains "$shell_src" 'WhatsNew.WhatsNewWindow {}' \
        "WhatsNewWindow must not be instantiated eagerly at startup"
    assert_contains "$gate_src" 'Qt.resolvedUrl("WhatsNewWindow.qml")' \
        "WhatsNewGate must lazy-load WhatsNewWindow.qml via Loader.source"
    assert_contains "$gate_src" 'root.windowActive = false' \
        "WhatsNewGate must unload WhatsNewWindow when dismissed"
    assert_contains "$gate_src" 'Qt.callLater(() => CUtils.trimComponentCache())' \
        "WhatsNewGate must trim QML component cache via a JS closure after unloading"
    assert_not_contains "$gate_src" 'Qt.callLater(CUtils.trimComponentCache)' \
        "WhatsNewGate must not pass a bare C++ Q_INVOKABLE reference to Qt.callLater"
    assert_contains "$(cat "$REPO_ROOT/shell/plugin/src/Caelestia/cutils.hpp")" 'void trimComponentCache() const;' \
        "CUtils must expose trimComponentCache()"
    assert_contains "$(cat "$REPO_ROOT/shell/plugin/src/Caelestia/cutils.cpp")" 'engine->trimComponentCache();' \
        "CUtils::trimComponentCache must call QQmlEngine::trimComponentCache()"
}

run_tests
