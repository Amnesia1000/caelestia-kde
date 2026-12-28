import QtQuick
import Caelestia.Port
import Caelestia.Services as Backend

QtObject {
    readonly property var kwin: Backend.KWinActiveWindowBridge
    readonly property var workspaces: DesktopPort.workspaces
    readonly property var geometry: DesktopPort.minimizeGeometry
    readonly property var edges: Backend.ScreenEdges
}
