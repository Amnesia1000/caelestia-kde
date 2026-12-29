.pragma library

// The collection rules for the installed plugin list that PluginLoader owns: the key a plugin
// answers to, the row the plugin-facing list shows for it, and the edits that replace or drop a
// record. Every function returns a new list and leaves its input alone.

// The key the rest of the loader uses for a plugin: its id when it declares one, its name
// otherwise.
function keyOf(plugin) {
    return plugin ? (plugin.id || plugin.name) : "";
}

function settingRows(settings) {
    var out = [];
    var list = settings || [];
    for (var i = 0; i < list.length; i++) {
        var copy = Object.assign({}, list[i]);
        // A ListModel cannot carry an arbitrary value without warning, so the plugin-facing row
        // drops the default the record keeps.
        delete copy.defaultValue;
        out.push(copy);
    }
    return out;
}

// One row per plugin for the plugin-facing ListModel: a copy of the record whose settings have
// their defaultValue dropped.
function availableRows(plugins) {
    var rows = [];
    var list = plugins || [];
    for (var i = 0; i < list.length; i++) {
        var row = Object.assign({}, list[i]);
        row.settings = settingRows(list[i].settings);
        rows.push(row);
    }
    return rows;
}

// Switching one plugin on or off replaces its record; every other record stays as it was.
function withEnabled(plugins, key, enabled) {
    var list = plugins || [];
    var out = [];
    for (var i = 0; i < list.length; i++) {
        var plugin = list[i];
        out.push(keyOf(plugin) === key ? Object.assign({}, plugin, { enabled: enabled }) : plugin);
    }
    return out;
}

// Removing one plugin drops its record; every other record stays as it was.
function without(plugins, key) {
    var list = plugins || [];
    var out = [];
    for (var i = 0; i < list.length; i++) {
        if (keyOf(list[i]) !== key)
            out.push(list[i]);
    }
    return out;
}
