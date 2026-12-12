pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import M3Shapes
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.components.effects
import qs.services

/// A month at a glance: the navigation row, the weekday header and the day grid, with a
/// dot on every day that has events and one indicator on the day being looked at.
///
/// The bar popout and the dashboard both show this; it owns no date of its own, so the
/// owner keeps `viewDate` (and, when `selectable`, the picked day) wherever it already
/// stores its state.
ColumnLayout {
    id: root

    property date viewDate: new Date()
    /// The day the indicator sits on. An invalid date means "today".
    property date highlightedDate
    /// Whether days can be picked. The dashboard only shows the month.
    property bool selectable: false
    property real scaleOffset: 1
    property real fontScale: 1

    readonly property int currMonth: root.viewDate.getMonth()
    readonly property int currYear: root.viewDate.getFullYear()
    readonly property date markedDate: isNaN(root.highlightedDate?.getTime() ?? NaN) ? Time.date : root.highlightedDate
    // Built on the root once: inside the delegates the builder chain ran 49 times per month.
    readonly property font dayNumberFont: Tokens.font.body.builders.medium.size(Tokens.font.body.medium.pointSize * root.fontScale).build()
    readonly property font dayNumberBoldFont: Tokens.font.body.builders.medium.size(Tokens.font.body.medium.pointSize * root.fontScale).weight(Font.Bold).build()
    readonly property font weekdayHeaderFont: Tokens.font.body.builders.small.weight(Font.Bold).size(Tokens.font.body.small.pointSize * root.fontScale).build()
    readonly property font navIconFont: Tokens.font.icon.builders.small.weight(Font.Bold).size(Tokens.font.icon.small.pointSize * root.fontScale).build()
    readonly property font monthLabelFont: Tokens.font.title.builders.small.capitalisation(Font.Capitalize).size(Tokens.font.title.small.pointSize * root.fontScale).build()

    signal monthShifted(int delta)
    signal todayRequested()
    signal dayClicked(date date)

    function isSameDay(a: date, b: date): bool {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
    }

    function isMarked(date: date): bool {
        return root.isSameDay(date, root.markedDate);
    }

    function isToday(date: date): bool {
        return root.isSameDay(date, Time.date);
    }

    function isCurrentMonth(): bool {
        const now = Time.date;
        return root.currMonth === now.getMonth() && root.currYear === now.getFullYear();
    }

    spacing: Tokens.spacing.extraSmall * root.scaleOffset

    CalendarMonthSlide {
        id: monthSlide

        shownDate: root.viewDate
        offset: Tokens.padding.extraLarge * root.scaleOffset
    }

    RowLayout {
        id: monthNavigationRow

        Layout.fillWidth: true
        spacing: Tokens.spacing.extraSmall * root.scaleOffset

        IconButton {
            isRound: true
            icon: "chevron_left"
            type: IconButton.Text
            font: root.navIconFont
            padding: Tokens.padding.small * root.scaleOffset
            onClicked: root.monthShifted(-1)
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            implicitWidth: monthYearDisplay.implicitWidth + Tokens.padding.large * 2 * root.scaleOffset
            implicitHeight: monthYearDisplay.implicitHeight + Tokens.padding.extraSmall * 2 * root.scaleOffset

            StateLayer {
                color: Colours.palette.m3primary
                radius: pressed ? Tokens.rounding.small * root.scaleOffset : height / 2
                disabled: root.isCurrentMonth()
                onClicked: root.todayRequested()

                Behavior on radius {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            StyledText {
                id: monthYearDisplay

                opacity: monthSlide.animOpacity
                transform: Translate {
                    x: monthSlide.animTranslate
                }

                anchors.centerIn: parent
                text: grid.title
                color: Colours.palette.m3primary
                font: root.monthLabelFont
            }
        }

        IconButton {
            isRound: true
            icon: "chevron_right"
            type: IconButton.Text
            font: root.navIconFont
            padding: Tokens.padding.small * root.scaleOffset
            onClicked: root.monthShifted(1)
        }
    }

    DayOfWeekRow {
        id: daysRow

        Layout.fillWidth: true
        locale: grid.locale

        delegate: StyledText {
            required property var model

            horizontalAlignment: Text.AlignHCenter
            text: model.narrowName
            font: root.weekdayHeaderFont
            color: (model.day === 0 || model.day === 6) ? Colours.palette.m3tertiary : Colours.palette.m3onSurface
        }
    }

    Item {
        id: gridContainer

        property Item hoveredDay: null

        Layout.fillWidth: true
        implicitHeight: grid.implicitHeight

        opacity: monthSlide.animOpacity
        transform: Translate {
            x: monthSlide.animTranslate
        }

        HoverHandler {
            cursorShape: gridContainer.hoveredDay && root.selectable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPointChanged: {
                if (!hovered)
                    return;
                const mapped = grid.contentItem.mapFromItem(gridContainer, point.position.x, point.position.y);
                const children = grid.contentItem.children;
                let found = null;
                for (let i = 0; i < children.length; i++) {
                    const c = children[i];
                    if (c?.model && mapped.x >= c.x && mapped.x <= c.x + c.width && mapped.y >= c.y && mapped.y <= c.y + c.height) {
                        found = c;
                        break;
                    }
                }
                if (found)
                    gridContainer.hoveredDay = found;
            }
            onHoveredChanged: {
                if (!hovered)
                    gridContainer.hoveredDay = null;
            }
        }

        StyledRect {
            id: hoverBlob

            property Item targetDay: null

            x: targetDay ? targetDay.x + (targetDay.width - width) / 2 : 0
            y: targetDay ? targetDay.y : 0
            width: targetDay ? Math.min(targetDay.width, targetDay.height * 1.25) : 0
            height: targetDay ? targetDay.height : 0
            radius: Tokens.rounding.full
            color: Colours.palette.m3secondaryContainer
            opacity: gridContainer.hoveredDay ? 1 : 0
            scale: gridContainer.hoveredDay ? 1 : 0.5

            Binding {
                target: hoverBlob
                property: "targetDay"
                value: gridContainer.hoveredDay
                when: gridContainer.hoveredDay !== null
            }

            Behavior on x {
                enabled: hoverBlob.opacity > 0

                Anim {
                    type: Anim.FastSpatial
                }
            }

            Behavior on y {
                enabled: hoverBlob.opacity > 0

                Anim {
                    type: Anim.FastSpatial
                }
            }

            Behavior on opacity {
                Anim {
                    type: Anim.FastEffects
                }
            }

            Behavior on scale {
                Anim {
                    type: Anim.FastSpatial
                }
            }
        }

        Item {
            id: markedWrapper

            readonly property Item markedItem: grid.contentItem.children.find(c => c?.model && root.isMarked(c.model.date)) ?? null
            property Item day

            onMarkedItemChanged: {
                if (markedItem)
                    day = markedItem;
            }

            x: day ? day.x + (day.width - width) / 2 : 0
            y: day ? day.y + (day.height - height) / 2 : 0
            width: day ? Math.max(day.implicitWidth, day.implicitHeight) + Tokens.padding.extraSmall * 2 * root.scaleOffset : 0
            height: width
            scale: markedItem ? 1 : 0
            visible: scale > 0

            Behavior on x {
                Anim {}
            }

            Behavior on y {
                Anim {}
            }

            Behavior on scale {
                Anim {
                    type: Anim.DefaultSpatial
                }
            }

            RotationAnimation on rotation {
                from: 0
                to: 360
                duration: 24000
                loops: Animation.Infinite
                running: markedWrapper.visible && root.visible && Tokens.anim.enabled
            }

            MaterialShape {
                anchors.centerIn: parent
                implicitSize: markedWrapper.width
                shape: gridContainer.hoveredDay === markedWrapper.markedItem ? MaterialShape.SoftBurst : MaterialShape.Sunny
                color: Colours.palette.m3primary
                animationEasing: Tokens.anim.expressiveFastSpatial
                animationDuration: Tokens.anim.durations.expressiveFastSpatial
            }
        }

        MonthGrid {
            id: grid

            month: root.currMonth
            year: root.currYear

            anchors.fill: parent

            spacing: 3 * root.scaleOffset
            locale: Time.locale

            delegate: Item {
                id: dayItem

                required property var model
                readonly property bool isHoliday: Holidays.nameFor(dayItem.model.date) !== ""
                readonly property bool hasEvents: CalendarEvents.hasEventsOn(dayItem.model.date)

                implicitWidth: implicitHeight
                implicitHeight: Math.max(36 * root.scaleOffset, text.implicitHeight + Tokens.padding.large * root.scaleOffset)

                StyledText {
                    id: text

                    anchors.centerIn: parent

                    horizontalAlignment: Text.AlignHCenter
                    text: grid.locale.toString(dayItem.model.day)
                    color: {
                        if (root.isMarked(dayItem.model.date))
                            return Colours.palette.m3onPrimary;
                        if (gridContainer.hoveredDay === dayItem)
                            return Colours.palette.m3onSecondaryContainer;
                        if (root.isToday(dayItem.model.date))
                            return Colours.palette.m3primary;
                        if (dayItem.model.date.getDay() === 0 || dayItem.model.date.getDay() === 6 || dayItem.isHoliday)
                            return Colours.palette.m3tertiary;

                        return Colours.palette.m3onSurfaceVariant;
                    }
                    opacity: root.isToday(dayItem.model.date) || dayItem.model.month === grid.month ? 1 : 0.38
                    font: root.isToday(dayItem.model.date) || dayItem.isHoliday ? root.dayNumberBoldFont : root.dayNumberFont
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    spacing: 2 * root.scaleOffset
                    opacity: root.isToday(dayItem.model.date) || dayItem.model.month === grid.month ? 1 : 0.38

                    StyledRect {
                        implicitWidth: 4 * root.scaleOffset
                        implicitHeight: 4 * root.scaleOffset
                        radius: Tokens.rounding.full
                        color: root.isMarked(dayItem.model.date) ? Colours.palette.m3onPrimary : Colours.palette.m3primary
                        visible: dayItem.hasEvents
                    }

                    StyledRect {
                        implicitWidth: 4 * root.scaleOffset
                        implicitHeight: 4 * root.scaleOffset
                        radius: Tokens.rounding.full
                        color: root.isMarked(dayItem.model.date) ? Colours.palette.m3onPrimary : Colours.palette.m3tertiary
                        visible: dayItem.isHoliday
                    }
                }

                StateLayer {
                    anchors.fill: parent
                    radius: Tokens.rounding.full
                    disabled: !root.selectable
                    onClicked: root.dayClicked(dayItem.model.date)
                }
            }
        }
    }
}
