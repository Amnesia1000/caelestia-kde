.pragma library

function occupied(desktopCount, windows, spec) {
    const occ = {};
    for (let i = 1; i <= desktopCount; ++i)
        occ[i] = false;

    const list = windows || [];
    for (let i = 0; i < list.length; ++i) {
        const w = list[i];
        if (!w)
            continue;
        if (spec.isIgnored(w, spec.ignoredTags))
            continue;
        if (spec.perMonitor && w.output !== spec.screenName)
            continue;
        if (w.workspace && typeof w.workspace.id === "number")
            occ[w.workspace.id] = true;
    }
    return occ;
}

function visible(desktopCount, activeWsId, occ, spec) {
    if (spec.showUnoccupied) {
        const ids = [];
        const start = Math.floor((activeWsId - 1) / spec.shown) * spec.shown;
        for (let i = 0; i < spec.shown; ++i) {
            const id = start + i + 1;
            if (id <= desktopCount)
                ids.push(id);
        }
        return ids;
    }

    const ids = [];
    for (let id = 1; id <= desktopCount; ++id) {
        if (occ[id] || id === activeWsId)
            ids.push(id);
    }
    const currentIdx = ids.indexOf(activeWsId);
    if (currentIdx < 0)
        return [];
    const end = Math.max(currentIdx + 1, Math.min(spec.shown, ids.length));
    return ids.slice(Math.max(0, end - spec.shown), end);
}
