pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Port
import qs.utils

Item {
    id: root

    readonly property string tasksDir: Quickshell.shellPath("services/startuptasks")
    readonly property string scriptsDir: Quickshell.shellPath("scripts")

    Component.onCompleted: runProc.running = true

    Process {
        id: runProc

        command: ["bash", "-c", `
            STATE_FILE="$HOME/.local/share/caelestia/state/startup_tasks.txt"
            mkdir -p "$(dirname "$STATE_FILE")"
            touch "$STATE_FILE"

            TASKS_DIR="$1"
            SCRIPTS_DIR="$2"
            export SCRIPTS_DIR
            MODIFIED=false

            TASKS=(
                "01-magic-lamp"
                "02-krohnkite-setup"
                "03-wallpaper-fill"
                "04-stale-font-families"
                "05-matugen"
                "06-kde-desktop-mode"
                "07-export-plasma-config"
                "08-skwd-wall-hook"
                "09-skwd-drawing-pack"
            )

            for script_name in "\${TASKS[@]}"; do
                script="$TASKS_DIR/$script_name.sh"
                if [[ -f "$script" ]]; then
                    if ! grep -q "^\${script_name}$" "$STATE_FILE"; then
                        rc=0
                        bash "$script" || rc=$?
                        if [[ "$rc" -eq 1 ]]; then
                            MODIFIED=true
                        fi
                        if [[ "$rc" -ne 2 ]]; then
                            echo "$script_name" >> "$STATE_FILE"
                        fi
                    fi
                fi
            done

            if [[ "$MODIFIED" == "true" ]]; then
                exit 1
            fi
            exit 0
        `, "caelestia-startuptasks", root.tasksDir, root.scriptsDir]

        onExited: code => {
            if (code === 1)
                DesktopPort.compositor.reconfigure();
        }
    }
}
