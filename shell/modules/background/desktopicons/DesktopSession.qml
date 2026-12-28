pragma ComponentBehavior: Bound

import "LayoutEngine.js" as Engine
import "DesktopModel.js" as Model
import "DesktopGroups.js" as Groups
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Port
import Caelestia.Config
import qs.components
import qs.services
import qs.utils
import qs.modules.launcher.services

// Per-screen desktop session: the file registry, selection, groups, widgets,
// layout reconciliation, rename and file operations, previews and drop
// planning. DesktopIcons renders it; the tiles and the desktop menus call it.
Scope {
    id: root

    // The screen this session belongs to and the geometry the view lays out
    // with.
    required property ShellScreen screenData
    property Item viewItem: null
    property real gridX: 0
    property real gridY: 0
    property int cols: 1
    property int rows: 1
    property real cellWidth: 1
    property real cellHeight: 1
    property int iconSize: 64
    property bool gridReady: false
    // Read by the tiles through the controller.
    property Item glass: null
    property Item wallpaper: null
    property int glassRevision: 0
    property bool quickshellWallpaperActive: false
    property bool widgetsActive: false
    // The view's drag source and preview, the probe that decodes the grabbed
    // image, and the group popup the session opens.
    property var dragSource: null
    property var dragPreview: null
    property var dragImageProbe: null
    property var groupPopup: null
    readonly property point gridOrigin: Qt.point(gridX, gridY)

    readonly property var screenConfig: GlobalConfig.forScreen(screenData.name).background
    readonly property bool iconsEnabled: screenConfig.desktopIconsEnabled
    readonly property bool widgetEditMode: WidgetEditor.active
    readonly property bool materialYou: screenConfig.materialYouIconsEnabled
    readonly property bool vibrant: screenConfig.materialYouIconsVibrant
    readonly property real vibrancy: screenConfig.materialYouIconsVibrancy
    readonly property string desktopDir: Paths.home + "/Desktop"
    readonly property bool isPrimaryScreen: Screens.screens.length > 0 && Screens.screens[0].name === screenData.name
    readonly property bool folderReady: folderModel.status === FolderListModel.Ready

    property var files: ({})

    property var selection: ({})
    property string anchorKey: ""
    property string focusKey: ""
    property bool keyboardActive: false
    property var cutUris: []

    property var dragKeys: []
    property string dragGroup: ""
    property string dragAnchor: ""
    property point dragHotSpot
    property var previewPositions: null
    property var fittedPositions: null
    property var dropCells: []
    property string mergeKey: ""
    // The drop plan the preview was last built for. Drag moves arrive for
    // every pointer motion, and rebuilding the preview re-lays out every tile
    // and recreates the drop cells, so it only happens when the plan changes.
    property string previewPlanKey: ""
    property bool dragImageReady: false
    property bool foreignDrag: false
    property string pendingDragKey: ""
    property string dragImageKey: ""

    property string openGroupId: ""
    property var tiles: ({})
    readonly property var cardTiles: Object.keys(tiles).filter(k => root.isBigKey(k)).map(k => tiles[k])
    // The two list projections the view repeats over. They are exposed as
    // properties because a child object's id cannot be read through the object
    // that owns it, and the view repeats these lists.
    readonly property var entriesModel: entriesModelStore
    readonly property var bigModel: bigModelStore

    property var pendingRenames: ({})
    property var pendingPlacements: ({})
    property point lastPointer: Qt.point(0, 0)
    property string pendingNewName: ""

    property Item renamingDelegate: null
    property bool noteFocused: false
    readonly property bool renameActive: renamingDelegate !== null
    readonly property bool hasSelection: Object.keys(selection).length > 0
    readonly property bool needsKeyboard: hasSelection || openGroupId !== "" || noteFocused
    readonly property var displayPositions: previewPositions ?? fittedPositions ?? DesktopLayout.positions
    readonly property var spans: {
        const out = {};
        for (const id in DesktopLayout.groups) {
            const s = DesktopLayout.groups[id].size;
            if (s && (s.w > 1 || s.h > 1))
                out[DesktopLayout.groupKey(id)] = s;
        }
        for (const id in DesktopLayout.widgets)
            out[DesktopLayout.widgetKey(id)] = DesktopLayout.widgets[id].size;
        return out;
    }
    property var previewSpans: null
    property var previewOrigin: null
    readonly property var displaySpans: previewSpans ?? spans
    readonly property WidgetCatalog widgetCatalog: WidgetCatalog {
        screenName: root.screenData.name
    }

    property string ctrlAdded: ""
    property point pressPoint
    property var fileOpQueue: []
    property string typeAhead: ""

    function isGroupKey(key: string): bool {
        return key.startsWith("g/");
    }

    function isWidgetKey(key: string): bool {
        return key.startsWith("w/");
    }

    function isBigKey(key: string): bool {
        return isWidgetKey(key) || (isGroupKey(key) && key in spans);
    }

    function belongsToThisScreen(pos: var): bool {
        return Engine.belongsToScreen(pos, screenData.name, isPrimaryScreen);
    }

    function spanOf(key: string): var {
        return spans[key] ?? { w: 1, h: 1 };
    }

    function widgetOf(key: string): var {
        return isWidgetKey(key) ? (DesktopLayout.widgets[nameOf(key)] ?? null) : null;
    }

    function nameOf(key: string): string {
        return key.substring(2);
    }

    function entryOf(key: string): var {
        return key.startsWith("f/") ? (files[nameOf(key)] ?? null) : null;
    }

    function groupOf(key: string): var {
        return isGroupKey(key) ? (DesktopLayout.groups[nameOf(key)] ?? null) : null;
    }

    function groupEntries(id: string): var {
        const g = DesktopLayout.groups[id];
        return g ? g.members.map(m => files[m]).filter(e => !!e) : [];
    }

    function groupContaining(name: string): string {
        for (const id in DesktopLayout.groups)
            if (DesktopLayout.groups[id].members.indexOf(name) !== -1)
                return id;
        return "";
    }

    function labelOf(key: string): string {
        if (isWidgetKey(key))
            return widgetCatalog.info(widgetOf(key)?.type ?? "").name;
        if (isGroupKey(key))
            return groupOf(key)?.name ?? "";
        return entryOf(key)?.displayName ?? nameOf(key);
    }

    function entriesFor(keys: var): var {
        const out = [];
        for (const key of keys) {
            if (isGroupKey(key))
                out.push(...groupEntries(nameOf(key)));
            else if (!isWidgetKey(key) && entryOf(key))
                out.push(entryOf(key));
        }
        return out;
    }

    function topLevelKeys(): var {
        const out = [];
        for (let i = 0; i < entriesModel.count; i++)
            out.push(entriesModel.get(i).key);
        for (let i = 0; i < bigModel.count; i++)
            out.push(bigModel.get(i).key);
        return out;
    }

    function contextPositions(): var {
        if (openGroupId !== "")
            return groupPopup.memberPositions();
        const out = {};
        for (const key of topLevelKeys())
            if (DesktopLayout.positions[key] && (iconsEnabled || isWidgetKey(key)))
                out[key] = DesktopLayout.positions[key];
        return out;
    }

    function cellOccupant(col: int, row: int, exclude: var): string {
        return Engine.occupantAt(visiblePositionsTopLevel(), col, row, exclude, spans);
    }

    function registerFile(entry: var): void {
        const next = Object.assign({}, files);
        if (entry.registeredName !== "" && next[entry.registeredName] === entry)
            delete next[entry.registeredName];
        next[entry.fileName] = entry;
        entry.registeredName = entry.fileName;
        files = next;
        Qt.callLater(syncEntries);
    }

    function unregisterFile(entry: var): void {
        const name = entry.registeredName !== "" ? entry.registeredName : entry.fileName;
        if (files[name] !== entry)
            return;
        const next = Object.assign({}, files);
        delete next[name];
        files = next;
        Qt.callLater(syncEntries);
    }

    function modelSpec(): var {
        return {
            isWidgetKey: isWidgetKey,
            isGroupKey: isGroupKey,
            labelOf: labelOf,
            widgetOf: widgetOf,
            entryOf: entryOf,
            rows: rows,
            spans: spans,
            sortKey: DesktopLayout.sortKey
        };
    }

    function arranged(positions: var, newKeys: var): var {
        return Model.arranged(positions, newKeys, modelSpec());
    }

    function samePositions(a: var, b: var): bool {
        return Model.samePositions(a, b);
    }

    function syncEntries(): void {
        if (!DesktopLayout.loaded || !gridReady)
            return;

        const result = Model.reconcile({
            files: files,
            folderReady: folderReady,
            iconsEnabled: iconsEnabled,
            isPrimaryScreen: isPrimaryScreen,
            screenName: screenData.name,
            groups: DesktopLayout.groups,
            widgets: DesktopLayout.widgets,
            positions: DesktopLayout.positions,
            renames: pendingRenames,
            placements: pendingPlacements,
            autoArrange: DesktopLayout.autoArrange,
            cols: cols,
            rows: rows,
            spans: spans,
            spec: modelSpec(),
            isBigKey: isBigKey
        });

        if (result.renamesChanged)
            pendingRenames = result.renames;
        for (const name of result.consumed)
            delete pendingPlacements[name];

        if (result.groupsChanged)
            DesktopLayout.setGroups(result.groups);
        if (!samePositions(result.positions, DesktopLayout.positions))
            DesktopLayout.setPositions(Object.assign({}, DesktopLayout.positions, result.positions));

        mirror(entriesModel, result.entriesKeys);
        mirror(bigModel, result.bigKeys);

        if (openGroupId !== "" && !result.groups[openGroupId] && folderReady)
            closeGroup();
        pruneSelection();
        if (pendingNewName !== "" && files[pendingNewName])
            Qt.callLater(renameNewItem);
    }

    function renameNewItem(): void {
        const key = DesktopLayout.fileKey(pendingNewName);
        if (!tiles[key])
            return;
        pendingNewName = "";
        setSelection([key]);
        startRename(key);
    }

    function mirror(model: ListModel, keys: var): void {
        const want = {};
        for (const key of keys)
            want[key] = true;
        for (let i = model.count - 1; i >= 0; i--)
            if (!want[model.get(i).key])
                model.remove(i);
        const have = {};
        for (let i = 0; i < model.count; i++)
            have[model.get(i).key] = true;
        for (const key of keys)
            if (!have[key])
                model.append({ key });
    }

    function refit(): void {
        if (!DesktopLayout.loaded || !gridReady)
            return;
        const current = contextPositionsTopLevel();
        const next = DesktopLayout.autoArrange
            ? arranged(current, [])
            : Engine.fitIntoGrid(current, cols, rows, spans, lockedKeys());
        for (const k in next) {
            if (next[k])
                next[k] = Object.assign({}, next[k], { screen: screenData.name });
        }
        fittedPositions = samePositions(next, current) ? null : next;
    }

    function visiblePositionsTopLevel(): var {
        const src = fittedPositions ?? DesktopLayout.positions;
        const out = {};
        for (const key of topLevelKeys())
            if (src[key])
                out[key] = src[key];
        return out;
    }

    function contextPositionsTopLevel(): var {
        const out = {};
        for (const key of topLevelKeys())
            if (DesktopLayout.positions[key])
                out[key] = DesktopLayout.positions[key];
        return out;
    }

    function sortBy(key: string): void {
        DesktopLayout.setSortKey(key);
        const current = contextPositionsTopLevel();
        const next = arranged(current, []);
        for (const k in next) {
            if (next[k] && !isWidgetKey(k))
                next[k] = Object.assign({}, next[k], { screen: screenData.name });
        }
        DesktopLayout.setPositions(Object.assign({}, DesktopLayout.positions, next));
        if (!DesktopLayout.autoArrange)
            DesktopLayout.setSortKey("");
    }

    function setAutoArrange(on: bool): void {
        DesktopLayout.setAutoArrange(on);
    }

    function isSelected(key: string): bool {
        return selection[key] === true;
    }

    function selectedKeys(): var {
        return Object.keys(selection);
    }

    function setSelection(keys: var): void {
        const next = {};
        for (const k of keys)
            next[k] = true;
        selection = next;
    }

    function toggleSelected(key: string): void {
        const next = Object.assign({}, selection);
        if (next[key])
            delete next[key];
        else
            next[key] = true;
        selection = next;
    }

    function clearSelection(): void {
        if (Object.keys(selection).length > 0)
            selection = {};
    }

    function pruneSelection(): void {
        const valid = contextPositions();
        const keys = selectedKeys();
        const kept = keys.filter(k => k in valid);
        if (kept.length !== keys.length)
            setSelection(kept);
        if (focusKey !== "" && !(focusKey in valid))
            focusKey = "";
    }

    function rangeTo(key: string): var {
        if (openGroupId !== "")
            return groupPopup.range(anchorKey || key, key);
        return Engine.rangeBetween(contextPositions(), anchorKey || key, key, rows);
    }

    function grabKeyboard(): void {
        root.viewItem.forceActiveFocus();
        DesktopPort.monitors.setActiveOutputName(screenData.name);
    }

    function tilePressed(key: string, mouse: var): void {
        if (renameActive && renamingDelegate !== tiles[key])
            renamingDelegate.commitRename();
        grabKeyboard();
        keyboardActive = false;
        lastPointer = root.viewItem.mapFromItem(tiles[key], mouse.x, mouse.y);
        pressPoint = Qt.point(mouse.x, mouse.y);
        const ctrl = mouse.modifiers & Qt.ControlModifier;
        const shift = mouse.modifiers & Qt.ShiftModifier;
        if (mouse.button === Qt.RightButton) {
            if (!isSelected(key)) {
                setSelection([key]);
                anchorKey = key;
            }
            focusKey = key;
            return;
        }
        if (shift) {
            const range = rangeTo(key);
            setSelection(ctrl ? selectedKeys().concat(range) : range);
        } else if (!ctrl && !isSelected(key)) {
            setSelection([key]);
            anchorKey = key;
        } else if (ctrl && !isSelected(key)) {
            // Ctrl+press adds right away so a Ctrl+drag carries the item;
            // Ctrl+click on a selected item removes it on release instead.
            toggleSelected(key);
            anchorKey = key;
            ctrlAdded = key;
        }
        focusKey = key;
        prepareDragImage(key);
    }

    function tileClicked(key: string, mouse: var): void {
        const ctrl = mouse.modifiers & Qt.ControlModifier;
        const shift = mouse.modifiers & Qt.ShiftModifier;
        if (ctrl) {
            if (ctrlAdded !== key)
                toggleSelected(key);
            ctrlAdded = "";
            anchorKey = key;
            return;
        }
        ctrlAdded = "";
        if (shift)
            return;
        setSelection([key]);
        anchorKey = key;
        if (DesktopLayout.singleClick)
            openKeys([key]);
    }

    function tileDoubleClicked(key: string, mouse: var): void {
        if (DesktopLayout.singleClick || (mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))
            return;
        openKeys([key]);
    }

    function tileContextMenu(key: string, x: real, y: real): void {
        const p = root.viewItem.mapFromItem(tiles[key] ?? root.viewItem, x, y);
        DesktopLayout.openIconContextMenu(screenData.name, p.x, p.y, selectedKeys(), openGroupId);
    }

    function memberContextMenu(groupId: string, name: string, x: real, y: real): void {
        DesktopLayout.openIconContextMenu(screenData.name, x, y, [DesktopLayout.fileKey(name)], groupId);
    }

    function openKeys(keys: var): void {
        if (widgetEditMode)
            return;
        let launched = false;
        for (const key of keys) {
            if (isWidgetKey(key))
                continue;
            if (isGroupKey(key)) {
                if (keys.length === 1)
                    openGroup(nameOf(key));
                continue;
            }
            const e = entryOf(key);
            if (e) {
                e.launch();
                launched = true;
            }
        }
        if (launched && openGroupId !== "")
            closeGroup();
    }

    function openGroup(id: string): void {
        if (!DesktopLayout.groups[id])
            return;
        const tile = tiles[DesktopLayout.groupKey(id)];
        groupPopup.anchorRect = tile ? tile.mapToItem(root.viewItem, 0, 0, tile.width, tile.height) : Qt.rect(root.viewItem.width / 2, root.viewItem.height / 2, 0, 0);
        openGroupId = id;
        selection = {};
        focusKey = "";
        anchorKey = "";
    }

    function closeGroup(): void {
        if (openGroupId === "")
            return;
        if (renameActive)
            renamingDelegate.commitRename();
        const key = DesktopLayout.groupKey(openGroupId);
        openGroupId = "";
        setSelection(DesktopLayout.groups[nameOf(key)] ? [key] : []);
        focusKey = isSelected(key) ? key : "";
        anchorKey = focusKey;
    }

    function defaultGroupName(entries: var): string {
        let common = "";
        for (const e of entries) {
            const cat = e.isDesktopFile ? Categories.categoryForApp({ categories: e.categories }) : "other";
            if (cat === "other" || (common !== "" && cat !== common))
                return qsTr("Group");
            common = cat;
        }
        return Categories.definitions.find(d => d.id === common)?.name ?? qsTr("Group");
    }

    function groupable(keys: var): bool {
        if (keys.length < 2)
            return false;
        for (const key of keys)
            if (!isGroupKey(key) && entryOf(key)?.fileIsDir !== false)
                return false;
        return true;
    }

    function makeGroup(keys: var, cell: var, intoGroup: string): void {
        const result = Groups.merge({
            groups: DesktopLayout.groups,
            positions: DesktopLayout.positions,
            keys: keys,
            cell: cell,
            intoGroup: intoGroup,
            screenName: screenData.name,
            newId: () => DesktopLayout.newGroupId(),
            defaultName: names => defaultGroupName(names.map(n => files[n]).filter(e => !!e))
        });
        DesktopLayout.setGroups(result.groups);
        DesktopLayout.setPositions(result.positions);
        setSelection([result.key]);
        focusKey = result.key;
        anchorKey = result.key;
        Qt.callLater(syncEntries);
    }

    function groupSelection(): void {
        const keys = selectedKeys();
        if (openGroupId !== "" || !groupable(keys))
            return;
        const first = Engine.orderedKeys(contextPositions(), rows).find(k => keys.indexOf(k) !== -1);
        makeGroup(keys, DesktopLayout.positions[first], "");
    }

    function ungroup(id: string): void {
        const result = Groups.dissolve({
            groups: DesktopLayout.groups,
            positions: DesktopLayout.positions,
            id: id,
            cols: cols,
            rows: rows,
            spans: spans,
            screenName: screenData.name
        });
        if (!result)
            return;
        if (openGroupId === id)
            openGroupId = "";
        DesktopLayout.setGroups(result.groups);
        DesktopLayout.setPositions(DesktopLayout.autoArrange ? Object.assign(result.positions, arranged(contextPositionsTopLevel(), [])) : result.positions);
        Qt.callLater(() => {
            syncEntries();
            setSelection(result.keys);
        });
    }

    function removeFromGroup(id: string, names: var, cell: var): void {
        const result = Groups.eject({
            groups: DesktopLayout.groups,
            positions: DesktopLayout.positions,
            id: id,
            names: names,
            cell: cell,
            cols: cols,
            rows: rows,
            spans: spans,
            screenName: screenData.name
        });
        if (!result)
            return;
        if (result.dissolved && openGroupId === id)
            openGroupId = "";
        DesktopLayout.setGroups(result.groups);
        DesktopLayout.setPositions(DesktopLayout.autoArrange ? Object.assign(result.positions, arranged(contextPositionsTopLevel(), [])) : result.positions);
        Qt.callLater(syncEntries);
    }

    function renameGroup(id: string, name: string): void {
        const groups = Groups.rename(DesktopLayout.groups, id, name);
        if (groups)
            DesktopLayout.setGroups(groups);
    }

    function reorderGroup(id: string, names: var, index: int): void {
        const groups = Groups.reorder(DesktopLayout.groups, id, names, index);
        if (groups)
            DesktopLayout.setGroups(groups);
    }

    // Spans with one key changed, for resize previews and commits.
    function spansWith(key: string, w: int, h: int): var {
        const out = Object.assign({}, spans);
        if (w === 1 && h === 1 && isGroupKey(key))
            delete out[key];
        else
            out[key] = { w, h };
        return out;
    }

    function resizePlan(key: string, w: int, h: int, origin: var): var {
        const current = contextPositionsTopLevel();
        const s = spansWith(key, w, h);
        if (DesktopLayout.autoArrange)
            return Engine.compact(Engine.orderedKeys(current, rows), rows, s);
        return Engine.planMove(current, [key], key, origin ?? current[key], cols, rows, s, lockedKeys());
    }

    function isKeyLocked(key: string): bool {
        return isWidgetKey(key) && DesktopLayout.isWidgetLocked(nameOf(key));
    }

    function lockedKeys(): var {
        const out = [];
        for (const key of topLevelKeys()) {
            if (isKeyLocked(key))
                out.push(key);
        }
        return out;
    }

    function snapOutOf(place: var, movingSpan: var, occupiedKeys: var, positionMap: var): var {
        if (!occupiedKeys || occupiedKeys.length === 0)
            return place;
        const occ = {};
        for (const key of occupiedKeys) {
            const p = positionMap[key];
            if (p)
                Engine.markRect(occ, p, spanOf(key), key);
        }
        const s = movingSpan ?? { w: 1, h: 1 };
        if (Engine.rectFree(occ, place, s))
            return place;
        return Engine.nearestFree(occ, place.col, place.row, cols, rows, s);
    }

    function snapOutOfLocked(place: var, movingSpan: var): var {
        return snapOutOf(place, movingSpan, lockedKeys(), contextPositionsTopLevel());
    }

    function previewResize(key: string, w: int, h: int, origin: var): void {
        if (isKeyLocked(key))
            return;
        if (!DesktopLayout.positions[key])
            return;
        const span = previewSpans?.[key];
        if (span && span.w === w && span.h === h) {
            const sameOrigin = origin === undefined || (previewOrigin !== null && previewOrigin.col === origin.col && previewOrigin.row === origin.row);
            if (sameOrigin)
                return;
        }
        const next = resizePlan(key, w, h, origin);
        previewSpans = spansWith(key, w, h);
        previewOrigin = origin ?? null;
        previewPositions = Object.assign({}, DesktopLayout.positions, next);
    }

    function endResizePreview(): void {
        previewSpans = null;
        previewOrigin = null;
        previewPositions = null;
    }

    function resizeItem(key: string, w: int, h: int, origin: var): void {
        endResizePreview();
        if (isKeyLocked(key))
            return;
        const pos = DesktopLayout.positions[key];
        if (!pos)
            return;
        const next = Object.assign({}, DesktopLayout.positions, resizePlan(key, w, h, origin));
        if (isGroupKey(key)) {
            const id = nameOf(key);
            const groups = Object.assign({}, DesktopLayout.groups);
            if (!groups[id])
                return;
            groups[id] = Object.assign({}, groups[id], { size: { w, h } });
            DesktopLayout.setGroups(groups);
        } else if (isWidgetKey(key)) {
            const id = nameOf(key);
            const widgets = Object.assign({}, DesktopLayout.widgets);
            if (!widgets[id])
                return;
            widgets[id] = Object.assign({}, widgets[id], { size: { w, h } });
            DesktopLayout.setWidgets(widgets);
        }
        DesktopLayout.setPositions(next);
        Qt.callLater(syncEntries);
    }

    function placeWidgets(specs: var, from: var): var {
        if (!specs || specs.length === 0)
            return [];
        const cells = Engine.placeSpecs(contextPositionsTopLevel(), from, specs, cols, rows, spans);
        const widgets = Object.assign({}, DesktopLayout.widgets);
        const positions = Object.assign({}, DesktopLayout.positions);
        const placed = {};
        const keys = [];
        for (let i = 0; i < specs.length; i++) {
            let id;
            do
                id = DesktopLayout.newGroupId();
            while (id in widgets);
            const key = DesktopLayout.widgetKey(id);
            widgets[id] = {
                type: specs[i].type,
                size: { w: cells[i].w, h: cells[i].h },
                config: Object.assign({}, specs[i].config ?? {})
            };
            placed[key] = { col: cells[i].col, row: cells[i].row, screen: screenData.name };
            positions[key] = placed[key];
            keys.push(key);
        }
        DesktopLayout.setWidgets(widgets);
        let next = positions;
        if (DesktopLayout.autoArrange) {
            next = arranged(Object.assign(contextPositionsTopLevel(), placed), []);
            for (const key in next)
                next[key] = Object.assign({}, next[key], { screen: screenData.name });
            next = Object.assign(positions, next);
        }
        DesktopLayout.setPositions(next);
        Qt.callLater(() => {
            syncEntries();
            setSelection(keys);
        });
        return keys;
    }

    function addWidget(type: string, cell: var): void {
        const info = widgetCatalog.infoForGrid(type, cols, rows);
        if (!info.type)
            return;
        placeWidgets([
            {
                type: type,
                w: info.size.w,
                h: info.size.h
            }
        ], cell);
    }

    function requestWidgetGallery(): void {
        DesktopLayout.addWidgetRequested(screenData.name, gridX + cols * cellWidth / 2, gridY + rows * cellHeight / 2);
    }

    function openWidgetSettings(key: string): void {
        if (!isWidgetKey(key))
            return;
        const tile = tiles[key];
        const rect = tile ? { x: gridX + tile.x, y: gridY + tile.y, width: tile.width, height: tile.height } : { x: gridX, y: gridY, width: 0, height: 0 };
        DesktopLayout.widgetSettingsRequested(screenData.name, rect, nameOf(key));
    }

    function removeWidgets(keys: var): void {
        const widgets = Object.assign({}, DesktopLayout.widgets);
        const positions = Object.assign({}, DesktopLayout.positions);
        let changed = false;
        for (const key of keys) {
            if (!isWidgetKey(key) || !widgets[nameOf(key)])
                continue;
            delete widgets[nameOf(key)];
            delete positions[key];
            changed = true;
        }
        if (!changed)
            return;
        DesktopLayout.setWidgets(widgets);
        DesktopLayout.setPositions(positions);
        Qt.callLater(syncEntries);
    }

    function editModeKey(event: var, ctrl: bool): bool {
        if (!widgetEditMode)
            return false;
        if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
            removeWidgets(selectedKeys().filter(isWidgetKey));
        } else if (event.key === Qt.Key_Escape) {
            if (openGroupId !== "")
                closeGroup();
            else
                WidgetEditor.close();
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            const picked = selectedKeys().filter(isWidgetKey);
            if (picked.length === 1)
                openWidgetSettings(picked[0]);
            else
                return false;
        } else if (ctrl && event.key === Qt.Key_A) {
            setSelection(Engine.orderedKeys(contextPositions(), rows).filter(isWidgetKey));
        } else if (ctrl && event.key === Qt.Key_C) {
            copyWidgets(selectedKeys());
        } else if (ctrl && event.key === Qt.Key_V) {
            pasteWidgets();
        } else {
            return false;
        }
        return true;
    }

    function copyWidgets(keys: var): void {
        const specs = [];
        for (const key of keys) {
            const widget = widgetOf(key);
            if (!widget)
                continue;
            specs.push({
                type: widget.type,
                size: { w: widget.size?.w ?? 1, h: widget.size?.h ?? 1 },
                config: Object.assign({}, widget.config ?? {})
            });
        }
        WidgetEditor.clipboard = specs;
    }

    function pasteWidgets(): void {
        const specs = WidgetEditor.clipboard;
        if (specs.length === 0)
            return;
        const anchor = selectedKeys().map(key => DesktopLayout.positions[key]).find(pos => !!pos);
        placeWidgets(specs, anchor ? { col: anchor.col + 1, row: anchor.row } : null);
    }

    function startRename(key: string): void {
        const tile = tiles[key];
        if (!tile)
            return;
        if (renameActive && renamingDelegate !== tile)
            renamingDelegate.commitRename();
        if (isWidgetKey(key))
            return;
        renamingDelegate = tile;
        if (isGroupKey(key)) {
            tile.startRename(labelOf(key), 0);
            return;
        }
        const e = entryOf(key);
        if (!e)
            return;
        // Otherwise preselect the base name so typing keeps the extension.
        const dot = e.fileName.lastIndexOf(".");
        tile.startRename(e.isDesktopFile ? e.displayName : e.fileName, !e.isDesktopFile && !e.fileIsDir && dot > 0 ? dot : 0);
    }

    function finishRename(tile: Item): void {
        if (renamingDelegate === tile)
            renamingDelegate = null;
    }

    function applyRename(key: string, text: string): void {
        if (isGroupKey(key)) {
            renameGroup(nameOf(key), text);
            return;
        }
        const e = entryOf(key);
        const trimmed = text.trim();
        if (!e || trimmed.length === 0)
            return;
        if (e.isDesktopFile) {
            if (trimmed !== e.displayName) {
                if (CUtils.setDesktopEntryKey(e.path, e.desktopNameKey, trimmed))
                    e.reloadDesktopFile();
                else
                    Toaster.toast(qsTr("Rename failed"), qsTr("Could not save desktop entry"), "error", Toast.Error);
            }
            return;
        }
        if (trimmed === e.fileName || trimmed === "." || trimmed === ".." || trimmed.includes("/"))
            return;
        const renames = Object.assign({}, pendingRenames);
        renames[e.fileName] = trimmed;
        pendingRenames = renames;
        runFileOp(["kioclient", "move", e.url, "file://" + desktopDir + "/" + encodeURIComponent(trimmed)], qsTr("Rename failed"), null);
    }

    function runFileOp(command: var, failTitle: string, done: var): void {
        fileOpQueue = fileOpQueue.concat([{ command, failTitle, done }]);
        if (!fileOpProc.running)
            nextFileOp();
    }

    function nextFileOp(): void {
        if (fileOpQueue.length === 0)
            return;
        const op = fileOpQueue[0];
        fileOpQueue = fileOpQueue.slice(1);
        fileOpProc.current = op;
        fileOpProc.command = op.command;
        fileOpProc.running = true;
    }

    function trashKeys(keys: var): void {
        const urls = entriesFor(keys).map(e => e.url);
        if (urls.length > 0)
            runFileOp(["kioclient", "move", ...urls, "trash:/"], qsTr("File operation failed"), null);
    }

    function transfer(urls: var, dest: string, action: string, cell: var): void {
        const sources = urls.filter(u => {
            if (action !== "move")
                return true;
            const local = decodeURIComponent(u.replace(/^file:\/\//, ""));
            return local.substring(0, local.lastIndexOf("/")) !== dest;
        });
        if (sources.length === 0)
            return;
        if (cell && dest === desktopDir) {
            const placements = Object.assign({}, pendingPlacements);
            for (let i = 0; i < sources.length; i++) {
                const name = decodeURIComponent(sources[i].replace(/\/+$/, "").split("/").pop());
                placements[name] = cell;
            }
            pendingPlacements = placements;
        }
        if (action === "link") {
            const local = sources.filter(u => u.startsWith("file://")).map(u => decodeURIComponent(u.substring(7)));
            if (local.length > 0)
                runFileOp(["ln", "-s", "--", ...local, dest + "/"], qsTr("File operation failed"), null);
            return;
        }
        // Interactive so that name clashes bring up KIO's usual rename dialog.
        runFileOp(["kioclient", "--interactive", action === "copy" ? "copy" : "move", ...sources, "file://" + dest + "/"], qsTr("File operation failed"), null);
    }

    function copyKeys(keys: var, cut: bool): void {
        copyUrls(entriesFor(keys).map(e => e.url), cut);
    }

    function copyUrls(urls: var, cut: bool): void {
        if (urls.length === 0)
            return;
        cutUris = cut ? urls : [];
        Quickshell.execDetached(["wl-copy", "--type", "text/uri-list", urls.join("\r\n") + "\r\n"]);
    }

    function createNew(template: var, x: real, y: real): void {
        if (!template)
            return;
        const dot = template.kind === "folder" ? -1 : template.name.lastIndexOf(".");
        const base = dot > 0 ? template.name.substring(0, dot) : template.name;
        const ext = dot > 0 ? template.name.substring(dot) : "";
        let name = template.name;
        for (let i = 2; files[name]; i++)
            name = base + " " + i + ext;
        const placements = Object.assign({}, pendingPlacements);
        placements[name] = cellAt(x, y);
        pendingPlacements = placements;
        pendingNewName = name;
        const path = desktopDir + "/" + name;
        const cmd = template.kind === "folder"
            ? ["mkdir", "--", path]
            : template.source
                ? ["cp", "--no-clobber", "--", template.source, path]
                : ["sh", "-c", "set -C; : > \"$1\"", "sh", path];
        const failTitle = template.kind === "folder" ? qsTr("Could not create the folder") : qsTr("Could not create the file");
        runFileOp(cmd, failTitle, exitCode => {
            if (exitCode === 0)
                return;
            if (pendingNewName === name)
                pendingNewName = "";
            if (pendingPlacements[name]) {
                const next = Object.assign({}, pendingPlacements);
                delete next[name];
                pendingPlacements = next;
            }
        });
    }

    function paste(cell: var): void {
        pasteProc.cell = cell;
        pasteProc.running = true;
    }

    function prepareDragImage(key: string): void {
        dragImageReady = false;
        dragImageKey = key;
        pendingDragKey = "";
        let source = tiles[key];
        if (!isBigKey(key)) {
            dragPreview.key = key;
            dragPreview.count = Math.max(1, entriesFor(selectedKeys()).length);
            source = dragPreview;
        }
        if (!source) {
            dragImageKey = "";
            return;
        }
        source.grabToImage(result => {
            if (dragImageKey !== key)
                return;
            dragImageProbe.source = result.url;
            dragSource.Drag.imageSource = result.url;
            dragImageReady = true;
            if (pendingDragKey === key) {
                pendingDragKey = "";
                beginDrag(key);
            }
        });
    }

    function beginDrag(key: string): void {
        if (renameActive || isKeyLocked(key))
            return;
        if (!dragImageReady && dragImageKey === key) {
            pendingDragKey = key;
            return;
        }
        const keys = (isSelected(key) ? selectedKeys() : [key]).filter(k => !isKeyLocked(k));
        if (keys.length === 0)
            return;
        let hotSpot = pressPoint;
        if (isBigKey(key)) {
            const tile = tiles[key];
            if (tile && tile.card) {
                hotSpot = Qt.point(
                    pressPoint.x - tile.card.anchors.leftMargin,
                    pressPoint.y - tile.card.anchors.topMargin
                );
            }
        } else {
            hotSpot = Qt.point(dragPreview.width / 2, Tokens.padding.small + iconSize / 2);
        }
        startDrag(keys, key, openGroupId, hotSpot);
    }

    function beginMemberDrag(groupId: string, name: string, item: Item, x: real, y: real): void {
        if (renameActive)
            return;
        const key = DesktopLayout.fileKey(name);
        setSelection([]);
        dragImageReady = false;
        dragImageKey = key;
        item.grabToImage(result => {
            if (dragImageKey !== key)
                return;
            dragSource.Drag.imageSource = result.url;
            dragImageReady = true;
            startDrag([key], key, groupId, Qt.point(x, y));
        });
    }

    function beginFileDrag(urls: var, item: Item, x: real, y: real): void {
        if (renameActive || urls.length === 0)
            return;
        dragImageKey = "";
        item.grabToImage(result => {
            dragKeys = [];
            dragGroup = "";
            dragAnchor = "";
            dragSource.Drag.mimeData = { "text/uri-list": urls.join("\r\n") + "\r\n" };
            dragSource.Drag.imageSource = result.url;
            dragSource.Drag.hotSpot = Qt.point(x, y);
            dragSource.Drag.active = true;
        });
    }

    function startDrag(keys: var, anchor: string, fromGroup: string, hotSpot: point): void {
        const urls = entriesFor(keys).map(e => e.url);
        if (urls.length === 0 && !keys.some(isWidgetKey))
            return;
        dragKeys = keys;
        dragGroup = fromGroup;
        dragAnchor = anchor;
        dragHotSpot = hotSpot;
        // Widgets have nothing to hand to other apps; the private type keeps
        // the drag alive for moving them around the desktop.
        const mime = { "application/x-caelestia-desktop-items": keys.join("\n") };
        if (urls.length > 0)
            mime["text/uri-list"] = urls.join("\r\n") + "\r\n";
        dragSource.Drag.mimeData = mime;
        dragSource.Drag.hotSpot = hotSpot;
        DesktopDrag.start(keys, fromGroup, anchor, hotSpot, screenData.name);
        if (!dragImageReady || dragImageKey !== anchor)
            dragSource.Drag.imageSource = "";
        dragSource.Drag.active = true;
    }

    function endDrag(): void {
        dragSource.Drag.active = false;
        Qt.callLater(() => DesktopDrag.finish());
        dragKeys = [];
        dragGroup = "";
        dragAnchor = "";
        clearDropPreview();
    }

    function clearDropPreview(): void {
        previewPlanKey = "";
        previewPositions = null;
        dropCells = [];
        mergeKey = "";
    }

    function cellAt(x: real, y: real): var {
        return {
            col: Math.max(0, Math.min(cols - 1, Math.floor((x - gridX) / cellWidth))),
            row: Math.max(0, Math.min(rows - 1, Math.floor((y - gridY) / cellHeight)))
        };
    }

    function isInternal(drag: var): bool {
        if (drag.source === dragSource)
            return dragKeys.length > 0;
        return DesktopDrag.active && DesktopDrag.screen !== screenData.name;
    }

    function adoptForeignDrag(drag: var): void {
        if (drag.source === dragSource || !DesktopDrag.active || DesktopDrag.screen === screenData.name)
            return;
        dragKeys = DesktopDrag.keys;
        dragGroup = DesktopDrag.group;
        dragAnchor = DesktopDrag.anchor;
        dragHotSpot = DesktopDrag.hotSpot;
        foreignDrag = true;
    }

    function resetForeignDrag(): void {
        if (!foreignDrag)
            return;
        foreignDrag = false;
        dragKeys = [];
        dragGroup = "";
        dragAnchor = "";
    }

    // Only this screen's items and the dragged ones take part in a cross-screen
    // drop: the items left behind must not block the landing spot or be moved.
    function dropBase(keys: var): var {
        if (!foreignDrag)
            return contextPositionsTopLevel();
        const owned = {};
        for (const key in DesktopLayout.positions)
            owned[key] = belongsToThisScreen(DesktopLayout.positions[key]);
        return Engine.screenBase(DesktopLayout.positions, keys, owned);
    }

    function dropPlan(x: real, y: real, internal: bool): var {
        const gx = x - gridX;
        const gy = y - gridY;
        const cell = {
            col: Math.max(0, Math.min(cols - 1, Math.floor(gx / cellWidth))),
            row: Math.max(0, Math.min(rows - 1, Math.floor(gy / cellHeight)))
        };
        const moving = internal && dragGroup === "" ? dragKeys : [];
        const target = cellOccupant(cell.col, cell.row, moving);
        const place = moving.length > 0 && isBigKey(dragAnchor) ? {
            col: Math.max(0, Math.min(cols - 1, Math.round((gx - dragHotSpot.x) / cellWidth))),
            row: Math.max(0, Math.min(rows - 1, Math.round((gy - dragHotSpot.y) / cellHeight)))
        } : cell;
        const plan = { cell, place, target, mode: "place", dest: "" };
        if (target === "")
            return plan;
        const draggingFiles = !internal || dragKeys.every(k => isGroupKey(k) ? dragGroup === "" : entryOf(k)?.fileIsDir === false);

        if (isBigKey(target)) {
            if (isGroupKey(target)) {
                if (internal && dragGroup === nameOf(target))
                    plan.mode = "none";
                else if (internal && draggingFiles)
                    plan.mode = "join";
            } else if (widgetOf(target)?.type === "folder" && (!internal || dragKeys.every(k => !isWidgetKey(k)))) {
                plan.mode = "folder";
                plan.dest = widgetCatalog.configFor("folder", widgetOf(target).config).path ?? "";
            }
            return plan;
        }

        const tile = tiles[target];
        if (!tile || !tile.overIcon(gx - cell.col * cellWidth, gy - cell.row * cellHeight))
            return plan;
        const targetEntry = entryOf(target);
        if (targetEntry?.fileIsDir) {
            plan.mode = "folder";
            plan.dest = targetEntry.path;
        } else if (internal) {
            const targetIsDraggedGroup = isGroupKey(target) && dragGroup === nameOf(target);
            if (draggingFiles && !targetIsDraggedGroup && (isGroupKey(target) || targetEntry))
                plan.mode = isGroupKey(target) ? "join" : "merge";
        } else if (targetEntry?.isDesktopFile) {
            plan.mode = "openWith";
        }
        return plan;
    }

    function updateDropPreview(x: real, y: real, internal: bool): void {
        const plan = dropPlan(x, y, internal);
        const planKey = [internal, plan.mode, plan.target, plan.cell.col, plan.cell.row, plan.place.col, plan.place.row].join(",");
        if (planKey === previewPlanKey)
            return;
        previewPlanKey = planKey;
        mergeKey = plan.mode === "place" || plan.mode === "none" ? "" : plan.target;
        if (plan.mode !== "place") {
            previewPositions = null;
            dropCells = [];
            return;
        }
        if (!internal) {
            dropCells = [{ col: plan.cell.col, row: plan.cell.row, w: 1, h: 1 }];
            previewPositions = null;
            return;
        }
        let moving = dragKeys;
        let anchor = dragAnchor;
        if (dragGroup !== "") {
            moving = dragKeys.filter(k => !isGroupKey(k));
            anchor = moving.indexOf(dragAnchor) !== -1 ? dragAnchor : moving[0];
        }
        const base = dropBase(moving);
        if (dragGroup !== "")
            moving.forEach((k, i) => base[k] = { col: plan.cell.col, row: plan.cell.row + i });
        // Widgets are placed by hand: auto arrangement must not re-pack them into
        // the first free cells next to the icons.
        const widgetMove = moving.some(k => isWidgetKey(k));
        let safePlace;
        let immovable;
        if (widgetMove && DesktopLayout.autoArrange) {
            const locked = lockedKeys();
            const iconKeys = Object.keys(base).filter(k => !isWidgetKey(k));
            // Avoid both locked widgets AND icon cells; exclude self from avoid list.
            const avoidKeys = locked.filter(k => !moving.includes(k)).concat(iconKeys);
            safePlace = snapOutOf(plan.place, spanOf(dragAnchor), avoidKeys, base);
            immovable = locked.concat(iconKeys);
        } else if (widgetMove) {
            // No autoArrange but still must not land on a locked widget.
            safePlace = snapOutOfLocked(plan.place, spanOf(dragAnchor));
            immovable = lockedKeys();
        } else {
            safePlace = snapOutOfLocked(plan.place, spanOf(dragAnchor));
            immovable = lockedKeys();
        }
        let next;
        if (DesktopLayout.autoArrange && !widgetMove) {
            const iconObstacles = {};
            for (const k of Object.keys(base)) {
                if (isWidgetKey(k))
                    iconObstacles[k] = base[k];
            }
            next = Engine.planInsert(base, moving, safePlace, rows, spans, iconObstacles);
        } else {
            next = Engine.planMove(base, moving, anchor, safePlace, cols, rows, spans, immovable);
        }
        dropCells = moving.map(k => Object.assign({}, next[k], spanOf(k)));
        const shown = Object.assign({}, DesktopLayout.positions, next);
        for (const k of moving)
            if (DesktopLayout.positions[k])
                shown[k] = DesktopLayout.positions[k];
        previewPositions = shown;
    }

    function commitDrop(drop: var): void {
        adoptForeignDrag(drop);
        const internal = isInternal(drop);
        const plan = dropPlan(drop.x, drop.y, internal);
        clearDropPreview();

        if (!internal) {
            const urls = drop.urls.map(u => u.toString());
            drop.accept(Qt.CopyAction);
            if (urls.length === 0)
                return;
            if (plan.mode === "openWith") {
                entryOf(plan.target).launchWith(urls.map(u => u.startsWith("file://") ? decodeURIComponent(u.substring(7)) : u));
            } else {
                const dest = plan.mode === "folder" ? (plan.dest !== "" ? plan.dest : entryOf(plan.target)?.path ?? desktopDir) : desktopDir;
                DesktopLayout.openDropMenu(screenData.name, drop.x, drop.y, urls, dest, plan.mode === "folder" ? null : plan.cell);
            }
            return;
        }

        drop.accept(Qt.MoveAction);
        const keys = dragKeys;
        const fromGroup = dragGroup;
        const current = dropBase(keys);
        if (plan.mode === "none")
            return;
        if (plan.mode === "folder") {
            const copy = drop.proposedAction === Qt.CopyAction;
            if (plan.dest !== "")
                transfer(entriesFor(keys).map(e => e.url), plan.dest, copy ? "copy" : "move", null);
            return;
        }
        if (plan.mode === "merge" || plan.mode === "join") {
            const into = plan.mode === "join" ? nameOf(plan.target) : "";
            const merging = plan.mode === "merge" ? [plan.target].concat(keys) : keys;
            makeGroup(merging, DesktopLayout.positions[plan.target], into);
            return;
        }
        if (fromGroup !== "") {
            removeFromGroup(fromGroup, keys.filter(k => !isGroupKey(k)).map(nameOf), plan.cell);
            return;
        }
        const widgetMove = keys.some(k => isWidgetKey(k));
        // Non-widget drags must not land inside a locked widget's footprint.
        // Widget drags must not land on a locked widget; with autoArrange they
        // also must not displace auto-arranged icons.
        let safePlace;
        let immovable;
        if (widgetMove && DesktopLayout.autoArrange) {
            const locked = lockedKeys();
            const iconKeys = Object.keys(current).filter(k => !isWidgetKey(k));
            const avoidKeys = locked.filter(k => !keys.includes(k)).concat(iconKeys);
            safePlace = snapOutOf(plan.place, spanOf(dragAnchor || keys[0]), avoidKeys, current);
            immovable = locked.concat(iconKeys);
        } else if (widgetMove) {
            safePlace = snapOutOfLocked(plan.place, spanOf(dragAnchor || keys[0]));
            immovable = lockedKeys();
        } else {
            safePlace = snapOutOfLocked(plan.place, spanOf(dragAnchor || keys[0]));
            immovable = lockedKeys();
        }
        let landed;
        if (DesktopLayout.autoArrange && !widgetMove) {
            const iconObstacles = {};
            for (const k of Object.keys(current)) {
                if (isWidgetKey(k))
                    iconObstacles[k] = current[k];
            }
            landed = Engine.planInsert(current, keys, safePlace, rows, spans, iconObstacles);
        } else {
            landed = Engine.planMove(current, keys, dragAnchor || keys[0], safePlace, cols, rows, spans, immovable);
        }
        for (const k of keys) {
            if (landed[k])
                landed[k] = Object.assign({}, landed[k], { screen: screenData.name });
        }
        DesktopLayout.setPositions(Object.assign({}, DesktopLayout.positions, landed));
        if (DesktopLayout.sortKey !== "")
            DesktopLayout.setSortKey("");
    }

    function focusOn(key: string, extend: bool): void {
        if (key === "")
            return;
        keyboardActive = true;
        focusKey = key;
        if (extend) {
            setSelection(rangeTo(key));
        } else {
            setSelection([key]);
            anchorKey = key;
        }
    }

    function handleKey(event: var): void {
        const ctrl = event.modifiers & Qt.ControlModifier;
        const shift = event.modifiers & Qt.ShiftModifier;
        const positions = contextPositions();
        const order = openGroupId !== "" ? groupPopup.order() : Engine.orderedKeys(positions, rows);
        const current = focusKey !== "" && focusKey in positions ? focusKey : "";
        const dirs = {
            [Qt.Key_Left]: "left",
            [Qt.Key_Right]: "right",
            [Qt.Key_Up]: "up",
            [Qt.Key_Down]: "down"
        };
        event.accepted = true;

        if (editModeKey(event, ctrl))
            return;

        if (event.key in dirs) {
            if (current === "")
                focusOn(order[0] ?? "", false);
            else
                focusOn(Engine.navigate(positions, current, dirs[event.key], openGroupId !== "" ? null : spans) ?? current, shift);
        } else if (event.key === Qt.Key_Home) {
            focusOn(order[0] ?? "", shift);
        } else if (event.key === Qt.Key_End) {
            focusOn(order[order.length - 1] ?? "", shift);
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            openKeys(selectedKeys());
        } else if (event.key === Qt.Key_F2) {
            const keys = selectedKeys();
            if (keys.length === 1)
                startRename(keys[0]);
        } else if (event.key === Qt.Key_Delete) {
            const keys = selectedKeys();
            trashKeys(keys);
            removeWidgets(keys.filter(k => isWidgetKey(k) && !(widgetOf(k)?.type === "note" && (widgetOf(k)?.config.text ?? "").length > 0)));
        } else if (event.key === Qt.Key_Escape) {
            if (openGroupId !== "")
                closeGroup();
            else
                clearSelection();
        } else if (ctrl && event.key === Qt.Key_A) {
            setSelection(order);
        } else if (ctrl && event.key === Qt.Key_C) {
            copyKeys(selectedKeys(), false);
        } else if (ctrl && event.key === Qt.Key_X) {
            copyKeys(selectedKeys(), true);
        } else if (ctrl && event.key === Qt.Key_V) {
            paste(null);
        } else if (ctrl && event.key === Qt.Key_G) {
            if (shift)
                selectedKeys().filter(isGroupKey).forEach(k => ungroup(nameOf(k)));
            else
                groupSelection();
        } else if (ctrl && (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal)) {
            DesktopLayout.stepIconSize(1);
        } else if (ctrl && event.key === Qt.Key_Minus) {
            DesktopLayout.stepIconSize(-1);
        } else if (event.key === Qt.Key_Menu || (shift && event.key === Qt.Key_F10)) {
            const key = current || selectedKeys()[0];
            if (key && tiles[key]) {
                if (!isSelected(key))
                    focusOn(key, false);
                tileContextMenu(key, tiles[key].width / 2, tiles[key].height / 2);
            }
        } else if (!ctrl && event.text.length === 1 && event.text.trim().length === 1) {
            typeAhead += event.text.toLowerCase();
            typeAheadTimer.restart();
            const start = Math.max(0, order.indexOf(current));
            const rotated = order.slice(start + (typeAhead.length === 1 ? 1 : 0)).concat(order.slice(0, start + (typeAhead.length === 1 ? 1 : 0)));
            const hit = rotated.find(k => labelOf(k).toLowerCase().startsWith(typeAhead));
            if (hit)
                focusOn(hit, false);
        } else {
            event.accepted = false;
        }
    }

    onIconsEnabledChanged: {
        if (!iconsEnabled) {
            if (openGroupId !== "")
                closeGroup();
            if (renameActive && !isWidgetKey(renamingDelegate.key))
                renamingDelegate.cancelRename();
            clearSelection();
        }
        Qt.callLater(root.syncEntries);
    }

    // The mode is a property, not a command aimed at this screen, so the settling
    // happens here: no group popup over the grid, no half-finished rename, and no
    // selection left over from before that a Delete would act on.
    onWidgetEditModeChanged: {
        if (widgetEditMode) {
            if (openGroupId !== "")
                closeGroup();
            if (renameActive)
                renamingDelegate.commitRename();
            clearSelection();
        }
        endResizePreview();
        clearDropPreview();
    }

    onColsChanged: {
        if (gridReady && isPrimaryScreen)
            DesktopLayout.seedDefaults(cols, rows, screenData.name);
        refitTimer.restart();
    }
    onRowsChanged: {
        if (gridReady && isPrimaryScreen)
            DesktopLayout.seedDefaults(cols, rows, screenData.name);
        refitTimer.restart();
    }
    onFolderReadyChanged: Qt.callLater(syncEntries)
    onGridReadyChanged: {
        if (gridReady && isPrimaryScreen)
            DesktopLayout.seedDefaults(cols, rows, screenData.name);
        Qt.callLater(syncEntries);
    }

    Component.onCompleted: {
        DesktopLayout.registerController(screenData.name, root);
        if (gridReady && isPrimaryScreen)
            DesktopLayout.seedDefaults(cols, rows, screenData.name);
    }
    Component.onDestruction: DesktopLayout.unregisterController(screenData.name)

    Connections {
        function onLoadedChanged(): void {
            Qt.callLater(root.syncEntries);
        }

        function onGroupsChanged(): void {
            Qt.callLater(root.syncEntries);
        }

        function onPositionsChanged(): void {
            if (root.fittedPositions !== null)
                root.refit();
        }

        function onWidgetsChanged(): void {
            Qt.callLater(root.syncEntries);
            if (root.fittedPositions !== null)
                Qt.callLater(root.refit);
        }

        function onScreenAssignmentsChanged(): void {
            Qt.callLater(root.syncEntries);
        }

        function onAutoArrangeChanged(): void {
            if (DesktopLayout.autoArrange) {
                if (!DesktopLayout.loaded || !gridReady)
                    return;
                const current = contextPositionsTopLevel();
                const next = root.arranged(current, []);
                for (const k in next) {
                    if (next[k])
                        next[k] = Object.assign({}, next[k], { screen: root.screenData.name });
                }
                root.fittedPositions = null;
                if (!root.samePositions(next, current))
                    DesktopLayout.setPositions(Object.assign({}, DesktopLayout.positions, next));
            } else {
                root.refit();
            }
        }

        function onPasteRequested(screenName: string, x: real, y: real): void {
            if (screenName !== root.screenData.name)
                return;
            root.paste(root.cellAt(x, y));
        }

        function onArrangeRequested(screenName: string, sortKey: string): void {
            if (screenName === root.screenData.name)
                root.sortBy(sortKey);
        }

        target: DesktopLayout
    }

    Timer {
        id: refitTimer

        interval: 300
        onTriggered: root.refit()
    }

    Timer {
        id: typeAheadTimer

        interval: 900
        onTriggered: root.typeAhead = ""
    }

    Instantiator {
        model: FolderListModel {
            id: folderModel

            folder: "file://" + root.desktopDir
            showDirsFirst: true
            nameFilters: ["*"]
        }
        delegate: FileEntry {}
        onObjectAdded: (index, object) => {
            root.registerFile(object);
            object.fileNameChanged.connect(() => root.registerFile(object));
        }
        onObjectRemoved: (index, object) => root.unregisterFile(object)
    }

    ListModel {
        id: entriesModelStore
    }

    ListModel {
        id: bigModelStore
    }

    Process {
        id: fileOpProc

        property var current: null

        stderr: StdioCollector {
            id: fileOpErr
        }
        onExited: exitCode => {
            const op = current;
            if (exitCode !== 0 && op)
                Toaster.toast(op.failTitle, fileOpErr.text.trim().length > 0 ? fileOpErr.text.trim() : qsTr("%1 could not complete the request").arg(op.command[0]), "error");
            if (op?.done)
                op.done(exitCode);
            current = null;
            root.nextFileOp();
        }
    }

    Process {
        id: pasteProc

        property var cell: null

        command: ["sh", "-c", `types=$(wl-paste --list-types 2>/dev/null) || exit 3
printf '%s\\n' "$types" | grep -qx 'text/uri-list' || exit 3
cut=0
if printf '%s\\n' "$types" | grep -qx 'application/x-kde-cutselection' && [ "$(wl-paste --type application/x-kde-cutselection)" = 1 ]; then cut=1; fi
echo "CUT=$cut"
wl-paste --no-newline --type text/uri-list`]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split(/\r?\n/).map(l => l.trim()).filter(l => l.length > 0 && !l.startsWith("#"));
                if (lines.length === 0 || !lines[0].startsWith("CUT="))
                    return;
                const urls = lines.slice(1);
                const cut = lines[0] === "CUT=1" || (root.cutUris.length > 0 && urls.length === root.cutUris.length && urls.every(u => root.cutUris.indexOf(u) !== -1));
                root.transfer(urls, root.desktopDir, cut ? "move" : "copy", pasteProc.cell);
                if (cut)
                    root.cutUris = [];
            }
        }
    }
}
