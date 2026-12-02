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
    property var _launching: ({})
    property var _launchTimestamps: ({})
    property var _pinnedCache: null
    property var _entryCache: ({})

    readonly property bool _useDockPanel: Boolean(Config.dockPanel && Config.dockPanel.enabled)

    readonly property var _pinnedApps: _useDockPanel
        ? (GlobalConfig.dockPanel.pinnedApps || [])
        : (GlobalConfig.bar.dock.pinnedApps || [])

    readonly property int _grouping: _useDockPanel
        ? Config.dockPanel.windowGrouping
        : GlobalConfig.bar.dock.windowGrouping

    readonly property bool _currentDesktopOnly: _useDockPanel
        ? Config.dockPanel.currentDesktopOnly
        : Config.bar.dock.currentDesktopOnly

    readonly property bool reordering: _reorderActive

    function dock(screen: string): var {
        const key = screen || "";
        const rec = _screens[key];

        return rec ? rec.record : { screen: key, model: null, tiles: [], count: 0 };
    }

    function _syncScreens(): void {
        const next = Object.assign({}, _screens);
        let added = false;

        for (const screen of Quickshell.screens) {
            const key = screen.name || "";
            if (next[key])
                continue;

            const model = Qt.createQmlObject("import QtQuick; ListModel {}", root);
            next[key] = {
                model: model,
                signature: "",
                tiles: [],
                order: [],
                record: { screen: key, model: model, tiles: [], count: 0 }
            };
            added = true;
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
        for (const screen of Object.keys(_screens))
            _rebuild(screen);
    }

    function _rebuild(screen: string): void {
        if (_reorderActive)
            return;

        const rec = _screens[screen];
        if (!rec)
            return;

        const built = DockTiles.build({
            toplevels: _toplevelsFor(screen),
            pinned: _resolvePinned(_pinnedApps).map(entry => ({
                id: entry.id,
                appClass: entry.id.replace(".desktop", ""),
                entry: entry,
                iconName: entry.id
            })),
            grouping: _groupingMode(),
            previous: rec.order,
            activeAddress: Kwin.activeWindow && Kwin.activeWindow.address ? String(Kwin.activeWindow.address) : "",
            launching: _launching,
            matches: (appClass, tile) => Kwin.classNamesApp(appClass, [tile.id, tile.appClass]),
            resolve: (appClass, toplevel) => {
                const described = _resolveEntry(appClass);
                if (!described.entry) {
                    WinIcons.request(appClass, toplevel && toplevel.title ? toplevel.title : "", toplevel && toplevel.pid ? toplevel.pid : 0, toplevel && toplevel.address ? String(toplevel.address) : "");
                }
                return described;
            }
        });

        if (built.signature === rec.signature)
            return;

        _syncModel(rec, built.tiles);

        rec.signature = built.signature;
        rec.tiles = built.tiles;
        rec.order = built.tiles.map(t => t.id);
        rec.record = { screen: screen, model: rec.model, tiles: built.tiles, count: built.tiles.length };

        _launching = built.launching;
        _screens = Object.assign({}, _screens);
    }

    function _groupingMode(): string {
        if (_grouping === DockWindowGrouping.Ungrouped)
            return "ungrouped";
        if (_grouping === DockWindowGrouping.PinnedFirst)
            return "pinnedFirst";
        return "combined";
    }

    function _syncModel(rec: var, tiles: var): void {
        const model = rec.model;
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
            return;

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
    }

    function _toplevelsFor(screen: string): var {
        const list = Kwin.windowList || [];
        const singleScreen = !screen || Quickshell.screens.length <= 1;

        const onScreen = singleScreen ? list : list.filter(w => {
            const out = w.output || w.monitor;
            return !out || out === screen;
        });

        if (!_currentDesktopOnly)
            return onScreen;

        return Kwin.filterWindows(onScreen, Kwin.activeWorkspaceFor(screen || null), singleScreen ? "" : screen, true);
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
        const focused = Kwin.focusedMonitor;
        return DockTiles.screenFor(Object.keys(_screens),
            Kwin.cursorOutputName ? Kwin.cursorOutputName() : "",
            focused && focused.name ? focused.name : "");
    }

    function activateIndex(idx: int): void {
        const rec = _screens[_activeScreen()];
        if (!rec || idx < 0 || idx >= rec.tiles.length)
            return;
        activate(rec.tiles[idx]);
    }

    function activateNewIndex(idx: int): void {
        const rec = _screens[_activeScreen()];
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

    function moveTile(screen: string, from: int, to: int): void {
        const key = screen || "";
        const rec = _screens[key];

        if (!rec) return;
        if (from === undefined || to === undefined || from === to) return;
        if (from < 0 || to < 0 || from >= rec.tiles.length || to >= rec.tiles.length) return;

        rec.model.move(from, to, 1);

        const tiles = rec.tiles.slice();
        tiles.splice(to, 0, tiles.splice(from, 1)[0]);
        rec.tiles = tiles;
        rec.order = tiles.map(t => t.id);
        rec.record = { screen: key, model: rec.model, tiles: tiles, count: tiles.length };
        _screens = Object.assign({}, _screens);
    }

    function beginReorder(): void {
        _reorderActive = true;
    }

    function endReorder(screen: string, save: bool = true): void {
        _reorderActive = false;
        if (save)
            _saveOrder(screen || "");
    }

    function _saveOrder(screen: string): void {
        const rec = _screens[screen];
        if (!rec)
            return;

        const pinned = rec.tiles.filter(t => t.isPinned).map(t => t.id);
        const current = _pinnedApps;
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
            if (_useDockPanel)
                GlobalConfig.dockPanel.pinnedApps = pinned;
            else
                GlobalConfig.bar.dock.pinnedApps = pinned;
        }

        rec.signature = "";
    }

    function desktopEntry(appClass: string): var {
        return _resolveEntry(appClass).entry;
    }

    function pinnedByPattern(id: string): bool {
        if (!id) return false;
        return (_pinnedApps || []).some(pattern => Strings.isRegex(pattern) && Strings.testRegex(pattern, id));
    }

    function _matchesApp(pattern: string, id: string): bool {
        if (!pattern || !id) return false;
        if (pattern === id) return true;
        if (Strings.testRegex(pattern, id)) return true;
        if (id.endsWith(".desktop") && Strings.testRegex(pattern, id.replace(".desktop", ""))) return true;
        if (pattern.endsWith(".desktop") && Strings.testRegex(id, pattern.replace(".desktop", ""))) return true;
        return false;
    }

    function isPinned(id: string): bool {
        if (!id) return false;
        const current = _pinnedApps || [];
        for (let i = 0; i < current.length; i++) {
            if (_matchesApp(current[i], id))
                return true;
        }
        return false;
    }

    function pinApp(id: string): void {
        const targetNode = _useDockPanel ? GlobalConfig.dockPanel : GlobalConfig.bar.dock;
        const current = [...(targetNode.pinnedApps || [])];
        if (!isPinned(id)) {
            current.push(id);
            targetNode.pinnedApps = current;
        }
    }

    function unpinApp(id: string): void {
        const targetNode = _useDockPanel ? GlobalConfig.dockPanel : GlobalConfig.bar.dock;
        const current = (targetNode.pinnedApps || []).filter(item => !_matchesApp(item, id));
        targetNode.pinnedApps = current;
    }

    function publishMinimizeGeometries(screen: string, sourceItem: var, win: var, isHorizontal: bool, originX: real, originY: real, itemSize: real, spacing: real, span: real, scrolled: real, position: string): void {
        if (!win || span <= 0 || itemSize <= 0)
            return;

        const rec = _screens[screen || ""];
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
        function onPinnedAppsChanged(): void {
            if (!root._useDockPanel) {
                root._pinnedCache = null;
                root.scheduleRebuild();
            }
        }

        target: GlobalConfig.bar.dock
    }

    Connections {
        function onPinnedAppsChanged(): void {
            if (root._useDockPanel) {
                root._pinnedCache = null;
                root.scheduleRebuild();
            }
        }

        target: GlobalConfig.dockPanel
    }

    Connections {
        function onMonitorsChanged(): void {
            root._syncScreens();
        }

        function onWindowListChanged(): void {
            root.scheduleRebuild();
        }

        function onActiveWindowChanged(): void {
            root.scheduleRebuild();
        }

        function onActiveWsIdChanged(): void {
            if (root._currentDesktopOnly)
                root.scheduleRebuild();
        }

        function onActiveByOutputChanged(): void {
            if (root._currentDesktopOnly)
                root.scheduleRebuild();
        }

        target: Kwin
    }

    Connections {
        function onCurrentDesktopOnlyChanged(): void {
            if (!root._useDockPanel)
                root.scheduleRebuild();
        }

        function onWindowGroupingChanged(): void {
            if (!root._useDockPanel)
                root.scheduleRebuild();
        }

        target: Config.bar.dock
    }

    Connections {
        function onCurrentDesktopOnlyChanged(): void {
            if (root._useDockPanel)
                root.scheduleRebuild();
        }

        function onWindowGroupingChanged(): void {
            if (root._useDockPanel)
                root.scheduleRebuild();
        }

        function onEnabledChanged(): void {
            root._pinnedCache = null;
            root.scheduleRebuild();
        }

        target: Config.dockPanel
    }

    Connections {
        function onValuesChanged(): void {
            root._pinnedCache = null;
            root._entryCache = ({});
            for (const screen of Object.keys(root._screens))
                root._screens[screen].signature = "";
            root.scheduleRebuild();
        }

        target: DesktopEntries.applications
    }
}
