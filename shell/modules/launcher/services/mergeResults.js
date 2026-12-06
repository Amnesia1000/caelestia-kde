.pragma library

/// KRunner and the launcher's own app search overlap: the same application can
/// arrive from both, and some KRunner runners repeat a shell source. Keep the
/// launcher's rows first and append only the results whose label is not there
/// yet, so the merged list never shows the same name twice.
function mergeResults(apps, krunner) {
    const rows = Array.from(apps ?? []);
    const seen = new Set();

    for (const row of rows) {
        const label = String(row?.name ?? "").trim().toLowerCase();
        if (label)
            seen.add(label);
    }

    for (const match of krunner ?? []) {
        const label = String(match?.text ?? "").trim().toLowerCase();
        if (!label || seen.has(label))
            continue;
        seen.add(label);
        rows.push(match);
    }

    return rows;
}
