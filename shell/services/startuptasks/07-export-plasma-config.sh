#!/usr/bin/env bash
# Export skwd-wall and audio visualizer plasma configurations on startup.
set -euo pipefail
# 0 done, 2 failed (retry next start); anything else a plain failure maps to 2.
trap 'rc=$?; if [[ $rc -ne 0 && $rc -ne 2 ]]; then exit 2; fi' EXIT

EXPORT_SCRIPT=""
for candidate in \
    "${SCRIPTS_DIR:-}/export-plasma-config.sh" \
    "$HOME/.config/quickshell/caelestia/scripts/export-plasma-config.sh" \
    "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd)/scripts/export-plasma-config.sh"; do
    if [[ -f "$candidate" ]]; then
        EXPORT_SCRIPT="$candidate"
        break
    fi
done

if [[ -n "$EXPORT_SCRIPT" ]]; then
    bash "$EXPORT_SCRIPT" all
    echo "StartupTasks: Exported Plasma configuration"
fi

exit 0
