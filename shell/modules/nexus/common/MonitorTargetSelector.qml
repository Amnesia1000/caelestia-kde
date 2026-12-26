pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

StyledRect {
    id: root

    property string targetScreen: ""
    property var configNode: null
    property var extraNodes: []

    readonly property var _allNodes: {
        const list = [];
        if (root.configNode)
            list.push(root.configNode);
        for (let i = 0; i < (root.extraNodes?.length ?? 0); i++) {
            if (root.extraNodes[i])
                list.push(root.extraNodes[i]);
        }
        return list;
    }
    readonly property bool hasOverrides: {
        if (root.targetScreen.length === 0)
            return false;
        for (let i = 0; i < root._allNodes.length; i++) {
            const node = root._allNodes[i];
            if (node.overrides && node.overrides.length > 0)
                return true;
        }
        return false;
    }
    readonly property bool anyScreenHasOverrides: {
        if (Screens.screens.length !== 1 || root.targetScreen.length > 0)
            return false;
        return root._screenHasOverrides(Screens.screens[0].name);
    }

    function _nodeAtPath(screenRoot: var, nodePath: string): var {
        if (!screenRoot || !nodePath)
            return screenRoot;
        const parts = nodePath.split(".");
        let cur = screenRoot;
        for (let i = 0; i < parts.length; i++) {
            cur = cur?.[parts[i]];
            if (!cur)
                return null;
        }
        return cur;
    }

    function _nodePaths(): var {
        const paths = [];
        for (let i = 0; i < root._allNodes.length; i++) {
            const nodePath = root._allNodes[i]?.path?.();
            if (nodePath)
                paths.push(nodePath);
        }
        return paths;
    }

    function _screenHasOverrides(screenName: string): bool {
        if (!screenName || root._allNodes.length === 0)
            return false;
        const screenRoot = GlobalConfig.forScreen(screenName);
        const paths = root._nodePaths();
        for (let i = 0; i < paths.length; i++) {
            const node = root._nodeAtPath(screenRoot, paths[i]);
            if (node?.overrides && node.overrides.length > 0)
                return true;
        }
        return false;
    }

    function resetAllOverrides(): void {
        if (root.targetScreen.length === 0)
            return;
        for (let n = 0; n < root._allNodes.length; n++) {
            const node = root._allNodes[n];
            if (!node.overrides)
                continue;
            const keys = [...node.overrides];
            for (let i = 0; i < keys.length; i++)
                node.resetOption(keys[i]);
        }
    }

    Layout.fillWidth: true
    visible: Screens.screens.length > 1 || root.targetScreen.length > 0 || root.anyScreenHasOverrides
    implicitHeight: layout.implicitHeight + Tokens.padding.small * 2
    radius: Tokens.rounding.large
    color: Colours.tPalette.m3surfaceContainer

    Component.onCompleted: {
        if (Screens.screens.length === 1 && root.targetScreen.length === 0 && root._screenHasOverrides(Screens.screens[0].name))
            root.targetScreen = Screens.screens[0].name;
    }

    Flow {
        id: layout

        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.medium
        spacing: Tokens.spacing.small

        MaterialIcon {
            height: 28
            verticalAlignment: Text.AlignVCenter
            text: "monitor"
            color: Colours.palette.m3onSurfaceVariant
            fontStyle: Tokens.font.icon.medium
        }

        StyledText {
            height: 28
            verticalAlignment: Text.AlignVCenter
            text: qsTr("Target screen")
            font: Tokens.font.label.medium
            color: Colours.palette.m3onSurfaceVariant
        }

        StyledRect {
            width: globalLabel.implicitWidth + Tokens.padding.medium * 2
            height: 28
            radius: Tokens.rounding.full
            color: root.targetScreen === "" ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainerHigh

            StateLayer {
                radius: parent.radius
                onClicked: root.targetScreen = ""
            }

            StyledText {
                id: globalLabel

                anchors.centerIn: parent
                text: qsTr("Global")
                font: Tokens.font.label.medium
                color: root.targetScreen === "" ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
            }
        }

        Repeater {
            model: Screens.screens

            delegate: StyledRect {
                id: screenChip

                required property ShellScreen modelData
                readonly property bool selected: root.targetScreen === modelData.name

                width: screenLabel.implicitWidth + Tokens.padding.medium * 2
                height: 28
                radius: Tokens.rounding.full
                color: screenChip.selected ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainerHigh

                StateLayer {
                    radius: parent.radius
                    onClicked: root.targetScreen = screenChip.modelData.name
                }

                StyledText {
                    id: screenLabel

                    anchors.centerIn: parent
                    text: screenChip.modelData.name
                    font: Tokens.font.label.medium
                    color: screenChip.selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                }
            }
        }

        IconButton {
            width: 28
            height: 28
            visible: root.hasOverrides
            icon: "restore"
            type: IconButton.Text
            Accessible.name: qsTr("Reset monitor overrides")
            onClicked: root.resetAllOverrides()
        }
    }
}
