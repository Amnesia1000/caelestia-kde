.pragma library

.import "LayoutEngine.js" as Engine

// Reconciliation for one screen's desktop: what the two models list, where an
// item without a position lands, and how auto-arranged icons pack around the
// widgets that stay put. Pure functions over plain data; the session applies
// their results to DesktopLayout and its models.

function nameOf(key) {
    return key.substring(2);
}

function fileKey(name) {
    return "f/" + name;
}

function groupKey(id) {
    return "g/" + id;
}

function widgetKey(id) {
    return "w/" + id;
}

function describe(key, spec) {
    if (spec.isWidgetKey(key))
        return { key, name: spec.labelOf(key), kind: "widget", type: spec.widgetOf(key)?.type ?? "", modified: 0, size: 0 };
    if (spec.isGroupKey(key))
        return { key, name: spec.labelOf(key), kind: "group", type: "", modified: 0, size: 0 };
    const e = spec.entryOf(key);
    return {
        key,
        name: spec.labelOf(key),
        kind: e?.kind ?? "file",
        type: e?.typeName ?? "",
        modified: e?.fileModified ? new Date(e.fileModified).getTime() : 0,
        size: e?.fileSize ?? 0
    };
}

function samePositions(a, b) {
    const ka = Object.keys(a);
    if (ka.length !== Object.keys(b).length)
        return false;
    for (const k of ka)
        if (!b[k] || b[k].col !== a[k].col || b[k].row !== a[k].row)
            return false;
    return true;
}

// The cells the widgets hold, which the icons pack around.
function widgetObstacles(positions, isWidgetKey) {
    const out = {};
    for (const key of Object.keys(positions)) {
        if (isWidgetKey(key))
            out[key] = positions[key];
    }
    return out;
}

// spec: { isWidgetKey, isGroupKey, labelOf, widgetOf, entryOf, rows, spans, sortKey }
function arranged(positions, newKeys, spec) {
    const movable = key => !spec.isWidgetKey(key);
    const obstacles = widgetObstacles(positions, spec.isWidgetKey);
    // compact() writes only the keys it was given — obstacles are excluded from
    // its output but must be present in the return value so that samePositions()
    // gets the full key set and avoids spurious setPositions() / disk-save calls.
    const packed = spec.sortKey !== ""
        ? Engine.compact(Engine.sortItems(Object.keys(positions).concat(newKeys).filter(movable).map(key => describe(key, spec)), spec.sortKey).map(i => i.key), spec.rows, spec.spans, obstacles)
        : Engine.compact(Engine.orderedKeys(positions, spec.rows).filter(movable).concat(newKeys), spec.rows, spec.spans, obstacles);
    return Object.assign({}, obstacles, packed);
}

// input: {
//   files, folderReady, iconsEnabled, isPrimaryScreen, screenName,
//   groups, widgets, positions, renames, placements, autoArrange,
//   cols, rows, spans, spec, isBigKey
// }
// Returns the cleaned groups, the positions that remain or are placed for the
// first time, the keys each model lists, and the bookkeeping to apply.
function reconcile(input) {
    const files = input.files;
    const folderReady = input.folderReady;
    const renames = Object.assign({}, input.renames);
    let renamesChanged = false;

    const groups = {};
    let groupsChanged = false;
    const inherited = {};
    for (const id of Object.keys(input.groups)) {
        const g = input.groups[id];
        const members = [];
        for (const m of g.members) {
            if (renames[m] && files[renames[m]] && !files[m]) {
                members.push(renames[m]);
                groupsChanged = true;
            } else if (files[m] || !folderReady || renames[m]) {
                members.push(m);
            } else {
                groupsChanged = true;
            }
        }
        if (members.length >= 2 || !folderReady) {
            groups[id] = Object.assign({}, g, { members });
        } else {
            groupsChanged = true;
            if (members.length === 1)
                inherited[fileKey(members[0])] = groupKey(id);
        }
    }

    const grouped = {};
    for (const id of Object.keys(groups))
        for (const m of groups[id].members)
            grouped[m] = true;

    const belongs = pos => Engine.belongsToScreen(pos, input.screenName, input.isPrimaryScreen);
    const lists = key => {
        const pos = input.positions[key];
        if (pos)
            return belongs(pos);
        return input.isPrimaryScreen;
    };
    const desired = [];
    if (input.iconsEnabled) {
        for (const name of Object.keys(files)) {
            if (!grouped[name] && lists(fileKey(name)))
                desired.push(fileKey(name));
        }
        for (const id of Object.keys(groups)) {
            if (lists(groupKey(id)))
                desired.push(groupKey(id));
        }
    }
    for (const id of Object.keys(input.widgets)) {
        if (lists(widgetKey(id)))
            desired.push(widgetKey(id));
    }

    const old = input.positions;
    const positions = {};
    for (const key of desired) {
        if (old[key]) {
            positions[key] = old[key];
        } else if (inherited[key] && old[inherited[key]]) {
            positions[key] = old[inherited[key]];
        } else if (key.startsWith("f/")) {
            for (const from of Object.keys(renames)) {
                if (renames[from] === nameOf(key) && old[fileKey(from)]) {
                    positions[key] = old[fileKey(from)];
                    break;
                }
            }
        }
    }
    if (!folderReady)
        for (const key of Object.keys(old))
            if (!(key in positions) && belongs(old[key]))
                positions[key] = old[key];

    for (const from of Object.keys(renames)) {
        if (files[renames[from]] || (folderReady && !files[from])) {
            delete renames[from];
            renamesChanged = true;
        }
    }

    const onScreen = Engine.positionsOn(positions, input.screenName, input.isPrimaryScreen);
    const occ = Engine.occupancy(onScreen, null, input.spans);
    const newKeys = [];
    const consumed = [];
    for (const key of desired) {
        if (key in positions)
            continue;
        const name = nameOf(key);
        const wanted = input.placements[name];
        const span = input.spans[key] ?? { w: 1, h: 1 };
        let cell;
        if (wanted) {
            cell = Engine.nearestFree(occ, wanted.col, wanted.row, input.cols, input.rows, span);
            consumed.push(name);
        } else {
            cell = Engine.firstFree(occ, input.cols, input.rows, span);
        }
        if (input.autoArrange && !wanted) {
            newKeys.push(key);
            continue;
        }
        positions[key] = Object.assign({}, cell, { screen: input.screenName });
        Engine.markRect(occ, cell, span, key);
    }

    const next = input.autoArrange ? arranged(positions, newKeys, input.spec) : positions;
    for (const k of Object.keys(next)) {
        if (next[k] && !next[k].screen)
            next[k] = Object.assign({}, next[k], { screen: input.screenName });
    }

    return {
        groups,
        groupsChanged,
        renames,
        renamesChanged,
        positions: next,
        consumed,
        entriesKeys: desired.filter(k => !input.isBigKey(k)),
        bigKeys: desired.filter(k => input.isBigKey(k))
    };
}

