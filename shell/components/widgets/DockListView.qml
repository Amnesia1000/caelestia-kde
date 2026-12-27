pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.components.controls
import qs.services
import "../../services/DockGeometry.js" as DockGeometry

Item {
    id: root

    property string screenName: ""
    property string source: "dockPanel"
    property bool isHorizontal: true
    property real itemSize: 48
    property real iconSize: 32
    property real spacing: 8
    property string position: "bottom"
    property real maxMagnification: 1.0
    property bool recolourIcons: false
    property bool showBadges: true
    property bool activeIndicators: true
    property string indicatorStyle: "pill"
    property string launchingStyle: "circle"
    property string labelMode: "none"
    property bool labelOpenedOnly: true
    property bool previewOnHover: false
    property bool fixedLabelWidth: false
    property int labelWidth: 0
    property int maxLabelWidth: 0
    property int labelSize: 12
    property bool launcherVisible: false
    property bool launcherInGrid: true
    property Component launcherComponent: null
    readonly property real launcherAdvance: root.launcherVisible ? root.itemSize + root.spacing : 0
    readonly property real externalLauncherAdvance: root.launcherInGrid ? 0 : root.launcherAdvance
    property var popouts: null
    property Item pointerArea: null
    property bool pointerActive: false
    property bool scrollActive: false
    property point pointerPosition: Qt.point(0, 0)
    property bool publishEnabled: true
    property real scrollBarMargin: -2

    readonly property bool startupAnimEnabled: Tokens.anim.durations.expressiveDefaultSpatial > 0
    readonly property int startupStagger: Math.round(Tokens.anim.durations.expressiveFastEffects * 0.27)
    property bool startupAnimating: root.startupAnimEnabled
    readonly property bool startupComplete: !root.startupAnimating
    readonly property int itemCount: DockManager.dock(root.screenName, root.source).count + (root.launcherVisible ? 1 : 0)
    readonly property alias flickable: listView
    readonly property alias interactive: listView.interactive
    readonly property real contentSpan: {
        if (root.itemCount <= 0)
            return 0;
        const listSpan = root.isHorizontal ? listView.contentWidth : listView.contentHeight;
        if (listSpan > 0)
            return listSpan + root.externalLauncherAdvance;
        return root.itemCount * root.itemSize + (root.itemCount - 1) * root.spacing;
    }
    readonly property point pointerScene: {
        if (!root.pointerArea)
            return Qt.point(0, 0);
        const p = root.pointerArea.mapToItem(null, root.pointerPosition.x, root.pointerPosition.y);
        return Qt.point(p.x, p.y);
    }
    readonly property point pointerAreaOrigin: {
        if (!root.pointerArea)
            return Qt.point(0, 0);
        const p = root.pointerArea.mapToItem(null, 0, 0);
        return Qt.point(p.x, p.y);
    }
    readonly property bool pointerCrossInside: {
        if (!root.pointerArea)
            return false;
        const p = root.pointerScene;
        const o = root.pointerAreaOrigin;
        return root.isHorizontal
            ? p.y >= o.y && p.y <= o.y + root.pointerArea.height
            : p.x >= o.x && p.x <= o.x + root.pointerArea.width;
    }

    function schedulePublishMinimizeGeometry(): void {
        if (!root.publishEnabled || !DockManager.isShown(root.source) || root.itemCount <= 0)
            return;
        Qt.callLater(root.publishMinimizeGeometry);
    }

    function publishMinimizeGeometry(): void {
        const win = QsWindow.window;
        if (!win || listView.width <= 0 || listView.height <= 0)
            return;
        if (!DockManager.isShown(root.source) || DockManager.dock(root.screenName, root.source).count <= 0)
            return;

        const origin = root.mapToItem(null, 0, 0);
        const advance = root.launcherInGrid ? root.launcherAdvance : 0;
        DockManager.publishMinimizeGeometry(root.screenName, root.source, {
            sourceItem: root,
            isHorizontal: root.isHorizontal,
            originX: root.isHorizontal ? origin.x + advance : origin.x,
            originY: root.isHorizontal ? origin.y : origin.y + advance,
            itemSize: root.itemSize,
            spacing: root.spacing,
            span: root.isHorizontal ? listView.width : listView.height,
            scrolled: root.isHorizontal ? listView.contentX : listView.contentY,
            position: root.position,
            winWidth: win.width,
            winHeight: win.height
        });
    }

    function scrollByWheel(angleDelta: point, pixelDelta: point): void {
        if (DockManager.reordering)
            return;

        const moved = DockGeometry.scrollByWheel(
            listView,
            scrollAnim,
            root.isHorizontal,
            root.contentSpan,
            root.itemSize + root.spacing,
            angleDelta,
            pixelDelta);
        if (moved)
            root.publishMinimizeGeometry();
    }

    function clampScroll(): void {
        DockGeometry.clampScroll(listView, root.isHorizontal, root.contentSpan);
    }

    onVisibleChanged: root.schedulePublishMinimizeGeometry()
    onPublishEnabledChanged: root.schedulePublishMinimizeGeometry()
    onXChanged: root.schedulePublishMinimizeGeometry()
    onYChanged: root.schedulePublishMinimizeGeometry()
    onPositionChanged: root.schedulePublishMinimizeGeometry()
    onItemSizeChanged: root.schedulePublishMinimizeGeometry()
    onSpacingChanged: root.schedulePublishMinimizeGeometry()
    onLauncherVisibleChanged: root.schedulePublishMinimizeGeometry()
    onLauncherInGridChanged: root.schedulePublishMinimizeGeometry()
    onIsHorizontalChanged: scrollAnim.stop()
    Component.onCompleted: root.schedulePublishMinimizeGeometry()

    Connections {
        function onMinimizeGeometriesDirty(screen: string, source: string): void {
            if ((!screen || screen === root.screenName) && (!source || source === root.source))
                root.schedulePublishMinimizeGeometry();
        }

        target: DockManager
    }

    Flickable {
        id: listView

        anchors.fill: parent
        // QQuickGrid adds a trailing spacing slot for Repeater in horizontal mode.
        contentWidth: root.isHorizontal ? Math.max(0, itemsGrid.width - root.spacing) : width
        contentHeight: !root.isHorizontal ? itemsGrid.height : height
        flickableDirection: root.isHorizontal ? Flickable.HorizontalFlick : Flickable.VerticalFlick
        interactive: root.isHorizontal ? contentWidth > width + 1 : contentHeight > height + 1
        clip: false

        onXChanged: root.schedulePublishMinimizeGeometry()
        onYChanged: root.schedulePublishMinimizeGeometry()
        onContentXChanged: root.schedulePublishMinimizeGeometry()
        onContentYChanged: root.schedulePublishMinimizeGeometry()
        onContentWidthChanged: {
            root.clampScroll();
            root.schedulePublishMinimizeGeometry();
        }
        onWidthChanged: {
            root.clampScroll();
            root.schedulePublishMinimizeGeometry();
        }
        onContentHeightChanged: {
            root.clampScroll();
            root.schedulePublishMinimizeGeometry();
        }
        onHeightChanged: {
            root.clampScroll();
            root.schedulePublishMinimizeGeometry();
        }

        Grid {
            id: itemsGrid

            columns: root.isHorizontal ? 9999 : 1
            spacing: root.spacing

            Loader {
                active: root.launcherVisible && root.launcherInGrid
                visible: active
                width: active ? root.itemSize : 0
                height: active ? root.itemSize : 0
                sourceComponent: root.launcherComponent
            }

            Repeater {
                model: DockManager.dock(root.screenName, root.source).model
                delegate: dockDelegate
            }
        }
    }

    NumberAnimation {
        id: scrollAnim

        target: listView
        property: root.isHorizontal ? "contentX" : "contentY"
        duration: Tokens.anim.durations.expressiveFastSpatial
        easing: Tokens.anim.expressiveFastSpatial

        onRunningChanged: {
            if (!running)
                root.publishMinimizeGeometry();
        }
    }

    StyledScrollBar {
        flickable: listView
        orientation: Qt.Horizontal
        size: listView.visibleArea.widthRatio
        position: listView.visibleArea.xPosition
        shouldBeActive: root.scrollActive || listView.moving || scrollAnim.running
        anchors.left: listView.left
        anchors.right: listView.right
        anchors.bottom: listView.bottom
        anchors.bottomMargin: root.scrollBarMargin
        visible: root.isHorizontal && listView.contentWidth > listView.width + 1
    }

    StyledScrollBar {
        flickable: listView
        orientation: Qt.Vertical
        size: listView.visibleArea.heightRatio
        position: listView.visibleArea.yPosition
        shouldBeActive: root.scrollActive || listView.moving || scrollAnim.running
        anchors.top: listView.top
        anchors.bottom: listView.bottom
        anchors.right: listView.right
        anchors.rightMargin: root.scrollBarMargin
        visible: !root.isHorizontal && listView.contentHeight > listView.height + 1
    }

    Timer {
        interval: Math.min(Math.max(0, root.itemCount - 1), 20) * root.startupStagger + Tokens.anim.durations.expressiveDefaultSpatial
        running: root.startupAnimating && root.itemCount > 0
        onTriggered: root.startupAnimating = false
    }

    Component {
        id: dockDelegate

        DockItem {
            id: itemDelegate

            screenName: root.screenName

            itemSize: root.itemSize
            iconSize: root.iconSize
            maxMagnification: root.maxMagnification
            recolourIcons: root.recolourIcons
            showBadges: root.showBadges
            activeIndicators: root.activeIndicators
            indicatorStyle: root.indicatorStyle
            launchingStyle: root.launchingStyle
            position: root.position
            isHorizontal: root.isHorizontal
            sourcePanel: root.source
            popouts: root.popouts
            listView: root.flickable
            labelMode: root.labelMode
            labelOpenedOnly: root.labelOpenedOnly
            previewOnHover: root.previewOnHover
            fixedLabelWidth: root.fixedLabelWidth
            labelWidth: root.labelWidth
            maxLabelWidth: root.maxLabelWidth
            labelSize: root.labelSize
            animateOnLoad: root.startupAnimating
            spacing: root.spacing
            pointerActive: root.pointerActive
            pointerScene: root.pointerScene
            pointerCrossInside: root.pointerCrossInside
        }
    }
}
