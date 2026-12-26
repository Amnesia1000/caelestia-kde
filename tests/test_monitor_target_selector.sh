#!/usr/bin/env bash
# suite: fast

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NODE_HPP="$REPO_ROOT/shell/plugin/src/Caelestia/Settings/node.hpp"
SELECTOR="$REPO_ROOT/shell/modules/nexus/common/MonitorTargetSelector.qml"

test_node_path_is_qml_invokable() {
    assert_file_contains "$NODE_HPP" 'Q_INVOKABLE QString path() const;' \
        "MonitorTargetSelector needs Node::path() to resolve single-screen overrides"
}

test_every_selector_passes_a_config_node() {
    if ! command -v python3 >/dev/null 2>&1; then
        skip_test "python3 is not installed"
        return 0
    fi

    local missing
    missing="$(python3 - "$REPO_ROOT/shell/modules/nexus" <<'PY'
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
missing = []
for path in sorted(root.rglob("*.qml")):
    text = path.read_text(encoding="utf-8")
    for match in re.finditer(r"MonitorTargetSelector\s*\{[^}]*\}", text, re.S):
        if "configNode:" not in match.group(0):
            missing.append(str(path.relative_to(root)))
print("\n".join(missing))
PY
    )"
    assert_eq "" "$missing" "every MonitorTargetSelector must pass configNode so override detection and reset work"
}

test_every_selector_tracks_all_perscreen_reset_nodes() {
    if ! command -v python3 >/dev/null 2>&1; then
        skip_test "python3 is not installed"
        return 0
    fi

    local gaps
    gaps="$(python3 - "$REPO_ROOT/shell/modules/nexus" <<'PY'
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
gaps = []
for path in sorted(root.rglob("*.qml")):
    text = path.read_text(encoding="utf-8")
    match = re.search(r"MonitorTargetSelector\s*\{([^}]*)\}", text, re.S)
    if not match:
        continue
    sel = match.group(1)
    nodes = set()
    cfg = re.search(r"configNode:\s*([A-Za-z0-9_.]+)", sel)
    if cfg:
        nodes.add(cfg.group(1))
    extra = re.search(r"extraNodes:\s*\[([^\]]*)\]", sel, re.S)
    if extra:
        nodes.update(re.findall(r"[A-Za-z0-9_.]+", extra.group(1)))
    for reset in re.finditer(r"reset:\s*\(\{[^}]*perScreen:[^}]*node:\s*([A-Za-z0-9_.]+)", text, re.S):
        node = reset.group(1)
        if node not in nodes:
            gaps.append(f"{path.relative_to(root)}: {node}")
print("\n".join(gaps))
PY
    )"
    assert_eq "" "$gaps" "every perScreen reset node must be listed in MonitorTargetSelector configNode or extraNodes"
}

test_selector_handles_single_screen_overrides() {
    assert_file_contains "$SELECTOR" \
        'visible: Screens.screens.length > 1 || root.targetScreen.length > 0 || root.anyScreenHasOverrides' \
        "selector stays visible when the single remaining screen has overrides"
    assert_file_contains "$SELECTOR" \
        'if (Screens.screens.length !== 1 || root.targetScreen.length > 0)' \
        "anyScreenHasOverrides only evaluates in single-screen global mode"
    assert_file_contains "$SELECTOR" \
        'GlobalConfig.forScreen(screenName)' \
        "override detection queries the screen layer rather than the global node"
    assert_file_contains "$SELECTOR" \
        'root.targetScreen = Screens.screens[0].name;' \
        "opening a single-screen page with overrides auto-selects that screen"
    assert_file_not_contains "$SELECTOR" \
        'onAnyScreenHasOverridesChanged' \
        "must not fight the user when clicking back to Global on a single screen"
}

