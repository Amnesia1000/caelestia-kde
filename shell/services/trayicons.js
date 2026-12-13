.pragma library

function pidOf(id) {
    const match = /^(\d+)-\d+$/.exec(id);
    return match ? match[1] : "";
}

function themeIconName(icon) {
    if (!icon || !icon.startsWith("image://icon/"))
        return "";
    const name = icon.slice("image://icon/".length);
    return name && !name.includes("/") ? name : "";
}

function prettify(name) {
    return String(name ?? "").replace(/[_-]+/g, " ").replace(/\s+/g, " ").trim();
}

// `comm` is the process behind the notifier, when it is known. Both forms name the
// app rather than the process hosting it, which is what changes between launches.
function keyOf(id, icon, comm) {
    if (comm)
        return `proc:${comm}`;
    const name = themeIconName(icon);
    return name ? `icon:${name}` : id;
}

function labelOf(key) {
    const value = String(key ?? "");
    return /^(proc|icon):/.test(value) ? prettify(value.replace(/^(proc|icon):/, "")) : value;
}

function iconNameOf(key) {
    return String(key ?? "").replace(/^(proc|icon):/, "");
}

function readableTitle(title) {
    const value = String(title ?? "").trim();
    if (value.length === 0)
        return "";
    if (/^\d+-\d+$/.test(value) || value.startsWith("org.kde.StatusNotifierItem") || /^chrome_status_icon_\d+$/.test(value))
        return "";
    return value;
}

function stateOf(key, hidden, visible) {
    if (hidden.includes(key))
        return "hidden";
    if (visible.includes(key))
        return "visible";
    return "collapsed";
}

function sameList(a, b) {
    const left = a ?? [];
    const right = b ?? [];
    if (left.length !== right.length)
        return false;
    for (let i = 0; i < left.length; i++) {
        if (left[i] !== right[i])
            return false;
    }
    return true;
}

function ordered(rows, order) {
    if (order.length === 0)
        return rows;
    const rank = key => {
        const index = order.indexOf(key);
        return index < 0 ? order.length : index;
    };
    return rows.map((row, index) => ({
            row,
            index
        })).sort((a, b) => rank(a.row.key) - rank(b.row.key) || a.index - b.index).map(entry => entry.row);
}
