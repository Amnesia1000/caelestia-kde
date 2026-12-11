pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services

// A short label for a row or a page: "Beta", "Restart", "New". Keeps every
// badge in the window the same shape and weight.
StyledRect {
    id: root

    property alias text: badgeLabel.text
    // Filled badges mark something the user has to act on, tonal ones are
    // informational.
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
