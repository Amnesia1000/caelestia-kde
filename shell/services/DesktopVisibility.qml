pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import Caelestia.Port
import qs.services

Singleton {
    id: root

    function interactive(screenName: string): bool {
        if (ContextMenuStore.editMode || WidgetEditor.active)
            return true;
        const vis = Visibilities.screens.get(screenName);
        if (vis?.overview)
            return true;
        return DesktopLayout.controllerFor(screenName)?.renameActive === true;
    }

    function hiddenByWindows(screenName: string, hideOnAll: bool): bool {
        void DesktopPort.windows.windowList;
        void DesktopPort.workspaces.list;
        void DesktopPort.workspaces.activeId;
        void DesktopPort.workspaces.activeByOutput;
        return DesktopPort.windows.windowHidesDesktopWidgets(screenName ?? "", hideOnAll);
    }

    function widgetsActive(screenName: string): bool {
        const background = GlobalConfig.forScreen(screenName).background;
        if (!background.onlyRunWidgetsWhenVisible)
            return true;
        void DesktopPort.windows.windowList;
        void DesktopPort.workspaces.list;
        void DesktopPort.workspaces.activeId;
        void DesktopPort.workspaces.activeByOutput;
        return root.interactive(screenName) || !DesktopPort.windows.windowHidesDesktopWidgets(screenName, false);
    }
}
