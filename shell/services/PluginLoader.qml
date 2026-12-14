pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import qs.services.api
import "../modules/nexus/common/PluginManifest.js" as Manifest
import "../modules/nexus/common/PluginCapabilities.js" as Capabilities

Item {
    id: root

    readonly property bool safeMode: Quickshell.env("CAELESTIA_SAFE_MODE") === "1"

    property var discovered: []
    property var plugins: []
    property bool loaded: false

    property var pluginInstances: ({})
    readonly property int loadedCount: Object.keys(pluginInstances).length

    readonly property int enabledCount: root.plugins.filter(plugin => plugin.enabled && (plugin.type === "quickshell" || plugin.type === "kwineffect")).length

    property var _byPath: ({})
    property int _reports: 0

    // One counter per plugin, part of the URL every component is loaded from. QML compiles a
    // URL once and keeps it, so the counter is what makes the next load read the files again.
    property var revisions: ({})

    property Settings pluginSettings: Settings {
        property var disabledPlugins: []
        property var consented: []

        category: "Plugins"
    }

    signal pluginsReloaded()

    function pluginById(idOrName): var {
        for (const plugin of root.plugins) {
            if (plugin.id === idOrName || plugin.name === idOrName)
                return plugin;
        }
        return null;
    }

    function settingsSchemaFor(idOrName): var {
        const plugin = root.pluginById(idOrName);
        return plugin === null ? [] : plugin.settings;
    }

    function capabilitySummaryFor(idOrName): string {
        const plugin = root.pluginById(idOrName);
        return plugin === null ? "" : Capabilities.summary(plugin.capabilities);
    }

    // Consent is remembered against the capabilities it was given for, so a version that asks
    // for more asks again rather than inheriting an answer nobody gave it.
    function consentSignature(plugin): string {
        return plugin.id + "|" + plugin.capabilities.slice().sort().join(",");
    }

    function needsConsent(plugin): bool {
        if (plugin === null || plugin.capabilities.length === 0)
            return false;
        return (root.pluginSettings.consented || []).indexOf(root.consentSignature(plugin)) === -1;
    }

    function consent(plugin): void {
        const signature = root.consentSignature(plugin);
        const consented = (root.pluginSettings.consented || []).slice();
        if (consented.indexOf(signature) === -1)
            consented.push(signature);
        root.pluginSettings.consented = consented;
    }

    function revisionFor(key): int {
        return root.revisions[key] ?? 0;
    }

    function bumpRevision(key): int {
        const next = root.revisionFor(key) + 1;
        root.revisions[key] = next;
        root.revisions = root.revisions;
        return next;
    }

    function _reset(): void {
        root._byPath = ({});
        root._reports = 0;
    }

    function _track(records): void {
        root._reset();
        root.discovered = records;
        if (records.length === 0)
            root.rebuild();
    }

    function _report(record, parsed, failure): void {
        root._reports++;
        const entry = parsed === null ? null : Manifest.normalize(parsed, record.path, record.source, root.pluginSettings.disabledPlugins || []);
        if (entry !== null)
            root._byPath[record.path] = entry;
        else
            console.log("Plugin manifest rejected:", record.path, failure);
        if (root._reports >= root.discovered.length)
            root.rebuild();
    }

    function _syncSurfaces(plugin, enabled): void {
        const key = plugin.id || plugin.name;
        if (key === "")
            return;
        const live = enabled && !root.safeMode;
        const revision = root.revisionFor(key);

        if (live && plugin.barWidgets.length > 0)
            BarWidgetRegistry.register(key, plugin.barWidgets.map(spec => Object.assign({}, spec, {
                componentUrl: Manifest.withRevision(spec.componentUrl, revision),
                popoutUrl: Manifest.withRevision(spec.popoutUrl, revision)
            })));
        else
            BarWidgetRegistry.unregister(key);

        if (live && plugin.backgroundWidgets.length > 0)
            BackgroundWidgetRegistry.register(key, plugin.backgroundWidgets.map(spec => Object.assign({}, spec, {
                componentUrl: Manifest.withRevision(spec.componentUrl, revision)
            })));
        else
            BackgroundWidgetRegistry.unregister(key);

        if (live && plugin.menuItems.length > 0)
            MenuRegistry.register(key, plugin.name, plugin.menuItems.map(item => Object.assign({}, item, {
                componentUrl: Manifest.withRevision(item.componentUrl, revision)
            })), Manifest.may(plugin, "menu"));
        else
            MenuRegistry.unregister(key);
    }

    function loadPlugin(plugin): void {
        if (root.safeMode)
            return;
        const key = plugin.id || plugin.name;
        if (key === "" || root.pluginInstances[key])
            return;
        const url = Manifest.entryUrl(plugin, root.revisionFor(key));
        if (url === "")
            return;

        const component = Qt.createComponent(url);
        const finish = () => {
            if (component.status === Component.Ready) {
                const object = component.createObject(root);
                if (object !== null) {
                    root.pluginInstances[key] = object;
                    root.pluginInstances = root.pluginInstances;
                } else {
                    console.log("Plugin createObject failed:", url);
                }
            } else if (component.status === Component.Error) {
                console.log("Plugin compile error:", url, component.errorString());
            }
        };

        if (component.status === Component.Loading)
            component.statusChanged.connect(finish);
        else
            finish();
    }

    function unloadPlugin(id): void {
        const instance = root.pluginInstances[id];
        if (instance === undefined)
            return;
        instance.destroy();
        delete root.pluginInstances[id];
        root.pluginInstances = root.pluginInstances;
    }

    function rebuild(): void {
        const next = [];
        for (const record of root.discovered) {
            const entry = root._byPath[record.path];
            if (entry !== null && entry !== undefined)
                next.push(entry);
        }
        root.plugins = next;

        for (const key of Object.keys(root.pluginInstances))
            root.unloadPlugin(key);
        BarWidgetRegistry.clear();
        BackgroundWidgetRegistry.clear();
        MenuRegistry.clear();
        CaelestiaApi.plugins.available.clear();

        for (const plugin of root.plugins) {
            root.bumpRevision(plugin.id || plugin.name);
            CaelestiaApi.plugins.available.append(plugin);
            if (plugin.enabled)
                root.loadPlugin(plugin);
            root._syncSurfaces(plugin, plugin.enabled);
        }

        root.loaded = true;
        root.pluginsReloaded();
    }

    function setPluginEnabled(idOrName, enable): void {
        const plugin = root.pluginById(idOrName);
        if (plugin === null)
            return;

        let disabled = (root.pluginSettings.disabledPlugins || []).slice();
        if (enable)
            disabled = disabled.filter(value => value !== plugin.id && value !== plugin.name);
        else if (disabled.indexOf(plugin.id) === -1 && disabled.indexOf(plugin.name) === -1)
            disabled.push(plugin.id);
        root.pluginSettings.disabledPlugins = disabled;

        for (const entry of root.plugins) {
            if (entry.id === plugin.id)
                entry.enabled = enable;
        }
        root.plugins = root.plugins.slice();

        for (let i = 0; i < CaelestiaApi.plugins.available.count; i++) {
            if (CaelestiaApi.plugins.available.get(i).id === plugin.id)
                CaelestiaApi.plugins.available.setProperty(i, "enabled", enable);
        }

        if (enable) {
            root.bumpRevision(plugin.id || plugin.name);
            root.loadPlugin(plugin);
        } else {
            root.unloadPlugin(plugin.id || plugin.name);
        }
        root._syncSurfaces(plugin, enable);
    }

    /// Unloads and loads one plugin at the state it is already in. This is what an edit on
    /// disk needs, and what the Reload action calls.
    function reloadPlugin(idOrName): bool {
        const plugin = root.pluginById(idOrName);
        if (plugin === null || !plugin.enabled || root.safeMode)
            return false;
        const key = plugin.id || plugin.name;
        root.unloadPlugin(key);
        root.bumpRevision(key);
        root.loadPlugin(plugin);
        root._syncSurfaces(plugin, true);
        return true;
    }

    /// A menu entry names a function on the plugin's root item. That is the whole contract:
    /// the entry cannot call anything the plugin did not itself write and expose.
    function invokeMenuItem(pluginId, action): bool {
        const plugin = root.pluginById(pluginId);
        if (plugin === null)
            return false;
        const instance = root.pluginInstances[plugin.id || plugin.name];
        if (instance === undefined || typeof instance[action] !== "function") {
            console.log("PluginLoader:", pluginId, "declares menu action", action, "but its root item has no such function");
            return false;
        }
        instance[action]();
        return true;
    }

    function applySettings(idOrName): void {
        const plugin = root.pluginById(idOrName);
        if (plugin === null)
            return;
        // A disabled plugin is not running, so there is nothing to re-read - and loading it
        // here would start code the person switched off.
        root.reloadPlugin(plugin);
    }

    function removePluginFromAvailable(idOrName): void {
        const plugin = root.pluginById(idOrName);
        const key = plugin === null ? idOrName : plugin.id;
        root.unloadPlugin(key);
        BarWidgetRegistry.unregister(key);
        BackgroundWidgetRegistry.unregister(key);
        MenuRegistry.unregister(key);

        if (plugin !== null)
            root.discovered = root.discovered.filter(record => record.path !== plugin.path);
        root.plugins = root.plugins.filter(entry => entry.id !== key);

        for (let i = CaelestiaApi.plugins.available.count - 1; i >= 0; i--) {
            if (CaelestiaApi.plugins.available.get(i).id === key)
                CaelestiaApi.plugins.available.remove(i);
        }
        root.pluginsReloaded();
    }

    // The store hands over a folder it has just unpacked. Re-reading the discovered list is
    // what installs it, so there is no second way of parsing a manifest. It lands switched
    // off: unpacking a plugin is not the same as agreeing to run it.
    function addPluginToAvailable(id, path, source): void {
        let disabled = (root.pluginSettings.disabledPlugins || []).slice();
        if (disabled.indexOf(id) === -1)
            disabled.push(id);
        root.pluginSettings.disabledPlugins = disabled;

        if (root.discovered.some(record => record.path === path)) {
            root.loadPlugins();
            return;
        }
        root._track(root.discovered.concat([{
            id: id,
            path: path,
            source: source
        }]));
    }

    function loadPlugins(): void {
        if (root.safeMode)
            console.warn("Caelestia safe mode: plugins are not loaded; installed plugins can still be disabled in settings.");
        root.loaded = false;
        root.plugins = [];
        root._reset();
        listProcess.running = true;
    }

    Process {
        id: listProcess

        command: ["bash", Quickshell.shellPath("scripts/list-plugins.sh"), Quickshell.shellPath("modules/plugins")]

        stdout: StdioCollector {
            id: listOut
        }
        stderr: StdioCollector {
            id: listErr
        }

        onExited: code => {
            if (code !== 0) {
                console.log("list-plugins.sh exited with code:", code, listErr.text);
                root._track([]);
                return;
            }
            try {
                root._track(JSON.parse(listOut.text));
            } catch (error) {
                console.log("Error parsing plugin list:", error);
                root._track([]);
            }
        }
    }

    Repeater {
        model: root.discovered

        delegate: FileView {
            id: manifestFile

            required property var modelData

            path: modelData.path + "/metadata.json"
            printErrors: false

            onLoaded: {
                let parsed = null;
                let failure = "";
                try {
                    parsed = JSON.parse(manifestFile.text());
                } catch (error) {
                    failure = "" + error;
                }
                root._report(manifestFile.modelData, parsed, failure);
            }
            onLoadFailed: root._report(manifestFile.modelData, null, "no readable metadata.json")
        }
    }

    IpcHandler {
        function count(): string {
            return root.enabledCount.toString()
        }

        function reload(id: string): string {
            return root.reloadPlugin(id) ? "ok" : "refused"
        }

        target: "plugins"
    }
}