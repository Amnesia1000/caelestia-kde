pragma ComponentBehavior: Bound

import QtQuick

QtObject {
    readonly property var list: [
        {
            "id": "overview_active_screen",
            "revision": 118,
            "version": "3.0.1",
            "date": "2026-12-29",
            "category": "new",
            "icon": "view_carousel",
            "title": qsTr("Active-Screen Overview"),
            "settingsPage": "desktop",
            "settingsSubPage": "overview",
            "description": qsTr("Open the overview only on the monitor you trigger it from instead of revealing it across every screen.")
        },
        {
            "id": "window_corners_page",
            "revision": 119,
            "version": "3.0.1",
            "date": "2026-12-29",
            "category": "improved",
            "icon": "rounded_corner",
            "title": qsTr("Window Corners Settings"),
            "settingsPage": "appearance",
            "settingsSubPage": "windowCorners",
            "description": qsTr("Tune rounded window corners and outlines directly in Nexus.")
        },
        {
            "id": "dock_open_app_labels",
            "revision": 120,
            "version": "3.0.1",
            "date": "2026-12-29",
            "category": "improved",
            "icon": "dock_to_bottom",
            "title": qsTr("Dock Labels for Open Apps"),
            "settingsPage": "panels",
            "settingsSubPage": "dockPanel",
            "description": qsTr("Show app names only on running dock items and watch their labels expand smoothly as apps launch.")
        },
        {
            "id": "music_snowfall_shader",
            "revision": 121,
            "version": "3.0.1",
            "date": "2026-12-29",
            "category": "improved",
            "icon": "ac_unit",
            "title": qsTr("Smoother Music Snowfall"),
            "settingsPage": "desktop",
            "settingsSubPage": "desktopAddons",
            "description": qsTr("Music Snowfall and Snowfall plugin, both now run on a GPU shader with softer motion driven by bass, wind, and density.")
        },
        {
            "id": "per_monitor_nexus_config",
            "revision": 122,
            "version": "3.0.1",
            "date": "2026-12-29",
            "category": "new",
            "icon": "monitor",
            "title": qsTr("Per-Monitor Settings"),
            "settingsPage": "panels",
            "description": qsTr("Customize the bar, dock, overlays, desktop addons, notifications, and more separately for every display.")
        },
        {
            "id": "liquid_glass_desktop_widgets",
            "revision": 123,
            "version": "3.0.1",
            "date": "2026-12-29",
            "category": "new",
            "icon": "blur_on",
            "title": qsTr("Liquid Glass"),
            "description": qsTr("Desktop widgets now render with a live liquid glass shader effect that refracts your wallpaper.")
        },
        {
            "id": "standalone_recovery_app",
            "revision": 124,
            "version": "3.0.1",
            "date": "2026-12-29",
            "category": "new",
            "featured": true,
            "icon": "health_and_safety",
            "title": qsTr("Caelestia Recovery"),
            "description": qsTr("Launch Caelestia Recovery from your app menu or automatically after a crash to inspect logs and run health checks.")
        },
    ]
}
