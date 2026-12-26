pragma Singleton

import QtQuick
import Caelestia.Config
import qs.services
import qs.modules.bar
import "../../services/trayplacement.js" as Placement

QtObject {
    id: root

    readonly property string trayZone: Placement.TRAY_ZONE
    readonly property bool trayIconsDirty: root.trayIconsDirtyFor("")

    // Every icon the bar can show, with the place it is in and whether it has anything to
    // say right now: the bar's status icons, the icons beside them and the tray's own apps
    // are one list here, because choosing where an icon goes is one decision whatever kind
    // of icon it is. The tray's apps come first: they are the ones that come and go.
    readonly property var rows: root.rowsFor("")

    readonly property var zones: {
        const zones = {};
        for (const widget of BarWidgets.allWidgets)
            zones[widget.id] = widget.zone;
        return zones;
    }

    readonly property var iconRows: root.iconRowsFor("")

    function _barConfig(screenName = ""): var {
        return screenName ? GlobalConfig.forScreen(screenName).bar : GlobalConfig.bar;
    }

    // Prefer editing an existing per-screen override; otherwise write global so
    // non-overridden bars do not silently fork into screen-specific configs.
    function ownerScreenFor(screenName = ""): string {
        if (!screenName)
            return "";
        const overrides = GlobalConfig.forScreen(screenName).bar.overrides ?? [];
        return overrides.includes("entries") || overrides.includes("statusIcons") ? screenName : "";
    }

    function trayIconsDirtyFor(screenName = ""): bool {
        if (!screenName) {
            const tray = GlobalConfig.bar.tray;
            if ((tray.hiddenIcons?.length ?? 0) > 0 || (tray.alwaysVisible?.length ?? 0) > 0 || (tray.order?.length ?? 0) > 0)
                return true;
        }
        return (root._barConfig(screenName).entries ?? []).some(entry => TrayRegistry.keyOfRow(entry.id ?? "").length > 0);
    }

    function rowsFor(screenName = ""): var {
        const bar = root._barConfig(screenName);
        const entries = bar.entries ?? [];
        const rows = [];
        for (const item of TrayRegistry.entries ?? []) {
            const id = TrayRegistry.rowOf(item.key);
            if (!item.running && Placement.rowOf(entries, id) === null)
                continue;
            rows.push({
                kind: "trayItem",
                id: id,
                key: item.key,
                place: root.placementOf(id, screenName),
                active: item.running !== false
            });
        }
        for (const widget of BarWidgets.allWidgets) {
            if (!BarWidgets.dragsItself(widget.id))
                continue;
            rows.push({
                kind: widget.id,
                id: widget.id,
                key: "",
                place: root.placementOf(widget.id, screenName),
                active: BarWidgets.saysSomething(widget.id)
            });
        }
        for (const icon of bar.statusIcons.values ?? []) {
            const id = BarWidgets.statusIconPrefix + icon.id;
            rows.push({
                kind: "statusIcon",
                id: id,
                key: "",
                place: root.placementOf(id, screenName),
                active: BarWidgets.statusIconActive(icon.id)
            });
        }
        return rows;
    }

    function iconRowsFor(screenName = ""): var {
        const trayItems = {};
        for (const item of TrayRegistry.entries ?? [])
            trayItems[item.key] = item;
        return (root.rowsFor(screenName) ?? []).map(row => {
            const tray = row.kind === "trayItem" ? trayItems[row.key] : null;
            const metaId = row.kind === "statusIcon" ? BarWidgets.statusIconId(row.id) : row.id;
            return Object.assign({}, row, {
                title: tray ? tray.title : BarIconMeta.nameOf(metaId),
                icon: tray ? tray.icon : BarIconMeta.iconOf(metaId),
                running: row.active,
                state: root.iconStateOf(row.id, screenName)
            });
        });
    }

    function kindOf(id: string, screenName = ""): string {
        if (TrayRegistry.keyOfRow(id).length > 0)
            return "trayItem";
        const iconId = BarWidgets.statusIconId(id);
        if (iconId.length === 0)
            return "widget";
        return (root._barConfig(screenName).statusIcons.values ?? []).some(icon => icon.id === iconId) ? "statusIcon" : "widget";
    }

    function declaredZone(id: string): string {
        return root.zones[id] ?? Placement.BAR_ZONE;
    }

    function anchorOf(id: string, screenName = ""): string {
        switch (root.kindOf(id, screenName)) {
        case "statusIcon":
            return "statusIcons";
        case "trayItem":
            return "tray";
        default:
            return "";
        }
    }

    function placementOf(id: string, screenName = ""): string {
        const bar = root._barConfig(screenName);
        const row = Placement.rowOf(bar.entries ?? [], id);
        switch (root.kindOf(id, screenName)) {
        case "trayItem":
            return Placement.placeOf(row, Placement.trayFallback(TrayRegistry.stateOf(TrayRegistry.keyOfRow(id)), bar.tray.compact));
        case "statusIcon": {
            const iconId = BarWidgets.statusIconId(id);
            const icon = (bar.statusIcons.values ?? []).find(icon => icon.id === iconId);
            return Placement.statusPlace(icon ? icon.enabled !== false : false, row, Placement.BAR);
        }
        default:
            return Placement.placeOf(row, Placement.BAR);
        }
    }

    // A switch asks for this: shown, or gone. Shown means drawn on the bar, because a
    // switch that puts an icon somewhere nobody can see it is not a switch anyone can
    // read: the box is where a drag puts things, not where a switch does.
    function setShown(id: string, shown: bool, screenName = ""): void {
        if ((root.placementOf(id, screenName) !== Placement.OFF) === shown)
            return;
        root.setIconState(id, shown ? "visible" : "hidden", screenName);
    }

    function setTrayState(key: string, state: string, screenName = ""): void {
        const bar = root._barConfig(screenName);
        const id = TrayRegistry.rowFor(key);
        const row = Placement.rowOf(bar.entries ?? [], id);
        const options = state === "visible" && row && (row.zone ?? "") === Placement.TRAY_ZONE ? { zone: BarWidgets.trayCellZone(bar) } : undefined;
        root.setPlacement(id, state === "hidden" ? Placement.OFF : state === "visible" ? Placement.BAR : Placement.TRAY, options, screenName);
    }

    function iconStateOf(id: string, screenName = ""): string {
        const place = root.placementOf(id, screenName);
        return place === Placement.OFF ? "hidden" : place === Placement.TRAY ? "collapsed" : "visible";
    }

    function setIconState(id: string, state: string, screenName = ""): void {
        if (root.kindOf(id, screenName) === "trayItem") {
            root.setTrayState(TrayRegistry.keyOfRow(id), state, screenName);
            return;
        }
        if (state === "hidden")
            root.setPlacement(id, Placement.OFF, undefined, screenName);
        else if (state === "collapsed")
            root.setPlacement(id, Placement.TRAY, undefined, screenName);
        else {
            const bar = root._barConfig(screenName);
            const row = Placement.rowOf(bar.entries ?? [], id);
            const zone = row && (row.zone ?? "") !== Placement.TRAY_ZONE ? row.zone : root.declaredZone(id);
            const options = { zone: zone };
            if (row && row.inStatusPill !== undefined)
                options.inStatusPill = row.inStatusPill;
            root.setPlacement(id, Placement.BAR, options, screenName);
        }
    }

    function moveTray(from: int, to: int, screenName = ""): void {
        TrayRegistry.move(from, to);
        root.orderTrayRows(screenName);
    }

    function moveTrayIcon(key: string, delta: int, screenName = ""): void {
        TrayRegistry.moveBy(key, delta);
        root.orderTrayRows(screenName);
    }

    function orderTrayRows(screenName = ""): void {
        const entries = root._barConfig(screenName).entries ?? [];
        const ordered = Placement.arrangeTrayRows(entries, TrayRegistry.rowPrefix, GlobalConfig.bar.tray.order ?? []);
        root.replaceAll(ordered, screenName);
    }

    function forgetTrayIcon(key: string, screenName = ""): void {
        const item = TrayRegistry.itemOf(key);
        const names = item ? TrayRegistry.keysOf(item) : [key];
        root.replaceAll((root._barConfig(screenName).entries ?? []).filter(entry => !names.includes(TrayRegistry.keyOfRow(entry.id ?? ""))), screenName);
        TrayRegistry.forget(key);
    }

    function resetTrayIcons(screenName = ""): void {
        root.replaceAll((root._barConfig(screenName).entries ?? []).filter(entry => TrayRegistry.keyOfRow(entry.id ?? "").length === 0), screenName);
        // hiddenIcons, alwaysVisible, and order are global-only properties.
        if (!screenName) {
            const tray = GlobalConfig.bar.tray;
            tray.resetOption("hiddenIcons");
            tray.resetOption("alwaysVisible");
            tray.resetOption("order");
        }
    }

    function setPlacement(id: string, place: string, options: var, screenName = ""): void {
        const bar = root._barConfig(screenName);
        const kind = root.kindOf(id, screenName);
        const outcome = Placement.plan({
            rows: bar.entries ?? [],
            id: id,
            place: place,
            kind: kind,
            beforeId: options?.beforeId ?? "",
            zone: options?.zone,
            inStatusPill: options?.inStatusPill,
            declaredZone: root.declaredZone(id),
            widgets: BarWidgets.allWidgets,
            zones: root.zones,
            anchorOf: widgetId => root.anchorOf(widgetId, screenName),
            trayKey: kind === "trayItem" ? TrayRegistry.keyOfRow(id) : "",
            compact: bar.tray.compact
        });

        if (outcome.rows && !Placement.sameRows(outcome.rows, bar.entries ?? []))
            bar.entries = outcome.rows;

        if (outcome.iconEnabled !== undefined && outcome.iconEnabled !== null) {
            const values = bar.statusIcons.values ?? [];
            const index = values.findIndex(icon => icon.id === BarWidgets.statusIconId(id));
            if (index >= 0 && values[index].enabled !== outcome.iconEnabled)
                bar.statusIcons.at(index).enabled = outcome.iconEnabled;
        }

        if (outcome.trayKey)
            TrayRegistry.setState(outcome.trayKey, outcome.trayState);

        if (options?.beforeKey && TrayRegistry.keyOfRow(id).length > 0)
            TrayRegistry.moveBefore(TrayRegistry.keyOfRow(id), options.beforeKey);
    }

    function replaceAll(entries: var, screenName = ""): void {
        const bar = root._barConfig(screenName);
        const next = (entries ?? []).slice();
        if (Placement.sameRows(next, bar.entries ?? []))
            return;
        bar.entries = next;
    }

    function resetToDefaults(screenName = ""): void {
        const node = root._barConfig(screenName);
        node.resetOption("entries");
        node.resetOption("statusIcons");
        if (!screenName) {
            const tray = GlobalConfig.bar.tray;
            tray.resetOption("alwaysVisible");
            tray.resetOption("hiddenIcons");
            tray.resetOption("order");
        }
    }
}
