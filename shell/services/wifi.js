.pragma library

/// The signal in dBm from `iw dev <interface> link`, or null when there is no link. A
/// multi-link (MLO) connection prints one `signal:` line for the aggregate.
function signalOf(iwLinkOutput) {
    var match = /^[\t ]*signal:[\t ]*(-?\d+(?:\.\d+)?)[\t ]*dBm/m.exec(String(iwLinkOutput ?? ""));
    return match ? Number(match[1]) : null;
}

function qualityOf(dbm) {
    var value = Number(dbm);
    if (dbm === null || dbm === undefined || !isFinite(value))
        return null;

    return Math.max(0, Math.min(100, Math.round(2 * (value + 100))));
}

/// The whole reading in one step: the link's quality, or -1 when there was nothing to
/// read. One number and one "unknown", rather than a null a caller has to remember to
/// handle before it becomes a zero that looks like a dead link.
function qualityFromLink(iwLinkOutput) {
    var quality = qualityOf(signalOf(iwLinkOutput));
    return quality === null ? -1 : quality;
}
