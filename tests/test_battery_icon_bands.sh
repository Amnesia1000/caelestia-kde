#!/usr/bin/env bash

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ICONS="$REPO_ROOT/shell/utils/Icons.qml"

# The band boundaries are the behaviour, so they are checked by running the function
# rather than by reading the source. Node pulls the function out and drops the QML type
# annotations, which are not JavaScript.
check_battery_icon() {
    local message="$1" script="$2" out
    out="$(ICONS="$ICONS" node -e '
const fs = require("fs");
const assert = require("assert");
const src = fs.readFileSync(process.env.ICONS, "utf8");
const m = src.match(/function getBatteryIcon\([\s\S]*?\n    \}/);
if (!m) {
    console.log("getBatteryIcon not found in Icons.qml");
    process.exit(1);
}
const fn = m[0].replace(/: real/g, "").replace(/\): string \{/, ") {");
const getBatteryIcon = new Function(fn + "\nreturn getBatteryIcon;")();
'"$script"'
console.log("ok");' 2>&1)"
    [[ "$out" == "ok" ]] || fail_with_output "$message" "$out"
}

test_the_bars_step_at_the_nearest_seventh() {
    check_battery_icon "the empty bar covers the bottom ninth" '
assert.strictEqual(getBatteryIcon(0), "battery_0_bar");
assert.strictEqual(getBatteryIcon(0.08), "battery_0_bar");
assert.strictEqual(getBatteryIcon(0.09), "battery_1_bar");'
    check_battery_icon "the middle bars are centred on their own seventh" '
assert.strictEqual(getBatteryIcon(0.24), "battery_1_bar");
assert.strictEqual(getBatteryIcon(0.25), "battery_2_bar");
assert.strictEqual(getBatteryIcon(0.41), "battery_2_bar");
assert.strictEqual(getBatteryIcon(0.42), "battery_3_bar");
assert.strictEqual(getBatteryIcon(0.58), "battery_3_bar");
assert.strictEqual(getBatteryIcon(0.59), "battery_4_bar");'
    check_battery_icon "the top bar starts at 92 and full is kept for 100" '
assert.strictEqual(getBatteryIcon(0.74), "battery_4_bar");
assert.strictEqual(getBatteryIcon(0.75), "battery_5_bar");
assert.strictEqual(getBatteryIcon(0.91), "battery_5_bar");
assert.strictEqual(getBatteryIcon(0.92), "battery_6_bar");
assert.strictEqual(getBatteryIcon(0.99), "battery_6_bar");
assert.strictEqual(getBatteryIcon(1), "battery_full");'
}

test_a_charging_battery_only_uses_the_glyphs_the_set_has() {
    check_battery_icon "no charging icon is asked for that the icon set lacks" '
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
    check_battery_icon "and full is the only icon at 100 while charging" '
assert.strictEqual(getBatteryIcon(1, true), "battery_charging_full");'
}

run_tests
