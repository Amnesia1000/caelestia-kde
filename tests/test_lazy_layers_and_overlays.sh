#!/usr/bin/env bash
# suite: fast
# Verify fullscreen/background offscreen layers and startup overlays remain lazy-loaded.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_DIR="$REPO_ROOT/shell"

test_edit_mode_overlay_is_lazy_loaded_and_lockfrost_removed() {
    local shell_src
    shell_src="$(cat "$SHELL_DIR/shell.qml")"

    assert_not_contains "$shell_src" 'EditModeOverlay {}' \
        "EditModeOverlay must not be instantiated eagerly at startup"
    assert_contains "$shell_src" 'modules/background/EditModeOverlay.qml' \
        "EditModeOverlay must be loaded via Loader.source when edit mode is active"
    assert_file_missing "$SHELL_DIR/modules/LockFrost.qml"
    assert_not_contains "$shell_src" 'LockFrost' \
        "shell.qml must not reference removed LockFrost"
}

test_content_window_gates_overview_blur_and_shadow_layers() {
    local cw_src
    cw_src="$(cat "$SHELL_DIR/modules/drawers/ContentWindow.qml")"

    assert_contains "$cw_src" 'active: overviewWallpaperLayer.visible' \
        "ContentWindow overview ShaderEffectSource/MultiEffect must be gated on overviewWallpaperLayer.visible"
    assert_contains "$cw_src" 'layer.enabled: root.shadowOpacity > 0.01' \
        "ContentWindow layoutContainer layer must disable when shadowOpacity is zero"
}

test_background_effects_gate_layer_enabled() {
    local vis_src lyrics_src
    vis_src="$(cat "$SHELL_DIR/modules/background/Visualiser.qml")"
    lyrics_src="$(cat "$SHELL_DIR/modules/background/DesktopLyrics.qml")"

    assert_contains "$vis_src" 'layer.enabled: root.opacity > 0 && root.opacity < 1' \
        "Visualiser wrapper layer must only be enabled during fade transitions"
    assert_contains "$lyrics_src" 'layer.enabled: fadeContainer.opacity > 0' \
        "DesktopLyrics fade layers must only be enabled when visible"
}

run_tests
