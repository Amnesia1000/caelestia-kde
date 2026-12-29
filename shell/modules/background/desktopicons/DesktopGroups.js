.pragma library

.import "LayoutEngine.js" as Engine

// Group edits over the layout's plain groups and positions: merging files into
// a group, dissolving one back into files, moving members out, renaming and
// reordering. Each returns the next groups and positions for the session to
// store, or null when the edit does not apply.

function nameOf(key) {
    return key.substring(2);
}

function fileKey(name) {
    return "f/" + name;
}

function groupKey(id) {
    return "g/" + id;
}

// ctx: { groups, positions, keys, cell, intoGroup, screenName, newId(),
//        defaultName(names) }
function merge(ctx) {
    const groups = Object.assign({}, ctx.groups);
    let id = ctx.intoGroup;
    if (id === "") {
        const existing = ctx.keys.find(key => key.startsWith("g/"));
        id = existing ? nameOf(existing) : "";
    }
    const names = [];
    for (const key of ctx.keys) {
        if (key.startsWith("g/")) {
            if (nameOf(key) === id)
                continue;
            names.push(...(groups[nameOf(key)]?.members ?? []));
            delete groups[nameOf(key)];
        } else {
            names.push(nameOf(key));
        }
    }
    for (const gid of Object.keys(groups)) {
        if (gid === id)
            continue;
        const left = groups[gid].members.filter(m => names.indexOf(m) === -1);
        if (left.length !== groups[gid].members.length)
            groups[gid] = Object.assign({}, groups[gid], { members: left });
    }
    if (id === "") {
        id = ctx.newId();
        groups[id] = { name: ctx.defaultName(names), members: names };
    } else {
        const members = groups[id].members.filter(m => names.indexOf(m) === -1).concat(names);
        groups[id] = Object.assign({}, groups[id], { members });
    }

    const positions = Object.assign({}, ctx.positions);
    for (const key of ctx.keys)
        delete positions[key];
    for (const n of names)
        delete positions[fileKey(n)];
    const key = groupKey(id);
    if (ctx.cell)
        positions[key] = { col: ctx.cell.col, row: ctx.cell.row, screen: ctx.screenName };
    return { id, key, groups, positions };
}

// The cells this screen's grid can see occupied. Positions are stored for every
// screen together, so another screen's item at the same coordinates must not
// push a dissolve or an eject on this screen.
function screenOccupancy(positions, ctx) {
    const onScreen = {};
    for (const key of Object.keys(positions)) {
        if (Engine.belongsToScreen(positions[key], ctx.screenName, ctx.isPrimaryScreen === true))
            onScreen[key] = positions[key];
    }
    return Engine.occupancy(onScreen, null, ctx.spans);
}

// ctx: { groups, positions, id, cols, rows, spans, screenName, isPrimaryScreen }
// Returns null when the group is not there; members land nearest the group's
// own cell.
function dissolve(ctx) {
    const g = ctx.groups[ctx.id];
    if (!g)
        return null;
    const groups = Object.assign({}, ctx.groups);
    delete groups[ctx.id];
    const positions = Object.assign({}, ctx.positions);
    const at = positions[groupKey(ctx.id)];
    delete positions[groupKey(ctx.id)];
    const occ = screenOccupancy(positions, ctx);
    const keys = [];
    for (const m of g.members) {
        const key = fileKey(m);
        const cell = at ? Engine.nearestFree(occ, at.col, at.row, ctx.cols, ctx.rows) : Engine.firstFree(occ, ctx.cols, ctx.rows);
        positions[key] = Object.assign({}, cell, { screen: ctx.screenName });
        Engine.markRect(occ, cell, { w: 1, h: 1 }, key);
        keys.push(key);
    }
    return { groups, positions, keys };
}

// ctx: { groups, positions, id, names, cell, cols, rows, spans, screenName, isPrimaryScreen }
// Returns null when the group is not there; `dissolved` says the group fell
// below two members, and a lone survivor inherits the group's cell and screen.
function eject(ctx) {
    const g = ctx.groups[ctx.id];
    if (!g)
        return null;
    const groups = Object.assign({}, ctx.groups);
    const left = g.members.filter(m => ctx.names.indexOf(m) === -1);
    const positions = Object.assign({}, ctx.positions);
    const key = groupKey(ctx.id);
    const groupCell = positions[key];
    let dissolved = false;
    if (left.length >= 2) {
        groups[ctx.id] = Object.assign({}, g, { members: left });
    } else {
        dissolved = true;
        delete groups[ctx.id];
        delete positions[key];
        if (left.length === 1 && groupCell)
            positions[fileKey(left[0])] = Object.assign({}, groupCell);
    }
    const occ = screenOccupancy(positions, ctx);
    const from = ctx.cell ?? groupCell ?? { col: 0, row: 0 };
    for (const n of ctx.names) {
        const k = fileKey(n);
        const c = Engine.nearestFree(occ, from.col, from.row, ctx.cols, ctx.rows);
        positions[k] = Object.assign({}, c, { screen: ctx.screenName });
        Engine.markRect(occ, c, { w: 1, h: 1 }, k);
    }
    return { groups, positions, dissolved };
}

// Returns the next groups, or null when the name is empty or unchanged.
function rename(groups, id, name) {
    const trimmed = name.trim();
    const g = groups[id];
    if (!g || trimmed.length === 0 || trimmed === g.name)
        return null;
    const next = Object.assign({}, groups);
    next[id] = Object.assign({}, g, { name: trimmed });
    return next;
}

// Returns the next groups, or null when the group is not there.
function reorder(groups, id, names, index) {
    const g = groups[id];
    if (!g)
        return null;
    const rest = g.members.filter(m => names.indexOf(m) === -1);
    const at = Math.max(0, Math.min(index, rest.length));
    rest.splice(at, 0, ...g.members.filter(m => names.indexOf(m) !== -1));
    const next = Object.assign({}, groups);
    next[id] = Object.assign({}, g, { members: rest });
    return next;
}
