.pragma library

// The writes that turn the rows a zone holds into the rows it should hold, in the order a
// ListModel takes them.
//
// A row that only moved is written as its two halves, a removal and an insertion at the
// target: a model cannot be told to move a row in a way every view follows. A row that is
// still where it was keeps its item and is only rewritten, so a view following the model
// row by row leaves everything else alone. That is what keeps a drag landing on the bar
// from rebuilding the zone.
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

    // The rows that are gone go first, from the end, so the rows before them keep the
    // indexes the caller can still trust.
    for (var i = now.length - 1; i >= 0; i--) {
        var id = now[i];
        var keep = false;
        for (var k = 0; k < want.length; k++) {
            if (want[k].id === id) {
                keep = true;
                break;
            }
        }
        if (keep)
            continue;
        ops.push({ op: "remove", index: i });
        now.splice(i, 1);
    }

    // Then the wanted order is walked from the front, so every target index is final by
    // the time it is written.
    for (var target = 0; target < want.length; target++) {
        var entry = want[target];
        var at = indexOf(now, entry.id);
        if (at < 0) {
            ops.push({ op: "insert", index: target, entry: entry });
            now.splice(target, 0, entry.id);
            continue;
        }
        if (at !== target) {
            ops.push({ op: "remove", index: at });
            now.splice(at, 1);
            ops.push({ op: "insert", index: target, entry: entry });
            now.splice(target, 0, entry.id);
            continue;
        }
        // In place, but its fields may have changed: which zone it belongs to, whether it
        // says anything, what it is called.
        ops.push({ op: "set", index: target, entry: entry });
    }

    return ops;
}
