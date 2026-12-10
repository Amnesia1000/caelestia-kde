.pragma library

// The writes that turn the rows a zone holds into the rows it should hold, in the order a
// ListModel takes them.
//
// The rows are kept in whatever order they were added, because the bar places them itself: a
// row is drawn where the entries put it, so the model never has to be reordered. That keeps a
// row's item alive while it moves — which is what lets it be animated to its new place — and
// it keeps the view from having to follow a reordering, which it does badly enough to leave
// two copies of a row drawn on top of each other.
//
// Kept free of QML types so the ordering rules can be tested on their own; BarRows.qml
// applies them to a model.

function indexOf(ids, id) {
    for (var i = 0; i < ids.length; i++) {
        if (ids[i] === id)
            return i;
    }
    return -1;
}

// plan(current, wanted) -> [{ op: "remove" | "insert" | "set", index: int, entry: row }]
//
// `current` is the ids the model holds now, `wanted` the entries it should hold. An
// insertion carries its entry; a removal and a setting carry their index only, and the
// index they carry is the one the model has when the write is made.
function plan(current, wanted) {
    var now = (current || []).slice();
    var want = wanted || [];
    var ops = [];

    // A row that is gone goes first, and so does a second row for an id that is already
    // there: a model holding two rows for one icon draws the icon twice, and the copy that
    // was not claimed would never be looked at again. The scan runs from the end so the rows
    // before a removal keep the indexes the caller can still trust, and keeps the last row
    // for an id rather than the first.
    var kept = {};
    for (var i = now.length - 1; i >= 0; i--) {
        var id = now[i];
        var keep = false;
        for (var k = 0; k < want.length; k++) {
            if (want[k].id === id) {
                keep = true;
                break;
            }
        }
        if (keep && !kept[id]) {
            kept[id] = true;
            continue;
        }
        ops.push({ op: "remove", index: i });
        now.splice(i, 1);
    }

    // Then every row the zone wants is written where it already stands, and the ones the
    // model does not hold yet are added after the rest.
    for (var w = 0; w < want.length; w++) {
        var entry = want[w];
        var at = indexOf(now, entry.id);
        if (at < 0) {
            ops.push({ op: "insert", index: now.length, entry: entry });
            now.push(entry.id);
            continue;
        }
        ops.push({ op: "set", index: at, entry: entry });
    }

    return ops;
}