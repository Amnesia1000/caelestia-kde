import QtQuick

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

    function indexOf(id: string): int {
        for (let i = 0; i < root.model.count; i++) {
            if (root.model.get(i).id === id)
                return i;
        }
        return -1;
    }

    function sync(entries: var): void {
        const want = entries ?? [];

        // What is no longer there goes first, so the rows after it line up with the wanted
        // order before anything is moved into place.
        for (let i = root.model.count - 1; i >= 0; i--) {
            const id = root.model.get(i).id;
            if (want.some(entry => entry.id === id))
                continue;
            root.model.remove(i);
        }

        for (let target = 0; target < want.length; target++) {
            const entry = want[target];
            const at = root.indexOf(entry.id);
            if (at < 0) {
                root.model.insert(target, entry);
                continue;
            }
            if (at !== target) {
                // A move is written as its two halves: a view that only follows rows being
                // added and removed would otherwise leave the row where it was.
                root.model.remove(at);
                root.model.insert(target, entry);
                continue;
            }
            // In place, but its fields may have changed: which zone it belongs to, whether
            // it says anything, what it is called.
            root.model.set(target, entry);
        }
    }
}
