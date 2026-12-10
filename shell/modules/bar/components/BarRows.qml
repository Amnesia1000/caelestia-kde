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

    required property ListModel model

    readonly property var ids: {
        const out = [];
        for (let i = 0; i < root.model.count; i++)
            out.push(root.model.get(i).id);
        return out;
    }

    function sync(entries: var): void {
        const ops = RowSync.plan(root.ids, entries ?? []);
        for (const op of ops) {
            if (op.op === "insert")
                root.model.insert(op.index, op.entry);
            else if (op.op === "remove")
                root.model.remove(op.index);
            else if (op.op === "move")
                root.model.move(op.from, op.to, 1);
            else
                root.model.set(op.index, op.entry);
        }
    }
}