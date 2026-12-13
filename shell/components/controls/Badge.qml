pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services

StyledRect {
    id: root

    property alias text: badgeLabel.text
    property bool prominent: false

    implicitWidth: badgeLabel.implicitWidth + Tokens.padding.small * 2
    implicitHeight: badgeLabel.implicitHeight + Tokens.padding.extraSmall
    radius: Tokens.rounding.full
    color: root.prominent ? Colours.palette.m3primary : Colours.palette.m3secondaryContainer

    StyledText {
        id: badgeLabel

        anchors.centerIn: parent
        color: root.prominent ? Colours.palette.m3onPrimary : Colours.palette.m3onSecondaryContainer
        font: Tokens.font.label.small
    }
}
