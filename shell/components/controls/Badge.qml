pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

StyledRect {
    id: root

    property alias text: badgeLabel.text
    property string icon: ""
    property bool prominent: false

    implicitWidth: badgeRow.implicitWidth + Tokens.padding.small * 2
    implicitHeight: badgeRow.implicitHeight + Tokens.padding.extraSmall
    radius: Tokens.rounding.full
    color: root.prominent ? Colours.palette.m3primary : Colours.palette.m3secondaryContainer

    RowLayout {
        id: badgeRow

        anchors.centerIn: parent
        spacing: Tokens.spacing.extraSmall

        MaterialIcon {
            visible: text.length > 0
            text: root.icon
            color: root.prominent ? Colours.palette.m3onPrimary : Colours.palette.m3onSecondaryContainer
            fontStyle: Tokens.font.icon.small
        }

        StyledText {
            id: badgeLabel

            color: root.prominent ? Colours.palette.m3onPrimary : Colours.palette.m3onSecondaryContainer
            font: Tokens.font.label.small
        }
    }
}
