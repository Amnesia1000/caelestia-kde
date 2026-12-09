pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config

Singleton {
    id: root

    property bool enabled: true
    property int refCount: 0
    property string sortBy: "cpu"
    property int count: 5
    property var all: []
    property int cores: 1

    readonly property string user: Quickshell.env("USER") ?? ""
    readonly property var processes: {
        const key = sortBy === "memory" ? "mem" : "cpu";
        return all.slice().sort((a, b) => b[key] - a[key]).slice(0, count);
    }

    function kill(pid: int): void {
        killProc.command = ["kill", String(pid)];
        killProc.running = true;
    }

    function parseKib(value: string): real {
        const n = parseFloat(value);
        const scale = {
            m: 1024,
            g: 1024 ** 2,
            t: 1024 ** 3
        }[value.slice(-1).toLowerCase()] ?? 1;
        return isNaN(n) ? 0 : n * scale;
    }

    function isOwn(name: string): bool {
        if (!user)
            return false;
        if (name === user)
            return true;
        return name.endsWith("+") && user.startsWith(name.slice(0, -1));
    }

    function parse(text: string): void {
        const blocks = text.split(/\n\s*PID\s+USER[^\n]*\n/);
        if (blocks.length < 3)
            return;

        const result = [];
        for (const line of blocks[blocks.length - 1].split("\n")) {
            const parts = line.trim().split(/\s+/);
            if (parts.length < 12)
                continue;

            const pid = parseInt(parts[0]);
            const mem = parseKib(parts[5]);
            const name = parts.slice(11).join(" ");
            if (!pid || mem <= 0 || name === "top")
                continue;

            result.push({
                pid: pid,
                name: name,
                cpu: (parseFloat(parts[8]) || 0) / 100 / cores,
                mem: mem,
                own: isOwn(parts[1])
            });
        }
        all = result;
    }

    Process {
        running: true
        command: ["nproc"]

        stdout: StdioCollector {
            onStreamFinished: root.cores = parseInt(text) || 1
        }
    }

    Process {
        id: topProc

        command: ["env", "LC_ALL=C", "top", "-b", "-n", "2", "-d", "1", "-w", "512", "-e", "k"]

        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }

    Process {
        id: killProc

        onExited: topProc.running = true
    }

    Timer {
        interval: Math.max(2000, GlobalConfig.dashboard.resourceUpdateInterval)
        running: root.enabled && root.refCount > 0
        repeat: true
        triggeredOnStart: true

        onTriggered: {
            if (!topProc.running)
                topProc.running = true;
        }
    }
}
