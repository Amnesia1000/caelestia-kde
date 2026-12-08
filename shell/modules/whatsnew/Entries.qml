pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

QtObject {
    readonly property string assetDir: "../../assets/whatsnew/"

    readonly property var list: [
        {
            "id": "wallpaper_modes",
            "revision": 98,
            "version": "2.8.0",
            "date": "2026-12-08",
            "icon": "wallpaper",
            "title": qsTr("Per-Screen & Spanned Wallpapers"),
            "settingsPage": "appearance",
            "settingsSubPage": "wallpaperSettings",
            "description": qsTr("Choose shared, spanned across monitors, or independent per-screen wallpapers for multi-display setups. *Only for quickshell engine.")
        },
        {
            "id": "krunner_search",
            "revision": 99,
            "version": "2.8.0",
            "date": "2026-12-08",
            "icon": "search",
            "title": qsTr("KRunner in Launcher Search"),
            "settingsPage": "panels",
            "settingsSubPage": "launcher",
            "description": qsTr("See KRunner results like semantic search, math, conversions, and other actions blended directly into launcher search.")
        },
        {
            "id": "launcher_drag_reorder",
            "revision": 100,
            "version": "2.8.0",
            "date": "2026-12-08",
            "icon": "drag_indicator",
            "title": qsTr("Drag to Reorder Pinned Apps"),
            "description": qsTr("Rearrange your pinned favorite apps in the launcher directly by dragging their tiles into place.")
        },
        {
            "id": "session_media_sleep",
            "revision": 101,
            "version": "2.8.0",
            "date": "2026-12-08",
            "icon": "power_settings_new",
            "title": qsTr("Session Media & Custom Entries"),
            "settingsPage": "services",
            "settingsSubPage": "session",
            "description": qsTr("Customize session entries, add custom commands and media.")
        },
        {
            "id": "lockscreen_transitions",
            "revision": 102,
            "version": "2.8.0",
            "date": "2026-12-08",
            "icon": "lock",
            "title": qsTr("Animated Lock Screen Transitions"),
            "settingsPage": "appearance",
            "settingsSubPage": "lockScreen",
            "description": qsTr("Enjoy smooth lock and unlock animations with each lock screen card animating into place individually.")
        },
        {
            "id": "desktop_visualizers",
            "revision": 103,
            "version": "2.8.0",
            "date": "2026-12-08",
            "icon": "album",
            "title": qsTr("Desktop Music Visualizers"),
            "settingsPage": "desktop",
            "settingsSubPage": "desktopAddons",
            "description": qsTr("Add circular bars, a spinning vinyl record, or music-reactive snowfall directly onto your wallpaper.")
        },
        {
            "id": "clipboard_panel",
            "revision": 104,
            "version": "2.8.0",
            "date": "2026-12-08",
            "icon": "content_paste",
            "title": qsTr("Dedicated Clipboard Panel"),
            "settingsPage": "utilities",
            "settingsSubPage": "clipboard",
            "description": qsTr("Open clipboard history from a dedicated bar popout or Meta+V, with a status pill to keep it at hand.")
        }
    ]

    function mediaSource(entry: var): url {
        if (!entry || !entry.mediaUrl)
            return "";
        if (entry.mediaUrl.startsWith("root:"))
            return Qt.resolvedUrl(`${Quickshell.shellDir}${entry.mediaUrl.slice("root:".length)}`);
        return Qt.resolvedUrl(`${assetDir}${entry.mediaUrl}`);
    }
}
