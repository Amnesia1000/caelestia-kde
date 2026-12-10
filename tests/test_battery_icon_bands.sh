#!/usr/bin/env bash

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ICONS="$REPO_ROOT/shell/utils/Icons.qml"

test_the_bars_step_at_the_nearest_seventh() {
    check_qml_function "the empty bar covers the bottom ninth" "$ICONS" getBatteryIcon '
assert.strictEqual(getBatteryIcon(0), "battery_0_bar");
assert.strictEqual(getBatteryIcon(0.08), "battery_0_bar");
assert.strictEqual(getBatteryIcon(0.09), "battery_1_bar");'
    check_qml_function "the middle bars are centred on their own seventh" "$ICONS" getBatteryIcon '
assert.strictEqual(getBatteryIcon(0.24), "battery_1_bar");
assert.strictEqual(getBatteryIcon(0.25), "battery_2_bar");
assert.strictEqual(getBatteryIcon(0.41), "battery_2_bar");
assert.strictEqual(getBatteryIcon(0.42), "battery_3_bar");
assert.strictEqual(getBatteryIcon(0.58), "battery_3_bar");
assert.strictEqual(getBatteryIcon(0.59), "battery_4_bar");'
    check_qml_function "the top bar starts at 92 and full is kept for 100" "$ICONS" getBatteryIcon '
assert.strictEqual(getBatteryIcon(0.74), "battery_4_bar");
assert.strictEqual(getBatteryIcon(0.75), "battery_5_bar");
assert.strictEqual(getBatteryIcon(0.91), "battery_5_bar");
assert.strictEqual(getBatteryIcon(0.92), "battery_6_bar");
assert.strictEqual(getBatteryIcon(0.99), "battery_6_bar");
assert.strictEqual(getBatteryIcon(1), "battery_full");'
}

test_a_charging_battery_only_uses_the_glyphs_the_set_has() {
    check_qml_function "no charging icon is asked for that the icon set lacks" "$ICONS" getBatteryIcon '
const seen = new Set();
for (let p = 0; p <= 100; p++)
    seen.add(getBatteryIcon(p / 100, true));
assert.deepStrictEqual([...seen].sort(), [
    "battery_charging_30",
    "battery_charging_50",
    "battery_charging_60",
    "battery_charging_80",
    "battery_charging_90",
    "battery_charging_full"
]);'
    check_qml_function "and full is the only icon at 100 while charging" "$ICONS" getBatteryIcon '
assert.strictEqual(getBatteryIcon(1, true), "battery_charging_full");'
}

run_tests