// Applies one screen's reconciled positions back to the shared map: the keys this
// screen no longer owns are dropped, and every other screen's keys stay as they were.
function applyScreen(positions, screenName, isPrimary, next) {
    const out = {};
    for (const key of Object.keys(positions)) {
        if (!Engine.belongsToScreen(positions[key], screenName, isPrimary))
            out[key] = positions[key];
    }
    return Object.assign(out, next);
}

// Where a drop lands. Icons keep their packed order under auto arrange, while
// widgets are placed by hand, so a widget move never re-packs icons and an
// icon move never displaces a locked widget.
// input: {
//   base, keys, anchor, spanKey, place, autoArrange, cols, rows, spans,
//   locked, lockedPositions, isWidgetKey
// }
function land(input) {
    const spans = input.spans;
    const spanOf = key => spans[key] ?? { w: 1, h: 1 };
    const isWidget = input.isWidgetKey;
    const widgetMove = input.keys.some(key => isWidget(key));
    let safePlace;
    let immovable;
    if (widgetMove && input.autoArrange) {
        const iconKeys = Object.keys(input.base).filter(key => !isWidget(key));
        const avoidKeys = input.locked.filter(key => input.keys.indexOf(key) === -1).concat(iconKeys);
        safePlace = Engine.snapOutOf(input.place, spanOf(input.spanKey), avoidKeys, input.base, spans, input.cols, input.rows);
        immovable = input.locked.concat(iconKeys);
    } else {
        safePlace = Engine.snapOutOf(input.place, spanOf(input.spanKey), input.locked, input.lockedPositions, spans, input.cols, input.rows);
        immovable = input.locked;
    }
    if (input.autoArrange && !widgetMove)
        return Engine.planInsert(input.base, input.keys, safePlace, input.rows, spans, widgetObstacles(input.base, isWidget));
    return Engine.planMove(input.base, input.keys, input.anchor, safePlace, input.cols, input.rows, spans, immovable);
}

// How a resize lands: under auto arrange a widget is placed by hand and the icons
// re-pack around the widgets, or an icon re-packs around the widgets; otherwise the
// card moves to the new cell with the locked widgets held still.
// spec: { autoArrange, isWidgetKey, lockedKeys, rows }
function resizePlan(current, key, spanMap, origin, cols, spec) {
    const target = origin ?? current[key];
    if (!spec.autoArrange)
        return Engine.planMove(current, [key], key, target, cols, spec.rows, spanMap, spec.lockedKeys);
    if (spec.isWidgetKey(key)) {
        const immovable = spec.lockedKeys.concat(Object.keys(current).filter(k => !spec.isWidgetKey(k)));
        const safe = Engine.snapOutOf(target, Engine.spanOf(spanMap, key), immovable, current, spanMap, cols, spec.rows);
        return Engine.planMove(current, [key], key, safe, cols, spec.rows, spanMap, immovable);
    }
    const icons = Engine.orderedKeys(current, spec.rows).filter(k => !spec.isWidgetKey(k));
    return Engine.compact(icons, spec.rows, spanMap, widgetObstacles(current, spec.isWidgetKey));
}
