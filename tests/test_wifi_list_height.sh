#!/usr/bin/env bash
# suite: fast
#
# The Wi-Fi list shows five rows of a longer list and scrolls for the rest. Its height is
# the one thing it cannot read from itself: a ListView builds contentHeight out of the rows
# it has made, so a height derived from that moves as the rows come and go, and the list
# ends up clipped down to whatever the estimate last said.

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NETWORK="$REPO_ROOT/shell/modules/bar/popouts/Network.qml"

test_the_height_is_counted_in_rows_not_in_the_list_s_own_estimate() {
    local network
    network="$(cat "$NETWORK")"

    assert_contains "$network" 'return rows * list.rowHeight + (rows - 1) * list.spacing;' \
        "the cap is five row heights, taken from a row"
    assert_not_contains "$network" 'const rowHeight = (list.contentHeight' \
        "not from contentHeight, which is an estimate the visible height feeds back into"
}

test_a_row_reports_its_height_to_its_list() {
    local network
    network="$(cat "$NETWORK")"

    assert_contains "$network" 'onImplicitHeightChanged: if (!networkItem.disclosed && networkItem.implicitHeight > networkList.rowHeight) networkList.rowHeight = networkItem.implicitHeight' \
        "a closed Wi-Fi row is what the cap counts in, so it is the one that measures"
    assert_contains "$network" 'onImplicitHeightChanged: if (ethernetItem.implicitHeight > ethernetList.rowHeight) ethernetList.rowHeight = ethernetItem.implicitHeight' \
        "the device list is capped the same way, so it measures the same way"
}

test_the_measurement_only_ever_grows() {
    local network
    network="$(cat "$NETWORK")"

    assert_contains "$network" 'networkItem.implicitHeight > networkList.rowHeight' \
        "a row reports the height it has before its content settles, so only a taller reading may move the cap"
}

run_tests
