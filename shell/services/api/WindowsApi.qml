import QtQuick
import Caelestia.Port
import Caelestia.Services as Backend

QtObject {
    readonly property var kwin: Backend.KWinActiveWindowBridge
    readonly property var workspaces: DesktopPort.workspaces
    readonly property var geometry: QtObject {
        function setGeometry(anchor, address, x, y, width, height) {
            DesktopPort.windows.setMinimizeGeometry(anchor, address, x, y, width, height);
        }

        function clearGeometry(anchor, address) {
            DesktopPort.windows.clearMinimizeGeometry(anchor, address);
        }
    }
    readonly property var edges: Backend.ScreenEdges
}
