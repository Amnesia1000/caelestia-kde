import QtQuick
import "../" as Services

QtObject {
    // The installed list is owned by PluginLoader; this is its read-only projection for plugins.
    readonly property ListModel available: Services.PluginLoader.available
}