test_single_screen_override_runtime() {
    local build_dir="$REPO_ROOT/shell/build"
    if ! command -v qml6 >/dev/null 2>&1; then
        skip_test "qml6 is not installed"
        return 0
    fi
    if ! command -v python3 >/dev/null 2>&1; then
        skip_test "python3 is not installed"
        return 0
    fi
    if [[ ! -d "$build_dir/qml/Caelestia/Config" ]]; then
        skip_test "shell/build C++ plugins are not built"
        return 0
    fi

    local output status=0
    output="$(python3 - "$build_dir" <<'PY' 2>&1
import json
import os
import pathlib
import subprocess
import sys
import tempfile

build_dir = pathlib.Path(sys.argv[1])
with tempfile.TemporaryDirectory() as td:
    cfg = pathlib.Path(td) / "caelestia"
    mon = cfg / "monitors" / "eDP-1"
    mon.mkdir(parents=True)
    (cfg / "shell.json").write_text(json.dumps({"bar": {"persistent": True}}))
    (mon / "shell.json").write_text(json.dumps({"background": {"visualiser": {"enabled": False}}}))

    qml = pathlib.Path(td) / "test.qml"
    qml.write_text("""
import QtQuick
import Caelestia.Config

Item {
    function assertEq(actual, expected, msg) {
        if (JSON.stringify(actual) !== JSON.stringify(expected)) {
            console.error("FAIL:", msg, "expected=", JSON.stringify(expected), "got=", JSON.stringify(actual));
            Qt.exit(1);
        }
    }

    function nodeAtPath(screenRoot, nodePath) {
        if (!screenRoot || !nodePath)
            return screenRoot;
        const parts = nodePath.split(".");
        let cur = screenRoot;
        for (let i = 0; i < parts.length; i++) {
            cur = cur?.[parts[i]];
            if (!cur)
                return null;
        }
        return cur;
    }

    function screenHasOverrides(screenName, allNodes) {
        if (!screenName || allNodes.length === 0)
            return false;
        const screenRoot = GlobalConfig.forScreen(screenName);
        for (let i = 0; i < allNodes.length; i++) {
            const p = allNodes[i]?.path?.();
            if (!p)
                continue;
            const n = nodeAtPath(screenRoot, p);
            if (n?.overrides && n.overrides.length > 0)
                return true;
        }
        return false;
    }

    Component.onCompleted: {
        assertEq(GlobalConfig.bar.path(), "bar", "bar.path()");
        assertEq(GlobalConfig.bar.scrollActions.path(), "bar.scrollActions", "bar.scrollActions.path()");
        assertEq(GlobalConfig.background.visualiser.path(), "background.visualiser", "background.visualiser.path()");

        const edp = GlobalConfig.forScreen("eDP-1");
        assertEq(screenHasOverrides("eDP-1", [GlobalConfig.bar]), false, "no bar override");
        assertEq(screenHasOverrides("eDP-1", [GlobalConfig.background, GlobalConfig.background.visualiser]), true, "visualiser override detected");

        assertEq(edp.bar.persistent, true, "un-overridden setting inherits global");
        GlobalConfig.bar.persistent = false;
        assertEq(edp.bar.persistent, false, "un-overridden setting follows global change");

        edp.bar.persistent = true;
        assertEq(edp.bar.overrides.includes("persistent"), true, "screen edit pins override");
        GlobalConfig.bar.persistent = false;
        assertEq(edp.bar.persistent, true, "override ignores global change");

        edp.bar.resetOption("persistent");
        assertEq(edp.bar.overrides.includes("persistent"), false, "reset clears override");
        assertEq(edp.bar.persistent, false, "reset restores global value");

        edp.background.visualiser.resetOption("enabled");
        assertEq(screenHasOverrides("eDP-1", [GlobalConfig.background, GlobalConfig.background.visualiser]), false, "reset clears single-screen detection");

        Qt.exit(0);
    }
}
""")

    env = os.environ.copy()
    env["XDG_CONFIG_HOME"] = td
    env["QML2_IMPORT_PATH"] = str(build_dir / "qml")
    env["LD_LIBRARY_PATH"] = ":".join([
        str(build_dir / "plugin/src/Caelestia/Settings"),
        str(build_dir / "plugin/src/Caelestia/Config"),
    ])
    res = subprocess.run(
        ["qml6", "-platform", "offscreen", str(qml)],
        env=env,
        capture_output=True,
        text=True,
        timeout=15,
    )
    if res.returncode != 0:
        sys.stdout.write(res.stdout)
        sys.stderr.write(res.stderr)
        sys.exit(res.returncode)
PY
    )" || status=$?
    if [[ "$status" -ne 0 ]]; then
        fail_with_output "runtime single-screen override check failed" "$output"
    fi
}

run_tests
