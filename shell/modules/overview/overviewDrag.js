.pragma library

function dropScale(targetWidth, targetHeight, sourceWidth, sourceHeight) {
    return Math.min(targetWidth / Math.max(1, sourceWidth), targetHeight / Math.max(1, sourceHeight)) * 0.85;
}

function nextStreamClaim(currentClaim, currentOwner, ownerScreen, address, arriving) {
    if (arriving)
        return { claim: address, owner: ownerScreen };
    if (currentOwner === ownerScreen)
        return { claim: "", owner: "" };
    return { claim: currentClaim, owner: currentOwner };
}

// Qt 6 exposes C++ QVariantList properties to QML as sequence objects, not JS Arrays.
function isListLike(value) {
    return value !== null && value !== undefined && typeof value !== "string" && typeof value.length === "number";
}

function enqueuePendingMove(moves, address, outputName, workspace, now, ttlMs) {
    const ttl = ttlMs > 0 ? ttlMs : 1500;
    const next = [];
    if (isListLike(moves)) {
        for (let i = 0; i < moves.length; ++i) {
            const m = moves[i];
            if (m && m.address !== address && m.expiresAt > now)
                next.push(m);
        }
    }
    next.push({ address, output: outputName, workspace, expiresAt: now + ttl });
    return next;
}

function reconcilePendingMoves(moves, windowList, now) {
    if (!isListLike(moves) || moves.length === 0)
        return { remaining: [], ready: [] };
    const byAddress = new Map();
    if (isListLike(windowList)) {
        for (let i = 0; i < windowList.length; ++i) {
            const w = windowList[i];
            if (w && w.address)
                byAddress.set(w.address, w);
        }
    }
    const remaining = [];
    const ready = [];
    for (let i = 0; i < moves.length; ++i) {
        const move = moves[i];
        if (!move || move.expiresAt <= now)
            continue;
        const w = byAddress.get(move.address);
        if (!w)
            continue;
        if (w.output === move.output)
            ready.push(move);
        else
            remaining.push(move);
    }
    return { remaining, ready };
}

function workspaceIndexOf(window, workspaces) {
    if (!window || !window.workspace)
        return null;
    const ws = window.workspace;
    if (typeof ws.index === "number")
        return ws.index;
    if (typeof ws.id === "number")
        return ws.id;
    if (typeof ws.id === "string" && isListLike(workspaces)) {
        for (let k = 0; k < workspaces.length; ++k) {
            if (workspaces[k] && workspaces[k].id === ws.id)
                return workspaces[k].index;
        }
    }
    return null;
}

function overviewTargets(screenNames, requestedScreen, activeScreen, perScreenOnly) {
    const names = [];
    if (isListLike(screenNames)) {
        for (let i = 0; i < screenNames.length; ++i) {
            if (typeof screenNames[i] === "string" && screenNames[i] !== "")
                names.push(screenNames[i]);
        }
    }
    if (!perScreenOnly)
        return names;
    if (requestedScreen && names.indexOf(requestedScreen) >= 0)
        return [requestedScreen];
    if (activeScreen && names.indexOf(activeScreen) >= 0)
        return [activeScreen];
    return [];
}

function reorderMoves(windowList, workspaces, screenName, fromWs, toWs, activeWsId) {
    if (!isListLike(windowList) || windowList.length === 0 || fromWs === toWs)
        return { moves: [], nextActiveWs: activeWsId };

    const windowsByWs = {};
    for (let i = 0; i < windowList.length; ++i) {
        const w = windowList[i];
        if (!w || w.output !== screenName)
            continue;
        const wid = workspaceIndexOf(w, workspaces);
        if (wid !== null && wid > 0) {
            if (!windowsByWs[wid])
                windowsByWs[wid] = [];
            windowsByWs[wid].push(w.address);
        }
    }

    const moves = [];
    const temp = windowsByWs[fromWs] || [];
    if (fromWs < toWs) {
        for (let i = fromWs; i < toWs; ++i) {
            const wins = windowsByWs[i + 1] || [];
            for (let j = 0; j < wins.length; ++j)
                moves.push({ address: wins[j], workspace: i });
        }
    } else {
        for (let i = fromWs; i > toWs; --i) {
            const wins = windowsByWs[i - 1] || [];
            for (let j = 0; j < wins.length; ++j)
                moves.push({ address: wins[j], workspace: i });
        }
    }
    for (let j = 0; j < temp.length; ++j)
        moves.push({ address: temp[j], workspace: toWs });

    let nextActiveWs = activeWsId;
    if (activeWsId === fromWs)
        nextActiveWs = toWs;
    else if (fromWs < toWs && activeWsId > fromWs && activeWsId <= toWs)
        nextActiveWs = activeWsId - 1;
    else if (fromWs > toWs && activeWsId >= toWs && activeWsId < fromWs)
        nextActiveWs = activeWsId + 1;

    return { moves, nextActiveWs };
}
