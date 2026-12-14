pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import qs.components.misc
import qs.utils

Scope {
    id: root

    property bool windowActive: false
    property bool pendingOpen: false
    property var parsedState: null

    function open(): void {
        if (windowLoader.item) {
            windowLoader.item.reveal(false);
        } else {
            root.pendingOpen = true;
            root.windowActive = true;
        }
    }

    function toggle(): void {
        if (windowLoader.item)
            windowLoader.item.toggle();
        else
            root.open();
    }

    function checkUnread(textContent: string): void {
        let acknowledged = [];
        let showAfterUpdate = true;
        try {
            const data = JSON.parse(textContent);
            acknowledged = Array.isArray(data.acknowledged) ? data.acknowledged : [];
            showAfterUpdate = data.showAfterUpdate !== false;
        } catch (e) {
        }
        root.parsedState = { acknowledged: acknowledged, showAfterUpdate: showAfterUpdate };
        if (showAfterUpdate && entriesModel.list.some(entry => !acknowledged.includes(entry.revision)))
            root.windowActive = true;
    }

    Entries {
        id: entriesModel
    }

    FileView {
        id: stateFile

        printErrors: false
        path: `${Paths.state}/whatsnew.json`

        onLoaded: root.checkUnread(text())
        onLoadFailed: root.checkUnread("{}")
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "whatsnew"
        description: qsTr("What's New")
        onPressed: root.toggle()
    }

    IpcHandler {
        function open(): void {
            root.open();
        }

        function toggle(): void {
            root.toggle();
        }

        target: "whatsnew"
    }

    Loader {
        id: windowLoader

        active: root.windowActive
        source: active ? Qt.resolvedUrl("WhatsNewWindow.qml") : ""

        onLoaded: {
            if (root.parsedState)
                item.initialState = root.parsedState;
            if (root.pendingOpen) {
                root.pendingOpen = false;
                item.reveal(false);
            }
        }

        Connections {
            function onDismissed(): void {
                root.windowActive = false;
                Qt.callLater(() => CUtils.trimComponentCache());
            }

            target: windowLoader.item
        }
    }
}
