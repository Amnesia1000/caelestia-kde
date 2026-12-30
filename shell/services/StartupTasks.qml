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

        command: ["bash", Quickshell.shellPath("scripts/run-startup-tasks.sh"), root.tasksDir, root.scriptsDir]

        onExited: code => {
            if (code === 1)
                DesktopPort.compositor.reconfigure();
        }
    }
}
