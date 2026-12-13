pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

/// polkit runs whatever path it is given as root, so a helper this user could rewrite
/// would be a way to run their code as root behind a prompt for a feature they did ask
/// for. Only a copy root owns, and that nobody else can write, is ever elevated; where
/// there is none the settings row says so instead of falling back to one.
Singleton {
    id: root

    readonly property string systemDir: "/usr/lib/caelestia/scripts"

    property var paths: ({})

    readonly property var candidates: [
        {
            "name": "quickshare_setup.sh",
            "path": root.systemDir + "/quickshare_setup.sh"
        },
        {
            "name": "quickshare_setup.sh",
            "path": Quickshell.shellPath("scripts/quickshare_setup.sh")
        },
        {
            "name": "ollama_setup.sh",
            "path": root.systemDir + "/ollama_setup.sh"
        },
        {
            "name": "ollama_setup.sh",
            "path": Quickshell.shellPath("scripts/ollama_setup.sh")
        }
    ]

    // `stat` reports the link itself, so a symlink is refused rather than read through,
    // and a mode that is not a mode is not trusted. Written without a template literal:
    // The interpreter and `stat` are named by absolute path, and PATH is replaced before
    // either is reached. A source install puts this user's own bin directory first on
    // PATH, so a `stat` they could drop there would otherwise be the thing deciding
    // whether a helper is root's - which is the whole question. Nothing below needs PATH;
    // it is replaced so that anything added here later cannot quietly reach a user's copy.
    readonly property string ownershipCheck: [
        'PATH=/usr/sbin:/usr/bin:/sbin:/bin; export PATH',
        'for pair in "$@"; do',
        '    name="${pair%%|*}"',
        '    path="${pair#*|}"',
        '    [ -f "$path" ] && [ ! -L "$path" ] || continue',
        '    owner="$(/usr/bin/stat -c %u "$path" 2>/dev/null)" || continue',
        '    mode="$(/usr/bin/stat -c %a "$path" 2>/dev/null)" || continue',
        '    [[ "$owner" == 0 && "$mode" =~ ^[0-7]+$ ]] || continue',
        '    (( (8#$mode & 8#022) == 0 )) || continue',
        '    printf "%s=%s\\n" "$name" "$path"',
        'done'
    ].join("\n")

    function path(name: string): string {
        return root.paths[name] || "";
    }

    function has(name: string): bool {
        return root.path(name) !== "";
    }

    Component.onCompleted: resolveProc.running = true

    Process {
        id: resolveProc

        command: ["/bin/bash", "-c", root.ownershipCheck, "_"].concat(root.candidates.map(candidate => candidate.name + "|" + candidate.path))

        stdout: SplitParser {
            onRead: line => {
                const split = line.indexOf("=");
                if (split < 1)
                    return;

                const name = line.slice(0, split);
                if (root.paths[name])
                    return;

                const accepted = {};
                accepted[name] = line.slice(split + 1);
                root.paths = Object.assign({}, root.paths, accepted);
            }
        }
    }
}
