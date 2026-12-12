pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.modules.bar
import "rows.js" as Rows

// One zone of the bar: the rows it draws, where each of them stands, and the place a drop
// would land in. The bar holds three of these and never has to ask which is which.
//
// The bar writes its rows to their places itself rather than leaving them to a layout, so
// a row that moves keeps the item it was drawn with and slides from where it was to where
// it went. Every row the zone can see is placed — ordered by the entries, with any row
// the entries do not name after them — so a row is never left sitting where another one
// now goes.
Item {
    id: root

    required property var bar
    required property string zone

    readonly property bool isHorizontal: root.bar.isHorizontal
    readonly property var entries: BarWidgets.normalizedZoneEntries({ entries: Config.bar.entries }, root.zone)

    // Writes to the model reach the view while they are being made, and the view can ask
    // for another sync before this one has finished. Two passes over the same model would
    // each work from what they saw when they started, and the second would add a row the
    // first had already added. A pass that arrives mid-write waits and runs after.
    property bool syncing: false
    property bool waiting: false

    // One watcher per row, so a row that changes size moves the ones after it.
    property var watchers: []
    property bool placedOnce: false

    function rowIds(): var {
        const ids = [];
        for (let i = 0; i < rowModel.count; i++)
            ids.push(rowModel.get(i).id);
        return ids;
    }

    function sync(): void {
        if (root.syncing) {
            root.waiting = true;
            return;
        }
        root.syncing = true;
        try {
            for (const op of Rows.plan(root.rowIds(), root.entries ?? [])) {
                if (op.op === "insert")
                    rowModel.insert(op.index, op.entry);
                else if (op.op === "remove")
                    rowModel.remove(op.index);
                else
                    rowModel.set(op.index, op.entry);
            }
        } finally {
            root.syncing = false;
        }
        if (root.waiting) {
            root.waiting = false;
            root.sync();
        }
        root.place();
    }

    // A row is measured the way it draws: along the bar by its own length, across it by
    // the longest one. The very first placing writes no slide, so a row does not fly in
    // from the corner when the bar starts; every placing after it moves the item the row
    // was drawn with.
    function place(): void {
        const rows = [];
        for (let i = 0; i < repeater.count; i++) {
            const item = repeater.itemAt(i);
            if (!item)
                continue;
            rows.push({
                item: item,
                id: item.widgetId,
                visible: item.visible,
                length: root.isHorizontal ? item.implicitWidth : item.implicitHeight,
                breadth: root.isHorizontal ? item.implicitHeight : item.implicitWidth
            });
        }

        const placed = Rows.place(rows, (root.entries ?? []).map(entry => entry.id), root.bar.iconSpacing);
        root.implicitWidth = root.isHorizontal ? placed.length : placed.breadth;
        root.implicitHeight = root.isHorizontal ? placed.breadth : placed.length;

        for (const slot of placed.places) {
            const item = rows[slot.index].item;
            if (root.isHorizontal) {
                item.x = slot.along;
                item.y = slot.cross;
            } else {
                item.x = slot.cross;
                item.y = slot.along;
            }
            item.barZonePlaced = true;
        }
        root.placedOnce = true;
    }

    // A row changes size when the widget it draws does, and every row after it moves with
    // it: each row the zone has drawn is watched for that, so a change reaches the placing
    // without the zone having to guess at which thing changed.
    function watch(item: var): void {
        if (!item)
            return;
        const watcher = rowWatcher.createObject(root, { row: item });
        if (watcher)
            root.watchers.push(watcher);
    }

    function unwatch(item: var): void {
        for (let i = root.watchers.length - 1; i >= 0; i--) {
            if (root.watchers[i].row !== item)
                continue;
            root.watchers[i].destroy();
            root.watchers.splice(i, 1);
        }
    }

    // The row a drop goes in front of, or null for the end of the zone. The row being
    // carried is not a place of its own: it is still drawn where it was picked up from,
    // and against its own edge every small move would read as "no move".
    //
    // The rows are held in the order they were added rather than the order they are drawn,
    // so the one the drop goes in front of is the nearest of those ending past the pointer,
    // and the end of the zone when the pointer is past them all.
    function slotAt(x: real, y: real): var {
        const p = root.pointIn(x, y);
        const along = root.isHorizontal ? p.x : p.y;
        const carried = root.bar.draggedRow();
        let best = null;
        let bestStart = Infinity;
        for (let i = 0; i < repeater.count; i++) {
            const item = repeater.itemAt(i);
            if (!item || !item.visible || item.id === carried)
                continue;
            const start = root.isHorizontal ? item.x : item.y;
            const size = root.isHorizontal ? item.implicitWidth : item.implicitHeight;
            // A row with no length of its own holds no place, so a drop cannot go in front
            // of it: the line would sit in a gap that is not there.
            if (size <= 0)
                continue;
            // On an icon, or in the gap before it: either way the drop goes in front of
            // that icon.
            if (along > start + size || start >= bestStart)
                continue;
            best = item;
            bestStart = start;
        }
        return best;
    }

    // A drop arrives in the scene's coordinates, because the box it may come from is a
    // different window: the bar turns that into one of its own, and this map takes it the
    // rest of the way in.
    function pointIn(x: real, y: real): point {
        const own = root.bar.barPoint(x, y);
        return root.mapFromItem(root.bar, own.x, own.y);
    }

    onEntriesChanged: root.sync()

    Component.onCompleted: root.sync()

    // The rows, kept in a ListModel so the view can follow them row by row: a plain list
    // as a model makes the view throw away every delegate it has and build them all again
    // whenever the list changes, which read as a jitter the moment a dragged icon landed
    // and the bar wrote its rows.
    ListModel {
        id: rowModel
    }

    Component {
        id: rowWatcher

        Connections {
            required property var row

            function onImplicitWidthChanged(): void {
                root.place();
            }

            function onImplicitHeightChanged(): void {
                root.place();
            }

            function onVisibleChanged(): void {
                root.place();
            }

            target: row
        }
    }

    BarWidgetDelegate {
        id: rowDelegate

        bar: root.bar
    }

    Repeater {
        id: repeater

        model: rowModel
        delegate: rowDelegate

        onItemAdded: (index, item) => {
            root.watch(item);
            root.place();
        }
        onItemRemoved: (index, item) => {
            root.unwatch(item);
            root.place();
        }
    }

    Behavior on implicitWidth {
        enabled: root.placedOnce && root.visible

        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Behavior on implicitHeight {
        enabled: root.placedOnce && root.visible

        Anim {
            type: Anim.DefaultSpatial
        }
    }
}
