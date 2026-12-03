pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

StyledRect {
    id: root

    property var entries: []
    property var widgetDelegate: null

    readonly property bool isHorizontal: Config.bar.position === "top" || Config.bar.position === "bottom"
    readonly property int barThickness: Math.round(Tokens.sizes.bar.innerWidth * Math.max(0.6, !isNaN(Config.bar.scale) ? Config.bar.scale : 1.0))
    readonly property int padding: Tokens.padding.large

    function widgetAt(barItem: var, x: real, y: real): var {
        const p = layout.mapFromItem(barItem, x, y);
        for (let i = 0; i < widgetItems.count; i++) {
            const child = widgetItems.itemAt(i);
            if (!child || !child.visible)
                continue;
            if (p.x >= child.x && p.x <= child.x + child.width && p.y >= child.y && p.y <= child.y + child.height)
                return child;
        }
        return null;
    }

    visible: widgetItems.count > 0
    implicitWidth: root.isHorizontal ? (widgetItems.count > 0 ? layout.implicitWidth + root.padding * 2 : 0) : root.barThickness
    implicitHeight: root.isHorizontal ? root.barThickness : (widgetItems.count > 0 ? layout.implicitHeight + root.padding * 2 : 0)
    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.full
    clip: true

    GridLayout {
        id: layout

        anchors.centerIn: parent

        columns: root.isHorizontal ? -1 : 1
        rows: root.isHorizontal ? 1 : -1
        flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
        columnSpacing: Tokens.spacing.small
        rowSpacing: Tokens.spacing.small

        Repeater {
            id: widgetItems

            model: root.entries
            delegate: root.widgetDelegate
        }
    }
}

