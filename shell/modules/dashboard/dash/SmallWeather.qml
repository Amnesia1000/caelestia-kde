pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    anchors.fill: parent

    implicitWidth: contentRow.implicitWidth + Tokens.padding.largeIncreased * 2
    implicitHeight: contentRow.implicitHeight + Tokens.padding.largeIncreased * 2

    Component.onCompleted: Weather.reload()

    GridLayout {
        id: contentRow

        anchors.centerIn: parent
        columns: 3
        rowSpacing: 2
        columnSpacing: Tokens.spacing.medium

        StyledText {
            Layout.row: 0
            Layout.column: 0
            Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
            text: Config.dashboard.showClockSeconds ? `${Time.hourStr}:${Time.minuteStr}:${Time.format("ss")}` : `${Time.hourStr}:${Time.minuteStr}`
            color: Colours.palette.m3primary
            font: Tokens.font.headline.builders.medium.weight(Font.Bold).build()
        }

        StyledText {
            Layout.row: 1
            Layout.column: 0
            Layout.alignment: Qt.AlignTop | Qt.AlignHCenter
            visible: Units.twelveHourClock
            text: Time.amPmStr
            color: Colours.palette.m3secondary
            font: Tokens.font.body.builders.small.weight(Font.Bold).build()
        }

        StyledRect {
            Layout.row: 0
            Layout.column: 1
            Layout.rowSpan: 2
            Layout.preferredWidth: 1
            Layout.preferredHeight: 40
            Layout.alignment: Qt.AlignVCenter
            color: Colours.palette.m3outlineVariant
            opacity: 0.4
        }

        RowLayout {
            Layout.row: 0
            Layout.column: 2
            Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
            spacing: Tokens.spacing.small

            MaterialIcon {
                id: icon

                Layout.alignment: Qt.AlignVCenter
                animate: true
                text: Weather.icon
                color: Colours.palette.m3secondary
                fontStyle: Tokens.font.icon.builders.large.build()
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                animate: true
                text: Weather.temp
                color: Colours.palette.m3secondary
                font: Tokens.font.headline.builders.medium.weight(Font.Bold).build()
            }
        }
    }
}
