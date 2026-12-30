import QtQuick
import Caelestia as Backend
import Caelestia.Port

QtObject {
    readonly property var toast: Backend.Toast
    readonly property var clipboard: Backend.ClipboardManager
    readonly property var emojis: Backend.EmojiDb
    readonly property var shortcuts: DesktopPort.shortcuts
    readonly property var keyboard: DesktopPort.keyboard

    readonly property ListModel topBarLeft: ListModel {}
    readonly property ListModel topBarMiddle: ListModel {}
    readonly property ListModel topBarRight: ListModel {}
    readonly property ListModel launcherWidgets: ListModel {}
}
