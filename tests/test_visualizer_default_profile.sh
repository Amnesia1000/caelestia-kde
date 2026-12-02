#!/usr/bin/env bash
# suite: fast

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKGROUND_CONFIG="$REPO_ROOT/shell/plugin/src/Caelestia/Config/backgroundconfig.hpp"
ADDONS_PAGE="$REPO_ROOT/shell/modules/nexus/pages/desktop/DesktopAddonsPage.qml"
VISUALIZER_SCRIPT="$REPO_ROOT/shell/scripts/plasma-config/scripts/visualizer.sh"

test_the_visualizer_profile_defaults_to_the_double_reversed_preset() {
    local default
    default="$(grep -oP 'CONFIG_PROPERTY\(QString, profile, QStringLiteral\("\K[^"]+' "$BACKGROUND_CONFIG" || true)"

    assert_eq "double_reversed" "$default" \
        "a fresh install has to start on the default preset, not on \"user\""
}

test_the_nexus_row_and_the_config_agree_on_the_default() {
    local ui_default
    ui_default="$(awk '/readonly property list<MenuItem> visualizerProfiles/ { found = 1 }
        found && /property string value:/ { sub(/.*value: "/, ""); sub(/".*/, ""); print; exit }' "$ADDONS_PAGE")"

    local config_default
    config_default="$(grep -oP 'CONFIG_PROPERTY\(QString, profile, QStringLiteral\("\K[^"]+' "$BACKGROUND_CONFIG" || true)"

    assert_eq "$ui_default" "$config_default" \
        "the first profile in Nexus must be the one the config calls the default"
}

test_the_visualizer_script_keeps_the_same_default() {
    assert_contains "$(cat "$VISUALIZER_SCRIPT")" 'local default_profile="double_reversed"' \
        "the script has to fall back to the same preset the config does"
}

run_tests
