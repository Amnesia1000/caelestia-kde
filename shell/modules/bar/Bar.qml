pragma ComponentBehavior: Bound

import "popouts" as BarPopouts
import "components"
import "components/workspaces"
import "components/performance"
import "../../services/barscroll.js" as BarScroll
import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Services.UPower
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.services
import qs.utils
import qs.modules.bar

Item {
    id: root

    required property ShellScreen screen
    Config.screen: screen.name
    required property DrawerVisibilities visibilities
    required property BarPopouts.Wrapper popouts
    required property bool fullscreen
    property Item currentHoveredItem: null
    // The tray loader that owns the item under the pointer, when that item is
    // nested inside the unified right-zone tray.
    property Item hoveredTray: null

    readonly property int vPadding: Tokens.padding.large

    // The gap between two icons on the bar. It is the layouts' own spacing rather than
    // padding inside each icon, so the row is as tight as the icons allow.
    readonly property real iconSpacing: Tokens.spacing.small

    readonly property real rawScale: !isNaN(Config.bar.scale) ? Config.bar.scale : 1.0
    readonly property real barScale: rawScale < 1.0 ? Math.sqrt(Math.max(0.1, rawScale)) : rawScale
    readonly property int thickness: Math.round(Tokens.sizes.bar.innerWidth * barScale)

    readonly property bool isHorizontal: Config.bar.position === "top" || Config.bar.position === "bottom"

    readonly property real leftZoneSize: isHorizontal ? leftLayout.implicitWidth : leftLayout.implicitHeight
    readonly property real middleZoneSize: isHorizontal ? middleLayout.implicitWidth : middleLayout.implicitHeight
    readonly property real rightZoneSize: isHorizontal ? rightLayout.implicitWidth : rightLayout.implicitHeight

    property var leftEntries: BarWidgets.normalizedZoneEntries({ entries: Config.bar.entries }, "left")
    property var middleEntries: BarWidgets.normalizedZoneEntries({ entries: Config.bar.entries }, "middle")
    property var rightEntries: BarWidgets.normalizedZoneEntries({ entries: Config.bar.entries }, "right")
    readonly property var leftStatusEntries: BarWidgets.statusPillEntries({ entries: Config.bar.entries }, "left")
    readonly property var middleStatusEntries: BarWidgets.statusPillEntries({ entries: Config.bar.entries }, "middle")
    readonly property var rightStatusEntries: BarWidgets.statusPillEntries({ entries: Config.bar.entries }, "right")

    // Whether a drag would land on the bar itself, and where: the groups on the bar take
    // their own drops, so this answers only for the rest of it.
    readonly property bool dropActive: TrayDrag.active && root.trayDropAt(TrayDrag.window, TrayDrag.pos.x, TrayDrag.pos.y)
    readonly property string dropZone: root.dropActive ? root.zoneAt(TrayDrag.pos.x, TrayDrag.pos.y) : ""
    readonly property var dropSlot: root.dropActive ? root.slotAt(root.dropZone, TrayDrag.pos.x, TrayDrag.pos.y) : null

    // Everything that decides where the rows go: the order the entries ask for, and each row
    // the bar has drawn with how big it is. It is read for its changes — the placing itself is
    // done by placeZone, which never leaves a row behind.
    readonly property var rowLayout: {
        const signature = [];
        for (const zone of ["left", "middle", "right"]) {
            const repeater = root.zoneRepeaterFor(zone);
            signature.push(zone, zoneEntriesFor(zone).map(entry => entry.id).join("|"));
            for (let i = 0; i < repeater.count; i++) {
                const item = repeater.itemAt(i);
                if (!item)
                    continue;
                signature.push(item.widgetId, item.visible, item.implicitWidth, item.implicitHeight);
            }
        }
        return signature.join(",");
    }

    function trayEntriesFor(zone: string): var {
        // The tray's icons are rows of the bar now, drawn where they were put rather than
        // clustered in one cell: the cell keeps the chevron that opens the box, and the box
        // holds what is not pinned to the bar.
        void zone;
        return [];
    }

    function statusEntriesFor(zone: string): var {
        if (zone === "left")
            return leftStatusEntries;
        if (zone === "middle")
            return middleStatusEntries;
        return rightStatusEntries;
    }

    // ── Dropping something on the bar ───────────────────────────────────────────────
    // The tray cell, the status pill and the box answer for their own icons. The rest of
    // the bar is this: whatever is dropped lands before the icon it was dropped on, in
    // the zone it was dropped in, so an icon can be put anywhere along the bar rather
    // than only where a group happens to be.

    function zoneLayoutFor(zone: string): var {
        switch (zone) {
        case "left":
            return leftLayout;
        case "middle":
            return middleLayout;
        default:
            return rightLayout;
        }
    }

    function zoneRepeaterFor(zone: string): var {
        switch (zone) {
        case "left":
            return leftRepeater;
        case "middle":
            return middleRepeater;
        default:
            return rightRepeater;
        }
    }

    function zoneEntriesFor(zone: string): var {
        switch (zone) {
        case "left":
            return root.leftEntries;
        case "middle":
            return root.middleEntries;
        default:
            return root.rightEntries;
        }
    }

    // Where a zone puts each of its rows and how big the zone is, measured the way the rows
    // are drawn: along the bar by the icon's own length, across it by the longest one.
    //
    // The bar draws its own rows, so a row is written to its place rather than left to a
    // layout: it keeps the item it was drawn with and slides from where it was to where it
    // went. Every row the bar can see is placed, ordered by the entries and with any row the
    // entries do not name after them, so a row is never left sitting where another one now
    // goes. A row with no length of its own — a group holding nothing just now — takes no
    // place either, or the gap on each side of it would read as one wide gap. The first place
    // is written without a slide, so a row does not fly in from the corner when the bar
    // starts.
    function placeZone(zone: string): void {
        const repeater = root.zoneRepeaterFor(zone);
        const layout = root.zoneLayoutFor(zone);
        if (!repeater || !layout)
            return;

        const order = root.zoneEntriesFor(zone).map(entry => entry.id);
        const rows = [];
        for (let i = 0; i < repeater.count; i++) {
            const item = repeater.itemAt(i);
            if (!item || !item.visible || root.rowLength(item) <= 0)
                continue;
            const at = order.indexOf(item.widgetId);
            rows.push({
                item: item,
                at: at < 0 ? order.length : at
            });
        }
        rows.sort((a, b) => a.at - b.at);

        let along = 0;
        let across = 0;
        for (const row of rows) {
            across = Math.max(across, root.rowBreadth(row.item));
            along += root.rowLength(row.item) + root.iconSpacing;
        }
        const length = Math.max(0, along - (rows.length > 0 ? root.iconSpacing : 0));
        layout.implicitWidth = isHorizontal ? length : across;
        layout.implicitHeight = isHorizontal ? across : length;

        along = 0;
        for (const row of rows) {
            const item = row.item;
            const cross = Math.max(0, Math.round((across - root.rowBreadth(item)) / 2));
            if (isHorizontal) {
                item.x = Math.round(along);
                item.y = cross;
                along += root.rowLength(item) + root.iconSpacing;
            } else {
                item.x = cross;
                item.y = Math.round(along);
                along += root.rowLength(item) + root.iconSpacing;
            }
            item.barZonePlaced = true;
        }
    }

    // How much of the bar a row takes, and how far across it it draws: one is the length along
    // the bar, the other the thickness it wants centring in.
    function rowLength(item: var): real {
        return isHorizontal ? item.implicitWidth : item.implicitHeight;
    }

    function rowBreadth(item: var): real {
        return isHorizontal ? item.implicitHeight : item.implicitWidth;
    }
    // The pointer travels between windows, so it reaches the bar as a point in the scene
    // rather than as one of the bar's own: read it that way before anything here measures
    // it against the bar's size.
    function barPoint(x: real, y: real): point {
        const scene = TrayDrag.toLocal(root.Window.window, x, y);
        return root.mapFromItem(null, scene.x, scene.y);
    }

    // The zone the pointer is in, or the nearest one when it is in none: an empty zone
    // has no width to be inside of.
    function zoneAt(x: real, y: real): string {
        const own = root.barPoint(x, y);
        const along = root.isHorizontal ? own.x : own.y;
        let best = "right";
        let bestDist = Infinity;
        const zones = ["left", "middle", "right"];
        for (const zone of zones) {
            const layout = root.zoneLayoutFor(zone);
            const origin = layout.mapToItem(root, 0, 0);
            const start = root.isHorizontal ? origin.x : origin.y;
            const size = root.isHorizontal ? layout.width : layout.height;
            if (along >= start && along <= start + size)
                return zone;
            const distance = Math.abs(along - (start + size / 2));
            if (distance < bestDist) {
                bestDist = distance;
                best = zone;
            }
        }
        return best;
    }

    // The icon the drop goes in front of, or null for the end of the zone. The icon being
    // carried is not a place of its own: it is still drawn where it was picked up from, and
    // against its own edge every small move would read as "no move".
    //
    // The rows are held in the order they were added rather than the order they are drawn, so
    // the one the drop goes in front of is the nearest of those ending past the pointer, and
    // the end of the zone when the pointer is past them all.
    function slotAt(zone: string, x: real, y: real): var {
        const layout = root.zoneLayoutFor(zone);
        const repeater = root.zoneRepeaterFor(zone);
        const scene = TrayDrag.toLocal(root.Window.window, x, y);
        const p = layout.mapFromItem(null, scene.x, scene.y);
        const along = root.isHorizontal ? p.x : p.y;
        let best = null;
        let bestStart = Infinity;
        for (let i = 0; i < repeater.count; i++) {
            const child = repeater.itemAt(i);
            if (!child || !child.visible || child.id === root.draggedRow())
                continue;
            const start = root.isHorizontal ? child.x : child.y;
            const size = root.rowLength(child);
            // A row with no length of its own holds no place, so a drop cannot go in front of
            // it: the line would sit in a gap that is not there.
            if (size <= 0)
                continue;
            // On an icon, or in the gap before it: either way the drop goes in front of
            // that icon.
            if (along > start + size || start >= bestStart)
                continue;
            best = child;
            bestStart = start;
        }
        return best;
    }

    // The bar's tray cell: the chevron that opens the box. It holds no icons of its own now
    // that the tray's icons are rows, so nothing here reads them out of it.
    function trayCell(): var {
        for (const zone of ["left", "middle", "right"]) {
            const repeater = root.zoneRepeaterFor(zone);
            for (let i = 0; i < repeater.count; i++) {
                const child = repeater.itemAt(i);
                if (child && child.visible && child.id === "tray")
                    return child;
            }
        }
        return null;
    }

    // The row of whatever a drag is carrying, so it is not offered to itself as a place.
    function draggedRow(): string {
        if (TrayDrag.kind === "icon")
            return TrayRegistry.rowOf(TrayDrag.key);
        return TrayDrag.widgetId;
    }

    function onDragScreen(window: var): bool {
        const mine = root.Window.window;
        if (!window || !mine)
            return false;
        return !window.screen || !mine.screen || window.screen === mine.screen;
    }

    // A group that will take this drop keeps it, and keeps the marker that says so.
    function groupTakesDrop(x: real, y: real): bool {
        for (const target of TrayDrag.targets) {
            if (!target || target === root)
                continue;
            if (target.trayDropAt(TrayDrag.window, x, y))
                return true;
        }
        return false;
    }

    function trayDropAt(window: var, x: real, y: real): bool {
        if (!root.onDragScreen(window) || root.groupTakesDrop(x, y))
            return false;
        const p = root.barPoint(x, y);
        return p.x >= -2 && p.y >= -2 && p.x <= root.width + 2 && p.y <= root.height + 2;
    }


    function trayDrop(source: var, x: real, y: real): void {
        if (!source)
            return;

        const zone = root.zoneAt(x, y);
        const slot = root.slotAt(zone, x, y);
        const id = source.kind === "icon" ? TrayRegistry.rowOf(source.key) : source.widgetId;
        // The tray's cell is the chevron that opens the box, not a place icons are drawn in:
        // a drop on the bar is a row of the bar, in front of the icon the line marks.
        const beforeId = slot?.id ?? "";
        BarPlacements.setPlacement(id, "bar", {
            zone: zone,
            beforeId: beforeId,
            // A tray icon that lands on another tray icon is ordered by the tray's own
            // list as well, which is what a row of icons beside each other is drawn from.
            beforeKey: beforeId ? TrayRegistry.keyOfRow(beforeId) : "",
            inStatusPill: false
        });
    }

    function resetHover(): void {
        if (currentHoveredItem)
            currentHoveredItem = null;
    }

    function getLoaderAt(x, y) {
        root.hoveredTray = null;

        let items = [leftLayout, middleLayout, rightLayout];
        for (let i = 0; i < items.length; i++) {
            let layout = items[i];
            let localPos = mapToItem(layout, x, y);
            if (localPos.x >= 0 && localPos.x <= layout.width && localPos.y >= 0 && localPos.y <= layout.height) {
                let ch = layout.childAt(localPos.x, localPos.y);
                if (ch && ch.hasOwnProperty("id")) {
                    if ((ch.id === "tray" || ch.id === "statusIcons" || ch.id === "pinnedTray") && ch.item && typeof ch.item.widgetAt === "function") {
                        const inner = ch.item.widgetAt(root, x, y);
                        if (inner) {
                            if (ch.id === "tray")
                                root.hoveredTray = ch;
                            return inner;
                        }
                    }
                    if (ch.id === "tray")
                        root.hoveredTray = ch;
                    return ch;
                }
            }
        }
        return null;
    }

    function closeTray(): void {
        if (popouts.currentName !== "trayOverflow")
            return;
        // A box the user opened stays until they dismiss it.
        if (popouts.staysOpen)
            return;
        popouts.hasCurrent = false;
    }

    // Icons tell you what they are on hover, and that is all: the panel behind one of
    // them opens on a click, or on a right-click when it is a menu.
    function isInfoOnlyOnHover(id: string): bool {
        switch (id) {
        case "appmenu":
        case "github":
        case "keepawake":
        case "media":
        case "performance":
        case "shortcuts":
        case "screencapture":
        case "updateIndicator":
        case "weather":
            return true;
        default:
            return BarWidgets.statusIconId(id).length > 0;
        }
    }

    function checkPopout(pos: real): void {
        // The launcher owns hover while it is open. Nothing on the bar takes it
        // over, and nothing here closes what the launcher's dismissal owns.
        if (popouts.hoverSuppressed)
            return;

        // A context menu stays open while the pointer moves over the bar, so
        // the hover routing below must not take it over or close it.
        if (popouts.isContextPopout)
            return;

        // A box the user opened is theirs to dismiss: hovering the bar must not swap
        // it for another panel or take it away.
        if (popouts.staysOpen && popouts.hasCurrent)
            return;

        // Dragging a widget between the tray and its overflow panel must not let
        // the hover routing swap the panel out from under the pointer.
        if (TrayDrag.active)
            return;

        const ch = getLoaderAt(isHorizontal ? pos : width / 2, isHorizontal ? height / 2 : pos);

        currentHoveredItem = ch?.item ?? null;

        if (root.hoveredTray) {
            closeTrayTimer.stop();
        } else if (!popouts.hasCurrent || !TrayRegistry.isTrayPopout(popouts.currentName)) {
            if (!closeTrayTimer.running)
                closeTrayTimer.restart();
        }

        if (!ch) {
            if (popouts.hasCurrent && (popouts.currentName === "dockhover" || popouts.currentName === "greeter" || popouts.currentName === "greetercontext")) return;
            if (!Config.bar.popouts.tray && TrayRegistry.isTrayPopout(popouts.currentName)) return;
            popouts.hasCurrent = false;
            return;
        }

        const id = ch.id;
        let mappedChPos = mapFromItem(ch, 0, 0);
        const top = isHorizontal ? mappedChPos.x : mappedChPos.y;

        if (id === "tray" && !Config.bar.popouts.tray) {
            return;
        } else if (id === "tray" && Config.bar.popouts.tray && !visibilities.sidebar) {
            // The arrow opens the overflow panel, and the bar's hover routing must not
            // close that panel the moment the pointer reaches it. Reaching an icon
            // only names it: the menu behind one is the right button's job.
            if ((ch.item as Tray).arrowHit(root, pos) && popouts.currentName !== "trayOverflow")
                popouts.hasCurrent = false;
        } else if (root.isInfoOnlyOnHover(id)) {
            // Hovering an icon says what it is. Its panel opens on a click, or on a
            // right-click for an icon with a menu, so nothing opens here.
            return;
        } else if (id === "greeter") {
            if (Config.bar.popouts.greeter && Config.bar.greeter.showOnHover) {
                const item = ch.item as Item;
                if (item) {
                    const relPos = pos - top;
                    const inside = isHorizontal ? (relPos >= 0 && relPos <= item.implicitWidth) : (relPos >= 0 && relPos <= item.implicitHeight);
                    if (inside) {
                        if (!popouts.hasCurrent || popouts.currentName !== "greetercontext") {
                            popouts.currentName = "greeter";
                            popouts.currentCenter = isHorizontal ? item.mapToItem(null, item.implicitWidth / 2, 0).x : (item.mapToItem(null, 0, item.implicitHeight / 2).y ?? 0);
                            popouts.hasCurrent = true;
                        }
                    } else {
                        if (popouts.currentName !== "greetercontext") {
                            popouts.hasCurrent = false;
                        }
                    }
                } else {
                    popouts.hasCurrent = false;
                }
            } else {
                if (popouts.hasCurrent && popouts.currentName !== "greeter" && popouts.currentName !== "greetercontext")
                    popouts.hasCurrent = false;
            }
        } else if (id === "dock") {
            if (popouts.hasCurrent && (popouts.currentName === "dockcontext" || popouts.currentName === "dockbgcontext" || popouts.currentName === "greeter" || popouts.currentName === "greetercontext" || popouts.currentName === "statusiconscontext")) return;

            const item = ch.item;
            if (item && typeof item.handleHover === "function") {
                const relPos = pos - top;
                item.handleHover(relPos, isHorizontal, popouts);
                return;
            }
            popouts.hasCurrent = false;
        } else if (id === "github") {
            const item = ch.item as Item;
            if (item) {
                const relPos = pos - top;
                const inside = isHorizontal ? (relPos >= 0 && relPos <= item.implicitWidth) : (relPos >= 0 && relPos <= item.implicitHeight);
                if (inside) {
                    popouts.currentName = "github";
                    popouts.currentCenter = isHorizontal ? item.mapToItem(null, item.implicitWidth / 2, 0).x : (item.mapToItem(null, 0, item.implicitHeight / 2).y ?? 0);
                    popouts.hasCurrent = true;
                } else {
                    popouts.hasCurrent = false;
                }
            } else {
                popouts.hasCurrent = false;
            }
        } else if (id === "weather") {
            const item = ch.item as Item;
            if (item) {
                const relPos = pos - top;
                const inside = isHorizontal ? (relPos >= 0 && relPos <= item.implicitWidth) : (relPos >= 0 && relPos <= item.implicitHeight);
                if (inside) {
                    popouts.currentName = id;
                    popouts.currentCenter = isHorizontal ? item.mapToItem(null, item.implicitWidth / 2, 0).x : (item.mapToItem(null, 0, item.implicitHeight / 2).y ?? 0);
                    popouts.hasCurrent = true;
                } else {
                    popouts.hasCurrent = false;
                }
            } else {
                popouts.hasCurrent = false;
            }
        } else if (id === "media") {
            const item = ch.item as Item;
            if (item) {
                const relPos = pos - top;
                const inside = isHorizontal ? (relPos >= 0 && relPos <= item.implicitWidth) : (relPos >= 0 && relPos <= item.implicitHeight);
                if (inside) {
                    popouts.currentName = "media";
                    popouts.currentCenter = isHorizontal ? item.mapToItem(null, item.implicitWidth / 2, 0).x : (item.mapToItem(null, 0, item.implicitHeight / 2).y ?? 0);
                    popouts.hasCurrent = true;
                } else {
                    popouts.hasCurrent = false;
                }
            } else {
                popouts.hasCurrent = false;
            }
        } else if (id === "clock") {
            if (popouts.hasCurrent && popouts.currentName !== "clock")
                popouts.hasCurrent = false;
        } else {
            const item = ch.item;
            if (item && typeof item.handleHover === "function") {
                item.handleHover(pos - top, isHorizontal, popouts);
                return;
            }
            popouts.hasCurrent = false;
        }
    }

    function handleWheel(pos: real, angleDelta: point): void {
        const ch = getLoaderAt(isHorizontal ? pos : width / 2, isHorizontal ? height / 2 : pos);

        if (ch?.id === "dock") {
            if (ch.item && typeof ch.item.handleWheel === "function") {
                ch.item.handleWheel(angleDelta);
            }
            return;
        }

        const item = ch?.item;
        if (item && typeof item.handleWheel === "function") {
            const mappedChPos = mapFromItem(ch, 0, 0);
            item.handleWheel(pos - (isHorizontal ? mappedChPos.x : mappedChPos.y), isHorizontal, angleDelta);
            return;
        }

        const volumeHalf = BarScroll.isVolumeHalf(pos, isHorizontal ? screen.width : screen.height,
            Config.bar.scrollActions.invertSides);

        if (ch?.id === "workspaces" && Config.bar.scrollActions.workspaces) {
            const mon = (Config.bar.workspaces.perMonitor ? Kwin.monitorFor(screen) : Kwin.focusedMonitor);
            const specialWs = mon?.lastIpcObject.specialWorkspace.name;
            if (specialWs?.length > 0)
                Kwin.dispatch(Kwin.usingLua ? `hl.dsp.workspace.toggle_special("${specialWs.slice(8)}")` : `togglespecialworkspace ${specialWs.slice(8)}`);
            else {
                const activeId = Kwin.activeWsId;
                if (angleDelta.y < 0 || activeId > 1)
                    Kwin.dispatch(Kwin.usingLua ? `hl.dsp.focus({ workspace = "r${angleDelta.y > 0 ? "-" : "+"}1" })` : `workspace r${angleDelta.y > 0 ? "-" : "+"}1`);
            }
        } else if (volumeHalf && Config.bar.scrollActions.volume) {
            if (angleDelta.y > 0)
                Audio.incrementVolume();
            else if (angleDelta.y < 0)
                Audio.decrementVolume();
        } else if (Config.bar.scrollActions.brightness) {
            const monitor = Brightness.getMonitorForScreen(screen);
            if (angleDelta.y > 0)
                monitor.stepBrightness(GlobalConfig.services.brightnessIncrement);
            else if (angleDelta.y < 0)
                monitor.stepBrightness(-GlobalConfig.services.brightnessIncrement);
        }
    }

    function applyWidgetContext(widget: var): void {
        if (!widget)
            return;

        const context = {
            bar: root,
            screen: root.screen,
            popouts: root.popouts,
            visibilities: root.visibilities
        };

        for (const name in context)
            if (widget.hasOwnProperty(name))
                widget[name] = context[name];
    }

    function syncRows(): void {
        leftRowSet.sync(root.leftEntries);
        middleRowSet.sync(root.middleEntries);
        rightRowSet.sync(root.rightEntries);
        root.placeAll();
    }

    function placeAll(): void {
        for (const zone of ["left", "middle", "right"])
            root.placeZone(zone);
    }

    onLeftEntriesChanged: {
        leftRowSet.sync(root.leftEntries);
        root.placeAll();
    }

    onMiddleEntriesChanged: {
        middleRowSet.sync(root.middleEntries);
        root.placeAll();
    }

    onRightEntriesChanged: {
        rightRowSet.sync(root.rightEntries);
        root.placeAll();
    }

    onRowLayoutChanged: root.placeAll()

    Component.onCompleted: {
        Logger.mark("bar-ready");
        // First in, so the groups on the bar are asked before it is.
        TrayDrag.register(root, true);
        root.syncRows();
    }

    Component.onDestruction: TrayDrag.unregister(root)

    clip: true

    // The rows each zone draws, kept in step with what the bar should show. A zone is drawn
    // from one of these rather than from the list itself, so a write that only moves an icon
    // moves a row instead of rebuilding every delegate in the zone.
    ListModel {
        id: leftRows
    }

    ListModel {
        id: middleRows
    }

    ListModel {
        id: rightRows
    }

    BarRows {
        id: leftRowSet

        model: leftRows
    }

    BarRows {
        id: middleRowSet

        model: middleRows
    }

    BarRows {
        id: rightRowSet

        model: rightRows
    }

    Timer {
        id: closeTrayTimer

        interval: 400
        onTriggered: root.closeTray()
    }

    Item {
        id: leftLayout

        anchors.left: isHorizontal ? parent.left : undefined
        anchors.top: !isHorizontal ? parent.top : undefined
        anchors.verticalCenter: isHorizontal ? parent.verticalCenter : undefined
        anchors.horizontalCenter: !isHorizontal ? parent.horizontalCenter : undefined

        anchors.leftMargin: isHorizontal ? root.vPadding : 0
        anchors.topMargin: !isHorizontal ? root.vPadding : 0


        Repeater {
            id: leftRepeater

            model: leftRows
            delegate: barDelegate
        }
    }

    Item {
        id: middleLayout

        property real idealX: (parent.width - width) / 2
        property real minX: leftLayout.x + leftLayout.width + Tokens.spacing.medium
        property real maxX: rightLayout.x - width - Tokens.spacing.medium
        property real idealY: (parent.height - height) / 2
        property real minY: leftLayout.y + leftLayout.height + Tokens.spacing.medium
        property real maxY: rightLayout.y - height - Tokens.spacing.medium

        anchors.verticalCenter: isHorizontal ? parent.verticalCenter : undefined
        anchors.horizontalCenter: !isHorizontal ? parent.horizontalCenter : undefined


        Binding on x {
            when: isHorizontal
            value: Math.max(middleLayout.minX, Math.min(middleLayout.idealX, middleLayout.maxX))
        }

        Binding on y {
            when: !isHorizontal
            value: Math.max(middleLayout.minY, Math.min(middleLayout.idealY, middleLayout.maxY))
        }

        Repeater {
            id: middleRepeater

            model: middleRows
            delegate: barDelegate
        }
    }

    Item {
        id: rightLayout

        anchors.right: isHorizontal ? parent.right : undefined
        anchors.bottom: !isHorizontal ? parent.bottom : undefined
        anchors.verticalCenter: isHorizontal ? parent.verticalCenter : undefined
        anchors.horizontalCenter: !isHorizontal ? parent.horizontalCenter : undefined

        anchors.rightMargin: isHorizontal ? root.vPadding + showDesktop.implicitWidth : 0
        anchors.bottomMargin: !isHorizontal ? root.vPadding + showDesktop.implicitHeight : 0


        Repeater {
            id: rightRepeater

            model: rightRows
            delegate: barDelegate
        }
    }

    // Show desktop stays on the bar's edge instead of in the tray, where Windows puts
    // it: one strip at the far right, anchored to the bar so no layout can move it in.
    ShowDesktop {
        id: showDesktop

        isHorizontal: root.isHorizontal
        thickness: root.thickness

        anchors.right: root.isHorizontal ? parent.right : undefined
        anchors.bottom: !root.isHorizontal ? parent.bottom : undefined
        anchors.verticalCenter: root.isHorizontal ? parent.verticalCenter : undefined
        anchors.horizontalCenter: !root.isHorizontal ? parent.horizontalCenter : undefined
    }

    // Where a drag would land on the bar itself: the same line the tray draws, in the gap
    // before the icon the drop goes in front of, or past the last icon of the zone.
    StyledRect {
        id: dropMarker

        readonly property var slot: root.dropSlot
        readonly property var layout: root.dropActive ? root.zoneLayoutFor(root.dropZone) : null
        // The end of the zone, in the bar's own coordinates, for a drop past its last icon.
        readonly property point zoneEnd: {
            if (!dropMarker.layout)
                return Qt.point(0, 0);
            const origin = dropMarker.layout.mapToItem(root, 0, 0);
            return Qt.point(origin.x + dropMarker.layout.width, origin.y + dropMarker.layout.height);
        }

        visible: root.dropActive
        width: root.isHorizontal ? Tokens.padding.extraSmall : Math.round(root.thickness * 0.6)
        height: root.isHorizontal ? Math.round(root.thickness * 0.6) : Tokens.padding.extraSmall
        radius: Tokens.rounding.full
        color: Colours.palette.m3primary
        x: Math.round(root.isHorizontal ? (dropMarker.slot ? dropMarker.slot.mapToItem(root, 0, 0).x - root.iconSpacing / 2 : dropMarker.zoneEnd.x) - dropMarker.width / 2 : (root.width - dropMarker.width) / 2)
        y: Math.round(root.isHorizontal ? (root.height - dropMarker.height) / 2 : (dropMarker.slot ? dropMarker.slot.mapToItem(root, 0, 0).y - root.iconSpacing / 2 : dropMarker.zoneEnd.y) - dropMarker.height / 2)
    }

    // Every entry of the bar is drawn by one chooser, which the tray's box shares so
    // the widgets it holds stay live rather than becoming a copy of an icon.
    BarWidgetDelegate {
        id: barDelegate

        bar: root
    }
}
