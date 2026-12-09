pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config

Singleton {
    id: root

    property int refCount: 0
    property real used: 0
    property real total: 0

    readonly property real percentage: total > 0 ? used / total : 0

    FileView {
        id: meminfo

        path: "/proc/meminfo"
    }

    Timer {
        interval: GlobalConfig.dashboard.resourceUpdateInterval
        running: root.refCount > 0
        repeat: true
        triggeredOnStart: true

        onTriggered: {
            meminfo.reload();
            const text = meminfo.text();
            if (!text)
                return;

            const total = parseInt(text.match(/SwapTotal:\s*(\d+)/)?.[1] ?? "0");
            const free = parseInt(text.match(/SwapFree:\s*(\d+)/)?.[1] ?? "0");
            root.total = total;
            root.used = Math.max(0, total - free);
        }
    }
}
