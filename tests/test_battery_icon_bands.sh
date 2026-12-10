#!/usr/bin/env bash

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ICONS="$REPO_ROOT/shell/utils/Icons.qml"

test_a_battery_at_ninety_or_more_reads_as_full() {
    check_qml_function "nothing above ninety reduces the icon" "$ICONS" getBatteryIcon '
assert.strictEqual(getBatteryIcon(0.9), "battery_full");
assert.strictEqual(getBatteryIcon(0.95), "battery_full");
assert.strictEqual(getBatteryIcon(1), "battery_full");'
    check_qml_function "and the step below it is one bar off full" "$ICONS" getBatteryIcon '
assert.strictEqual(getBatteryIcon(0.89), "battery_6_bar");'
}

test_the_bars_step_through_what_is_left_below_ninety() {
    check_qml_function "each bar owns its own share of the range under ninety" "$ICONS" getBatteryIcon '
assert.strictEqual(getBatteryIcon(0.83), "battery_6_bar");
assert.strictEqual(getBatteryIcon(0.82), "battery_5_bar");
assert.strictEqual(getBatteryIcon(0.68), "battery_5_bar");
assert.strictEqual(getBatteryIcon(0.67), "battery_4_bar");
assert.strictEqual(getBatteryIcon(0.53), "battery_4_bar");
assert.strictEqual(getBatteryIcon(0.52), "battery_3_bar");
assert.strictEqual(getBatteryIcon(0.37), "battery_2_bar");
assert.strictEqual(getBatteryIcon(0.22), "battery_1_bar");
assert.strictEqual(getBatteryIcon(0.07), "battery_0_bar");'
}

test_a_charging_battery_uses_only_the_glyphs_the_set_has() {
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
    check_qml_function "and a charging battery is full from ninety too" "$ICONS" getBatteryIcon '
assert.strictEqual(getBatteryIcon(0.89, true), "battery_charging_90");
assert.strictEqual(getBatteryIcon(0.9, true), "battery_charging_full");'
}

run_tests
