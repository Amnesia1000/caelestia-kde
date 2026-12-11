pragma Singleton

import QtQuick
import Quickshell
import Caelestia
import Caelestia.Config
import Caelestia.Services
import qs.services
import qs.utils
import "DockTiles.js" as DockTiles

Singleton {
    id: root

    property var _screens: ({})
    property bool _reorderActive: false
    property var _reorderSnapshot: null
    property var _launching: ({})
    property var _launchTimestamps: ({})
    property var _pinnedCache: null
    property var _entryCache: ({})

    readonly property bool _useDockPanel: Boolean(Config.dockPanel && Config.dockPanel.enabled)

    // The bar's dock and the floating dock can both be on screen, and each keeps its own
    // tiles: what is pinned, how windows group and whether other desktops count all come
    // from the dock that asks for them. They share the window list and nothing else, so
    // enabling one never rewrites the other's order.
    readonly property string _defaultSource: root._useDockPanel ? "panel" : "bar"
    // Each record reads one dock's settings, so both docks' keys are watched here: a
    // rebuild is due when either of them changes.
    readonly property string _watchPinned: `${JSON.stringify(GlobalConfig.bar.dock.pinnedApps || [])}|${JSON.stringify(GlobalConfig.dockPanel.pinnedApps || [])}`
    readonly property int _watchGrouping: root._groupingFor("bar") + root._groupingFor("panel")
    readonly property bool _watchDesktop: root._currentDesktopOnlyFor("bar") || root._currentDesktopOnlyFor("panel")
    readonly property bool reordering: _reorderActive
    readonly property var _screenNames: Screens.screens.map(s => s.name)

    function _source(panel: string): string {
        if (panel === "panel" || panel === "dockPanel")
            return "panel";
        if (panel === "bar")
            return "bar";
        return root._defaultSource;
    }

    function _key(screen: string, panel: string): string {
        return `${root._source(panel)}|${screen || ""}`;
    }

    function _pinnedAppsFor(panel: string): var {
        return root._source(panel) === "panel" ? (GlobalConfig.dockPanel.pinnedApps || []) : (GlobalConfig.bar.dock.pinnedApps || []);
    }

    function _groupingFor(panel: string): int {
        return root._source(panel) === "panel" ? Config.dockPanel.windowGrouping : GlobalConfig.bar.dock.windowGrouping;
    }

    function _currentDesktopOnlyFor(panel: string): bool {
        return root._source(panel) === "panel" ? Config.dockPanel.currentDesktopOnly : Config.bar.dock.currentDesktopOnly;
    }

    function dock(screen: string, source: string): var {
        const rec = _screens[root._key(screen, source)];

        return {
            model: rec ? rec.model : null,
            tiles: rec ? rec.tiles : [],
            count: rec ? rec.tiles.length : 0
        };
    }

    function tileFor(screen: string, id: string, source: string): var {
        const rec = _screens[root._key(screen, source)];
        if (!rec || !id)
            return null;

        for (let i = 0; i < rec.tiles.length; i++) {
            if (rec.tiles[i].id === id)
                return rec.tiles[i];
        }

        return null;
    }

    function _syncScreens(): void {
        const next = Object.assign({}, _screens);
        let added = false;

        for (const screen of Screens.screens) {
            for (const source of ["bar", "panel"]) {
                const key = `${source}|${screen.name || ""}`;
                if (next[key])
                    continue;

                next[key] = {
                    model: Qt.createQmlObject("import QtQuick; ListModel {}", root),
                    screen: screen.name || "",
                    source: source,
                    signature: "",
                    tiles: []
                };
                added = true;
            }
        }

        if (added) {
            _screens = next;
            scheduleRebuild();
        }
    }

    function scheduleRebuild(): void {
        Qt.callLater(root._rebuildAll);
    }

    function _rebuildAll(): void {
        for (const key of Object.keys(_screens))
            _rebuild(key);
    }

    function _rebuild(key: string): void {
        if (_reorderActive)
            return;

        const rec = _screens[key];
        if (!rec)
            return;

        const built = DockTiles.build({
            toplevels: _toplevelsFor(rec.screen, rec.source),
            pinned: _resolvePinned(_pinnedAppsFor(rec.source)),
            grouping: _groupingMode(rec.source),
            previous: rec.tiles.map(t => t.id),
            activeAddress: Kwin.activeWindow && Kwin.activeWindow.address ? String(Kwin.activeWindow.address) : "",
            launching: _launching,
            matches: (appClass, tile) => Kwin.classNamesApp(appClass, [tile.id, tile.appClass]),
            resolve: (appClass, toplevel) => {
                const described = _resolveEntry(appClass);
                const entry = described.entry;
                if (!entry || WinIcons.isPlaceholderIcon(entry)) {
                    WinIcons.request(appClass, toplevel && toplevel.title ? toplevel.title : "", toplevel && toplevel.pid ? toplevel.pid : 0, toplevel && toplevel.address ? String(toplevel.address) : "");
                }
                return described;
            }
        });

        if (built.signature === rec.signature)
            return;

        rec.tiles = _syncModel(rec.model, built.tiles);
        rec.signature = built.signature;

        _launching = built.launching;
        _screens = Object.assign({}, _screens);
    }

    function _groupingMode(source: string): string {
        const grouping = root._groupingFor(source);
        if (grouping === DockWindowGrouping.Ungrouped)
            return "ungrouped";
        if (grouping === DockWindowGrouping.PinnedFirst)
            return "pinnedFirst";
        return "combined";
    }

    function _syncModel(model: var, tiles: var): var {
        let changed = tiles.length !== model.count;

        if (!changed) {
            for (let i = 0; i < tiles.length; i++) {
                if (tiles[i].id !== model.get(i).appId) {
                    changed = true;
                    break;
                }
            }
        }

        if (!changed)
            return tiles;

        for (let i = model.count - 1; i >= 0; i--) {
            if (!tiles.some(t => t.id === model.get(i).appId))
                model.remove(i);
        }

        for (const tile of tiles) {
            let exists = false;
            for (let i = 0; i < model.count; i++) {
                if (model.get(i).appId === tile.id) {
                    exists = true;
                    break;
                }
            }
            if (!exists)
                model.append({ appId: tile.id });
        }

        for (let i = 0; i < tiles.length; i++) {
            if (model.get(i).appId === tiles[i].id)
                continue;
            for (let j = i + 1; j < model.count; j++) {
                if (model.get(j).appId === tiles[i].id) {
                    model.move(j, i, 1);
                    break;
                }
            }
        }

        return tiles;
    }

    function _toplevelsFor(screen: string, source: string): var {
        const list = Kwin.windowList || [];
        const onlyOutput = !screen || Quickshell.screens.length <= 1;

        const onScreen = onlyOutput ? list : list.filter(w => {
            const out = w.output || w.monitor;
            return !out || out === screen;
        });

        if (!root._currentDesktopOnlyFor(source))
            return onScreen;

        return Kwin.filterWindows(onScreen, Kwin.activeWorkspaceFor(screen || null), onlyOutput ? "" : screen, true);
    }

    function _resolvePinned(pinnedIds: var): var {
        const key = pinnedIds.join("\n");
        if (_pinnedCache && _pinnedCache.key === key)
            return _pinnedCache.entries;

        const entries = [];
        for (const pid of pinnedIds) {
            for (const entry of DesktopEntries.applications.values) {
                if (Strings.testRegex(pid, entry.id) && !entries.some(e => e.id === entry.id))
                    entries.push(entry);
            }
        }
        _pinnedCache = { key: key, entries: entries };
        return entries;
    }

    function _resolveEntry(appClass: string): var {
        const cached = _entryCache[appClass];
        if (cached !== undefined)
            return cached;

        let entry = null;
        let iconName = appClass;
        if (appClass.toLowerCase().startsWith("steam_app_")) {
            const appId = appClass.substring(10);
            iconName = `steam_icon_${appId}`;
            entry = DesktopEntries.applications.values.find(e => e.id.toLowerCase() === `steam_app_${appId}.desktop` || e.id.toLowerCase() === `steam-${appId}.desktop`) || null;
        } else {
            entry = DesktopEntries.heuristicLookup(appClass) || null;
            if (!entry)
                entry = DesktopEntries.applications.values.find(e => Kwin.classNamesApp(appClass, [e.id])) || null;
            iconName = entry ? entry.id : (appClass.toLowerCase().split(/[^a-z0-9]/)[0] || appClass);
        }

        const resolved = { entry: entry, iconName: iconName };
        _entryCache[appClass] = resolved;
        return resolved;
    }

    function activate(tile: var): void {
        if (!tile)
            return;

        if (tile.toplevels && tile.toplevels.length > 0) {
            let activeIdx = -1;
            const activeAddr = Kwin.activeWindow && Kwin.activeWindow.address ? String(Kwin.activeWindow.address) : "";

            for (let i = 0; i < tile.toplevels.length; i++) {
                const top = tile.toplevels[i];
                if (!top.minimized && (top.focused || (activeAddr !== "" && activeAddr === String(top.address)))) {
                    activeIdx = i;
                    break;
                }
            }

            if (tile.toplevels.length === 1) {
                const addr = String(tile.toplevels[0].address);
                if (activeIdx === 0)
                    Kwin.minimizeWindow(addr);
                else
                    Kwin.focusWindow(addr);
            } else {
                const nextIdx = activeIdx !== -1 ? (activeIdx + 1) % tile.toplevels.length : 0;
                Kwin.focusWindow(String(tile.toplevels[nextIdx].address));
            }
        } else if (tile.entry) {
            _trackLaunch(tile.appClass || tile.id);
            Launch.launchEntry(tile.entry);
        }
    }

    function _trackLaunch(key: string): void {
        if (!key)
            return;

        const launching = Object.assign({}, _launching);
        const timestamps = Object.assign({}, _launchTimestamps);
        launching[key] = true;
        timestamps[key] = Date.now();
        _launchTimestamps = timestamps;
        _launching = launching;
        scheduleRebuild();
    }

    function _activeScreen(): string {
        const names = _screenNames;
        const cursor = Kwin.cursorOutputName();

        if (cursor && names.indexOf(cursor) !== -1)
            return cursor;

        const focused = Kwin.focusedMonitor;
        const focusedName = focused && focused.name ? focused.name : "";

        if (focusedName && names.indexOf(focusedName) !== -1)
            return focusedName;

        return names.length > 0 ? names[0] : "";
    }

    function activateIndex(idx: int): void {
        const rec = _screens[root._key(root._activeScreen(), "")];
        if (!rec || idx < 0 || idx >= rec.tiles.length)
            return;
        activate(rec.tiles[idx]);
    }

    function activateNewIndex(idx: int): void {
        const rec = _screens[root._key(root._activeScreen(), "")];
        if (!rec || idx < 0 || idx >= rec.tiles.length)
            return;

        const tile = rec.tiles[idx];
        if (tile.entry) {
            _trackLaunch(tile.appClass || tile.id);
            Launch.launchEntry(tile.entry);
        } else if (tile.toplevels && tile.toplevels.length > 0) {
            activate(tile);
        }
    }

    function moveTile(screen: string, from: int, to: int, source: string): void {
        const rec = _screens[root._key(screen, source)];

        if (!rec) return;
        if (from === undefined || to === undefined || from === to) return;
        if (from < 0 || to < 0 || from >= rec.tiles.length || to >= rec.tiles.length) return;

        const tiles = rec.tiles.slice();
        tiles.splice(to, 0, tiles.splice(from, 1)[0]);
        rec.tiles = _syncModel(rec.model, tiles);
        _screens = Object.assign({}, _screens);
    }

    function beginReorder(screen: string, source: string): void {
        _reorderActive = true;

        const rec = _screens[root._key(screen, source)];
        _reorderSnapshot = rec ? rec.tiles : null;
    }

    function endReorder(screen: string, source: string): void {
        _reorderActive = false;
        _reorderSnapshot = null;
        _saveOrder(screen, source);
    }

    function cancelReorder(screen: string, source: string): void {
        _reorderActive = false;

        const rec = _screens[root._key(screen, source)];
        if (rec && _reorderSnapshot) {
            rec.tiles = _syncModel(rec.model, _reorderSnapshot);
            _screens = Object.assign({}, _screens);
        }

        _reorderSnapshot = null;
    }

    function _saveOrder(screen: string, source: string): void {
        const rec = _screens[root._key(screen, source)];
        if (!rec)
            return;

        const pinned = rec.tiles.filter(t => t.isPinned).map(t => t.id);
        const current = root._pinnedAppsFor(source);
        let changed = pinned.length !== current.length;

        if (!changed) {
            for (let i = 0; i < pinned.length; i++) {
                if (pinned[i] !== current[i]) {
                    changed = true;
                    break;
                }
            }
        }

        if (changed) {
            if (root._source(source) === "panel")
                GlobalConfig.dockPanel.pinnedApps = pinned;
            else
                GlobalConfig.bar.dock.pinnedApps = pinned;
        }

        rec.signature = "";
    }

    function desktopEntry(appClass: string): var {
        return _resolveEntry(appClass).entry;
    }

    function pinnedByPattern(id: string, source: string): bool {
        return Strings.testRegexPatterns(root._pinnedAppsFor(source), id);
    }

    function _matchesApp(pattern: string, id: string): bool {
        if (!pattern || !id) return false;
        if (pattern === id) return true;
        if (Strings.testRegex(pattern, id)) return true;
        if (id.endsWith(".desktop") && Strings.testRegex(pattern, id.replace(".desktop", ""))) return true;
        if (pattern.endsWith(".desktop") && Strings.testRegex(id, pattern.replace(".desktop", ""))) return true;
        return false;
    }

    function isPinned(id: string, source: string): bool {
        if (!id) return false;
        const current = root._pinnedAppsFor(source) || [];
        for (let i = 0; i < current.length; i++) {
            if (_matchesApp(current[i], id))
                return true;
        }
        return false;
    }

    function pinApp(id: string, source: string): void {
        const targetNode = root._source(source) === "panel" ? GlobalConfig.dockPanel : GlobalConfig.bar.dock;
        const current = [...(targetNode.pinnedApps || [])];
        if (!isPinned(id, source)) {
            current.push(id);
            targetNode.pinnedApps = current;
        }
    }

    function unpinApp(id: string, source: string): void {
        const targetNode = root._source(source) === "panel" ? GlobalConfig.dockPanel : GlobalConfig.bar.dock;
        const current = (targetNode.pinnedApps || []).filter(item => !_matchesApp(item, id));
        targetNode.pinnedApps = current;
    }

    function publishMinimizeGeometries(screen: string, sourceItem: var, win: var, isHorizontal: bool, originX: real, originY: real, itemSize: real, spacing: real, span: real, scrolled: real, position: string, source: string): void {
        if (!win || span <= 0 || itemSize <= 0)
            return;

        const rec = _screens[root._key(screen, source)];
        if (!rec) return;

        const size = Math.round(itemSize);
        const step = itemSize + spacing;

        for (let i = 0; i < rec.tiles.length; i++) {
            const tops = rec.tiles[i].toplevels || [];
            if (tops.length === 0)
                continue;

            const offset = Math.max(0, Math.min(i * step - scrolled, span - size));

            let x = Math.round(isHorizontal ? originX + offset : originX);
            let y = Math.round(isHorizontal ? originY : originY + offset);
            let w = size;
            let h = size;

            if (position === "left") {
                w = x + size;
                x = 0;
            } else if (position === "right") {
                const winW = win ? win.width : 0;
                w = winW > 0 ? winW - x : size;
            } else if (position === "top") {
                h = y + size;
                y = 0;
            } else if (position === "bottom") {
                const winH = win ? win.height : 0;
                h = winH > 0 ? winH - y : size;
            }

            for (let j = 0; j < tops.length; j++) {
                const address = tops[j] && tops[j].address;
                if (address)
                    MinimizeGeometry.setGeometry(sourceItem, String(address), x, y, w, h);
            }
        }
    }

    on_ScreenNamesChanged: root._syncScreens()

    on_WatchPinnedChanged: {
        root._pinnedCache = null;
        root.scheduleRebuild();
    }

    on_WatchGroupingChanged: root.scheduleRebuild()

    on_WatchDesktopChanged: root.scheduleRebuild()

    Component.onCompleted: {
        root._syncScreens();
        root.scheduleRebuild();
    }

    Timer {
        id: staleLaunchTimer

        interval: 2000
        repeat: true
        running: Object.keys(root._launching).length > 0
        onTriggered: {
            const now = Date.now();
            const launching = Object.assign({}, root._launching);
            const timestamps = Object.assign({}, root._launchTimestamps);
            let changed = false;
            for (const key of Object.keys(launching)) {
                if (timestamps[key] && (now - timestamps[key] > 15000)) {
                    delete launching[key];
                    delete timestamps[key];
                    changed = true;
                }
            }
            if (changed) {
                root._launchTimestamps = timestamps;
                root._launching = launching;
                root.scheduleRebuild();
            }
        }
    }

    Connections {
        function onWindowListChanged(): void {
            root.scheduleRebuild();
        }

        function onActiveWindowChanged(): void {
            root.scheduleRebuild();
        }

        function onActiveWsIdChanged(): void {
            if (root._currentDesktopOnlyFor("") || root._currentDesktopOnlyFor("panel"))
                root.scheduleRebuild();
        }

        function onActiveByOutputChanged(): void {
            if (root._currentDesktopOnlyFor("") || root._currentDesktopOnlyFor("panel"))
                root.scheduleRebuild();
        }

        target: Kwin
    }

    Connections {
        function onValuesChanged(): void {
            root._pinnedCache = null;
            root._entryCache = ({});
            for (const key of Object.keys(root._screens))
                root._screens[key].signature = "";
            root.scheduleRebuild();
        }

        target: DesktopEntries.applications
    }
}
