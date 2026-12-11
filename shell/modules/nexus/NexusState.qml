pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Bluetooth

// Where the window is: one page, and a stack of pages opened from it. Neither
// the layout nor the fold belongs here, because there is only one layout.
QtObject {
    property ShellScreen screen
    property bool isWindow
    property bool animatingContainer
    property int currentPageIdx: -1
    property var subPageKeyStack: []
    property bool searchOpen
    property string searchQuery

    property string selectedWallpaperCategory
    property BluetoothDevice selectedBtDevice
    property DesktopEntry selectedApp
    property string selectedOutput
    property int editingVpnIndex: -1
    property string selectedNetworkSsid
    property string selectedNetworkUuid
    property string selectedEthernetInterface
    property bool networkDetailsFromSaved

    property string pendingNetworkSsid: ""

    property string pendingSubPageKey: ""
    property string activeSubPageKey: ""

    signal close
    signal subPageOpened(target: string)
    signal subPageClosed
    signal subPagesCleared
    signal subCategorySelected(target: string)

    function defaultPageForCategory(pageIdx: int): string {
        return PageCompRegistry.defaultPageForCategory(pageIdx);
    }

    function parentSubCategory(pageIdx: int, key: string): string {
        return PageCompRegistry.parentPageFor(pageIdx, key);
    }

    function rootPageFor(pageIdx: int, target: string): string {
        if (PageCompRegistry.isSinglePageCategory(pageIdx))
            return PageCompRegistry.defaultPageForCategory(pageIdx);
        return parentSubCategory(pageIdx, target);
    }

    function selectSubCategory(key: string): void {
        activeSubPageKey = key;
        pendingSubPageKey = "";
        subPageKeyStack.length = 0;
        subCategorySelected(key);
    }

    function openSubPage(target: string): void {
        subPageKeyStack.push(target);
        subPageOpened(target);
    }

    function goToPage(pageIdx: int): void {
        if (pageIdx !== currentPageIdx) {
            currentPageIdx = pageIdx;
            return;
        }
        pendingSubPageKey = "";
        activeSubPageKey = defaultPageForCategory(currentPageIdx);
        subCategorySelected(activeSubPageKey);
        if (subPageKeyStack.length === 0)
            return;
        subPageKeyStack.length = 0;
        subPagesCleared();
    }

    function goToSubPage(pageIdx: int, subPageKey: string): void {
        if (pageIdx !== currentPageIdx) {
            pendingSubPageKey = subPageKey;
            currentPageIdx = pageIdx;
            return;
        }
        goToPage(pageIdx);
        // A single-page category is already showing its only page.
        if (subPageKey !== "" && subPageKey !== defaultPageForCategory(pageIdx))
            openSubPage(subPageKey);
    }

    function closeSubPage(): void {
        subPageClosed();
        subPageKeyStack.pop();
    }

    function openNetworkDetail(ssid: string, uuid: string, fromSaved: bool): void {
        selectedNetworkSsid = ssid;
        selectedNetworkUuid = uuid;
        networkDetailsFromSaved = fromSaved;
        openSubPage("networkDetail");
    }

    Component.onCompleted: {
        if (currentPageIdx < 0) {
            currentPageIdx = 0;
        } else if (activeSubPageKey === "") {
            if (pendingSubPageKey !== "") {
                const target = pendingSubPageKey;
                pendingSubPageKey = "";
                activeSubPageKey = rootPageFor(currentPageIdx, target);
                subPageKeyStack.length = 0;
                if (target !== activeSubPageKey)
                    subPageKeyStack.push(target);
            } else {
                activeSubPageKey = defaultPageForCategory(currentPageIdx);
            }
            subCategorySelected(activeSubPageKey);
        }
    }

    onCurrentPageIdxChanged: {
        if (currentPageIdx < 0)
            return;
        subPageKeyStack.length = 0;
        if (pendingSubPageKey !== "") {
            const target = pendingSubPageKey;
            pendingSubPageKey = "";
            activeSubPageKey = rootPageFor(currentPageIdx, target);
            if (target !== activeSubPageKey)
                subPageKeyStack.push(target);
        } else {
            activeSubPageKey = defaultPageForCategory(currentPageIdx);
        }
        subCategorySelected(activeSubPageKey);
    }
}
