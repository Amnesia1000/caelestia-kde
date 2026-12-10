import QtQuick
import "rowsync.js" as RowSync

// The rows a zone of the bar draws, kept in a ListModel so the view can follow them row by
// row.
//
// A plain list as a model makes a view throw away every delegate it has and build them all
// again whenever the list changes, which is what read as a jitter when a dragged icon landed
// and the bar wrote its rows: every icon in the zone was rebuilt for a frame. A ListModel is
// changed row by row instead, so an icon that did not move keeps the item it was drawn with.
QtObject {
    id: root

    // Writes to the model reach the view while they are being made, and the view can ask for
    // another sync before this one has finished. Two passes over the same model would each
    // work from what they saw when they started, and the second would add a row the first had
    // already added. A pass that arrives mid-write waits and runs after.
    property bool syncing: false
    property var waiting: null

    required property ListModel model

    readonly property var ids: {
        const out = [];
        for (let i = 0; i < root.model.count; i++)
            out.push(root.model.get(i).id);
        return out;
    }

    function sync(entries: var): void {
        if (root.syncing) {
            root.waiting = entries ?? [];
            return;
        }
        root.syncing = true;
        try {
            root.apply(entries ?? []);
        } finally {
            root.syncing = false;
        }
        if (root.waiting !== null) {
            const next = root.waiting;
            root.waiting = null;
            root.sync(next);
        }
    }

    function apply(entries: var): void {
        const ops = RowSync.plan(root.ids, entries);
        for (const op of ops) {
            if (op.op === "insert")
                root.model.insert(op.index, op.entry);
            else if (op.op === "remove")
                root.model.remove(op.index);
            else
                root.model.set(op.index, op.entry);
        }
    }
}