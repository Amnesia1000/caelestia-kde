pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import M3Shapes
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root


    // Bound by the bar's popout wrapper: the popout scales with the bar preview scale.
    property real scaleOffset: 1.0

    // Bound by the wrapper too; this popout sizes its own text, so it is only read.
    property real fontScale: 1.0

    property bool _isSidebarOpen: false


    // 0 calendar, 1 timer, 2 stopwatch. Opens on whatever is running.
    property int page: Chrono.timerActive || Chrono.timerFinished || Chrono.pomoActive ? 1 : Chrono.swRunning ? 2 : 0

    // Which way the last tab change went, so the indicator and pages move the right way.
    property int direction: 1

    // Read here because Tokens needs an Item (for its screen) and Translate isn't one.
    readonly property real slideDistance: Tokens.padding.extraLarge * 2


    // A fixed minimum width keeps the layouts from fighting over it, while still
    // growing if content needs more room so nothing clips on the right.
    readonly property real popoutWidth: 400 * root.scaleOffset

    // Calendar row height. The columns stretch to the popout's width on their own.
    readonly property real cellSize: Math.ceil(cellMetrics.height) + (Tokens.padding.small * 2 + Tokens.padding.extraSmall) * root.scaleOffset

    readonly property list<var> tabs: [
        {
            icon: "calendar_month",
            label: qsTr("Calendar")
        },
        {
            icon: "hourglass_top",
            label: qsTr("Timer")
        },
        {
            icon: "timer",
            label: qsTr("Stopwatch"),
            // The filled `timer` glyph loses its hand and reads as a solid blob at
            // this size, so the picked tab keeps the outline for this one.
            fillable: false
        },
        {
            icon: "public",
            label: qsTr("World")
        }
    ]


    // The Focus stats page, opened from the Timer tab. It slides over the timer page.
    property bool statsOpen: false


    // Looping animations (today marker, timer face and wave) pause while the popout
    // opens and for a moment after every page switch, so the only thing animating
    // during a transition is the transition itself.
    property bool settled: false


    // Only the page you open on is built straight away. The others are built in the
    // background (a bit per frame) once the open animation has settled, so opening
    // pays for one page and switching later is still instant.
    property bool warm: false


    // The header time without the suffix the row adds separately. Built rather than
    // formatted because a Qt pattern's `h` follows the locale, not the shell's 12/24-hour
    // switch, and the two would disagree.
    readonly property string clockHead: {
        const h = Units.twelveHourClock ? (Time.hours % 12 === 0 ? 12 : Time.hours % 12) : Time.hours;
        return h + ":" + String(Time.minutes).padStart(2, "0");
    }


    function unsettle(): void {
        settled = false;
        settleTimer.restart();
    }


    function select(index: int): void {
        if (index === page)
            return;
        direction = index > page ? 1 : -1;
        page = index;
    }


    onPageChanged: {
        Chrono.popoutPage = page;
        statsOpen = false;
        unsettle();
    }

    onStatsOpenChanged: unsettle()


    // Break the binding so switching tabs sticks while the popout is open. A shortcut
    // can ask for a particular page.
    Component.onCompleted: {
        if (Chrono.requestedPage >= 0) {
            page = Chrono.requestedPage;
            Chrono.requestedPage = -1;
        } else {
            page = page;
        }
        Chrono.popoutPage = page;
    }

    Component.onDestruction: {
        Chrono.popoutPage = -1;
        Chrono.popoutPinned = false;
    }


    implicitWidth: Math.max(popoutWidth, layout.implicitWidth)

    implicitHeight: layout.implicitHeight


    Timer {
        id: settleTimer

        running: true
        interval: 550
        onTriggered: root.settled = true
    }


    Timer {
        running: true
        interval: 400
        onTriggered: root.warm = true
    }


    // A shortcut pressed while the popout is already open just switches page.
    Connections {
        function onOpenRequested(page: int): void {
            if (Chrono.requestedPage < 0)
                return;
            root.select(Chrono.requestedPage);
            Chrono.requestedPage = -1;
        }

        target: Chrono
    }


    TextMetrics {
        id: cellMetrics

        font: Tokens.font.body.builders.medium.size(Tokens.font.body.medium.pointSize * root.fontScale).weight(Font.Bold).build()
        text: "00"
    }


    ColumnLayout {
        id: layout

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spacing.large * root.scaleOffset

        // Header: a date badge that ticks round once a minute, like a second hand.
        RowLayout {
            id: headerRow

            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.extraSmall * root.scaleOffset
            Layout.rightMargin: Tokens.padding.small * root.scaleOffset
            Layout.topMargin: Tokens.padding.extraSmall * root.scaleOffset
            spacing: Tokens.spacing.medium * root.scaleOffset

            Item {
                id: badge

                readonly property real size: dayNum.implicitHeight + Tokens.padding.large * 2
                property real spin

                // Spins in from 12 o'clock on open, then ticks once a second.
                Component.onCompleted: spin = Time.seconds * 6
                implicitWidth: size
                implicitHeight: size

                Connections {
                    // Keep counting up past 360 so the wrap from :59 to :00 doesn't spin backwards.
                    function onSecondsChanged(): void {
                        badge.spin += 6;
                    }

                    target: Time
                }

                // Spin a plain wrapper, not the shape, so the shape isn't rebuilt per frame.
                Item {
                    anchors.fill: parent
                    rotation: badge.spin
                    scale: badgeArea.pressed ? 0.9 : 1

                    Behavior on rotation {
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    Behavior on scale {
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    MaterialShape {
                        anchors.centerIn: parent
                        implicitSize: badge.size
                        shape: badgeArea.pressed ? MaterialShape.Sunny : badgeArea.containsMouse ? MaterialShape.SoftBurst : MaterialShape.Cookie12Sided
                        color: Colours.palette.m3primaryContainer
                        animationEasing: Tokens.anim.expressiveDefaultSpatial
                        animationDuration: Tokens.anim.durations.expressiveDefaultSpatial
                    }
                }

                Row {
                    anchors.centerIn: parent
                    // Optical centring: the suffix sits high, so nudge the pair left a touch.
                    anchors.horizontalCenterOffset: suffix.text ? -1 : 0

                    StyledText {
                        id: dayNum

                        animate: true
                        text: Time.format("d")
                        color: Colours.palette.m3onPrimaryContainer
                        font: Tokens.font.title.builders.large.size(Tokens.font.title.large.pointSize * root.fontScale).weight(Font.Bold).build()
                    }

                    StyledText {
                        id: suffix

                        // 1st, 2nd, 3rd, 4th... 11th-13th are the exceptions. English only,
                        // other locales just show the number.
                        readonly property int day: Time.date.getDate()

                        anchors.top: dayNum.top
                        anchors.topMargin: Tokens.padding.extraSmall / 2
                        text: {
                            if (!Qt.locale().name.startsWith("en"))
                                return "";
                            if (day % 100 >= 11 && day % 100 <= 13)
                                return "th";
                            return ["th", "st", "nd", "rd"][day % 10] ?? "th";
                        }
                        color: Colours.palette.m3onPrimaryContainer
                        font: Tokens.font.label.builders.medium.size(Tokens.font.label.medium.pointSize * root.fontScale).weight(Font.Bold).build()
                    }
                }

                MouseArea {
                    id: badgeArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.select(0);
                        calendar.goToday();
                    }
                }
            }

            ColumnLayout {
                id: dateCol

                Layout.fillWidth: true
                // Never squeezed: the chip gives way instead.
                Layout.minimumWidth: implicitWidth
                spacing: 0

                // The time, matching the world clocks, with seconds in a small chip that
                // slides out when you double-click it.
                Item {
                    id: headClock

                    property real secs: Chrono.headerSeconds ? 1 : 0
                    readonly property real sf: Math.max(0, Math.min(1, secs))

                    implicitWidth: clockRow.implicitWidth
                    implicitHeight: clockRow.implicitHeight

                    Behavior on secs {
                        Anim {
                            type: Anim.DefaultSpatial
                        }
                    }

                    TapHandler {
                        onDoubleTapped: {
                            Chrono.headerSeconds = !Chrono.headerSeconds;
                            Chrono.save();
                        }
                    }

                    HoverHandler {
                        id: clockHover
                    }

                    // Hover state layer (8% of the content colour), so the double-click
                    // has something to say it's there. Bleeds past the digits instead of
                    // pushing the layout around.
                    StyledRect {
                        anchors.fill: parent
                        anchors.leftMargin: -Tokens.padding.small
                        anchors.rightMargin: -Tokens.padding.small
                        radius: Tokens.rounding.full
                        color: Qt.alpha(Colours.palette.m3tertiary, clockHover.hovered ? 0.08 : 0)
                    }

                    Row {
                        id: clockRow

                        spacing: Tokens.spacing.extraSmall / 2

                        // Same look as the world clocks: one bold run of rolling digits,
                        // in tertiary like the bar clock it opens from.
                        Digits {
                            id: hoursDigits

                            animate: true
                            text: root.clockHead
                            font: Tokens.font.clock.size(34 * root.fontScale).weight(Font.Bold).build()
                            colour: Colours.palette.m3tertiary
                        }

                        // Seconds chip: opens sideways on a spring.
                        Item {
                            anchors.verticalCenter: hoursDigits.verticalCenter
                            implicitWidth: (secChip.implicitWidth + Tokens.spacing.small) * headClock.secs
                            implicitHeight: secChip.implicitHeight
                            visible: headClock.secs > 0.01
                            clip: true

                            StyledRect {
                                id: secChip

                                x: Tokens.spacing.small
                                implicitWidth: secDigits.implicitWidth + Tokens.padding.small * 2
                                implicitHeight: secDigits.implicitHeight + Tokens.padding.extraSmall
                                radius: Tokens.rounding.full
                                color: Colours.palette.m3tertiaryContainer
                                opacity: headClock.sf
                                scale: 0.6 + 0.4 * headClock.sf

                                Digits {
                                    id: secDigits

                                    anchors.centerIn: parent
                                    animate: Chrono.headerSeconds
                                    text: Time.format("ss")
                                    font: Tokens.font.clock.size(16 * root.fontScale).weight(Font.Bold).build()
                                    colour: Colours.palette.m3onTertiaryContainer
                                }
                            }
                        }

                        StyledText {
                            anchors.baseline: hoursDigits.baseline
                            leftPadding: Tokens.spacing.extraSmall
                            visible: Units.twelveHourClock
                            text: Time.amPmStr.toLowerCase()
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.label.builders.large.size(Tokens.font.label.large.pointSize * root.fontScale).weight(Font.Bold).build()
                        }
                    }
                }

                StyledText {
                    text: Time.format("dddd")
                    color: Colours.palette.m3primary
                    // Emphasized title: same size, heavier.
                    font: Tokens.font.title.builders.medium.size(Tokens.font.title.medium.pointSize * root.fontScale).weight(Font.Bold).build()
                }

                StyledText {
                    text: Time.format("MMMM yyyy")
                    color: Colours.palette.m3onSurfaceVariant
                    font.pointSize: Tokens.font.body.medium.pointSize * root.fontScale
                }
            }

            // Week number, or tap it for your next countdown. The faces roll past each
            // other like the digits do, the chip stretches to fit, and it remembers which
            // one you left it on. With no countdowns it just gives a little shrug.
            //
            // It's a toggle, so it changes shape with its state: fully round on the week,
            // squarer on the countdown, squarer still while pressed. The days left sit in
            // a nested badge whose corners follow the chip's (inner = outer - inset).
            StyledRect {
                id: chip

                readonly property var next: Countdowns.upcoming[0] ?? null
                readonly property bool showCountdown: Chrono.chipCountdown && next !== null
                readonly property int daysLeft: next ? Countdowns.daysUntil(next.date) : 0
                readonly property bool today: showCountdown && daysLeft === 0
                readonly property real inset: Tokens.padding.extraSmall
                readonly property real weekWidth: weekLabel.implicitWidth + Tokens.padding.medium * 2
                // Everything on the countdown face except the name.
                readonly property real cdFixed: Tokens.padding.small + cdIcon.implicitWidth + Tokens.spacing.small * 2 + cdBadge.implicitWidth + inset
                // The chip asks for its natural width but may shrink (the date column
                // can't), so a long countdown name is cut to whatever width it gets
                // instead of pushing the popout wider.
                readonly property real naturalWidth: weekWidth + (cdFixed + nameMetrics.advanceWidth - weekWidth) * f
                readonly property real maxText: Math.max(0, width - cdFixed)
                property real face: showCountdown ? 1 : 0
                readonly property real f: Math.max(0, Math.min(1, face))

                Layout.fillWidth: true
                Layout.preferredWidth: naturalWidth
                Layout.maximumWidth: naturalWidth
                Layout.minimumWidth: weekWidth
                implicitWidth: naturalWidth
                implicitHeight: weekLabel.implicitHeight + Tokens.padding.small * 2
                radius: chipArea.pressed ? Tokens.rounding.small : showCountdown ? Tokens.rounding.medium : height / 2
                color: showCountdown ? Colours.palette.m3primaryContainer : Colours.palette.m3tertiaryContainer
                clip: true

                Behavior on face {
                    Anim {
                        type: Anim.DefaultSpatial
                    }
                }

                Behavior on radius {
                    Anim {
                        type: Anim.FastSpatial
                    }
                }

                SequentialAnimation {
                    id: shrug

                    Anim {
                        target: chip
                        property: "scale"
                        to: 0.9
                        type: Anim.FastSpatial
                    }
                    Anim {
                        target: chip
                        property: "scale"
                        to: 1
                        type: Anim.DefaultSpatial
                    }
                }

                StateLayer {
                    id: chipArea

                    radius: chip.radius
                    color: chip.showCountdown ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onTertiaryContainer
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!chip.next) {
                            shrug.restart();
                            return;
                        }
                        Chrono.chipCountdown = !Chrono.chipCountdown;
                        Chrono.save();
                    }
                }

                StyledText {
                    id: weekLabel

                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (parent.height - height) / 2 - chip.face * parent.height
                    opacity: 1 - chip.f
                    text: qsTr("Week %1").arg(calendar.isoWeek(Time.date))
                    color: Colours.palette.m3onTertiaryContainer
                    font: Tokens.font.label.builders.large.size(Tokens.font.label.large.pointSize * root.fontScale).weight(Font.Bold).build()
                }

                Item {
                    id: countdownFace

                    width: parent.width
                    height: parent.height
                    y: (1 - chip.face) * parent.height
                    opacity: chip.f

                    MaterialIcon {
                        id: cdIcon

                        x: Tokens.padding.small
                        anchors.verticalCenter: parent.verticalCenter
                        text: chip.today ? "celebration" : "event"
                        fill: 1
                        color: Colours.palette.m3onPrimaryContainer
                        fontStyle.pointSize: Tokens.font.icon.small.pointSize * root.fontScale
                    }

                    StyledText {
                        x: cdIcon.x + cdIcon.implicitWidth + Tokens.spacing.small
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(nameMetrics.advanceWidth + 1, chip.maxText)
                        elide: Text.ElideRight
                        text: chip.next?.name ?? ""
                        color: Colours.palette.m3onPrimaryContainer
                        font.pointSize: Tokens.font.label.large.pointSize * root.fontScale

                        TextMetrics {
                            id: nameMetrics

                            font.pointSize: Tokens.font.label.large.pointSize * root.fontScale
                            text: chip.next?.name ?? ""
                        }
                    }

                    // Days left: the number that matters, in its own filled badge.
                    // Tertiary on the day itself.
                    StyledRect {
                        id: cdBadge

                        anchors.right: parent.right
                        anchors.rightMargin: chip.inset
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: Math.max(implicitHeight, cdDays.implicitWidth + Tokens.padding.small * 2)
                        implicitHeight: chip.height - chip.inset * 2
                        radius: Math.max(0, chip.radius - chip.inset)
                        color: chip.today ? Colours.palette.m3tertiary : Colours.palette.m3primary

                        StyledText {
                            id: cdDays

                            anchors.centerIn: parent
                            text: !chip.next ? "" : chip.daysLeft === 0 ? qsTr("Today") : chip.daysLeft === 1 ? qsTr("1 day") : qsTr("%1d").arg(chip.daysLeft)
                            color: chip.today ? Colours.palette.m3onTertiary : Colours.palette.m3onPrimary
                            font: Tokens.font.label.builders.large.size(Tokens.font.label.large.pointSize * root.fontScale).weight(Font.Bold).build()
                        }
                    }
                }
            }
        }

        // Icon-only tabs; the picked one opens up to show its name. The indicator chases
        // the picked tab's final edges (not the animating ones), leading edge first.
        StyledRect {
            id: tabBar

            readonly property real pad: Tokens.padding.extraSmall
            readonly property real gap: Tokens.spacing.extraSmall

            function edge(trailing: bool): real {
                void tabRepeater.count;
                let x = pad;
                for (let i = 0; i < root.page; i++)
                    x += (tabRepeater.itemAt(i)?.compactWidth ?? 0) + gap;
                return trailing ? x + (tabRepeater.itemAt(root.page)?.expandedWidth ?? 0) : x;
            }

            Layout.alignment: Qt.AlignHCenter
            implicitWidth: tabRow.implicitWidth + pad * 2
            implicitHeight: tabRow.implicitHeight + pad * 2
            radius: Tokens.rounding.full
            color: Colours.tPalette.m3surfaceContainerHigh

            StyledRect {
                id: indicator

                property real leadingEdge: tabBar.edge(false)
                property real trailingEdge: tabBar.edge(true)

                x: leadingEdge
                y: tabBar.pad
                width: trailingEdge - leadingEdge
                height: tabRow.height
                radius: Tokens.rounding.full
                color: Colours.palette.m3secondaryContainer

                Behavior on leadingEdge {
                    Anim {
                        type: root.direction > 0 ? Anim.DefaultSpatial : Anim.FastSpatial
                    }
                }

                Behavior on trailingEdge {
                    Anim {
                        type: root.direction > 0 ? Anim.FastSpatial : Anim.DefaultSpatial
                    }
                }
            }

            RowLayout {
                id: tabRow

                anchors.fill: parent
                anchors.margins: tabBar.pad
                spacing: tabBar.gap

                Repeater {
                    id: tabRepeater

                    model: root.tabs

                    Item {
                        id: tab

                        required property var modelData
                        required property int index
                        readonly property bool selected: root.page === index
                        // A dot on a tab you're not looking at when something is running in it.
                        readonly property bool busy: (index === 1 && (Chrono.timerRunning || Chrono.timerFinished || Chrono.pomoActive)) || (index === 2 && Chrono.swRunning)

                        readonly property real hPad: Tokens.padding.large
                        // Read here: Tokens needs an Item, and Translate isn't one.
                        readonly property real nudge: Tokens.padding.medium
                        readonly property real compactWidth: tabIcon.implicitWidth + hPad * 2
                        readonly property real expandedWidth: compactWidth + Tokens.spacing.small + labelMetrics.advanceWidth
                        // 0 icon only, 1 icon and name. Springy, so it can overshoot a touch.
                        property real reveal: selected ? 1 : 0

                        implicitWidth: compactWidth + (expandedWidth - compactWidth) * Math.max(0, reveal)
                        implicitHeight: tabIcon.implicitHeight + Tokens.padding.medium * 2
                        clip: true

                        onSelectedChanged: {
                            if (selected)
                                iconPop.restart();
                        }

                        Behavior on reveal {
                            Anim {
                                type: Anim.DefaultSpatial
                            }
                        }

                        TextMetrics {
                            id: labelMetrics

                            font: label.font
                            text: tab.modelData.label
                        }

                        StateLayer {
                            radius: Tokens.rounding.full
                            color: tab.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                            onClicked: root.select(tab.index)
                        }

                        MaterialIcon {
                            id: tabIcon

                            x: tab.hPad
                            anchors.verticalCenter: parent.verticalCenter
                            text: tab.modelData.icon
                            fill: tab.selected && tab.modelData.fillable !== false ? 1 : 0
                            color: tab.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                            fontStyle.pointSize: Tokens.font.icon.small.pointSize * root.fontScale

                            Behavior on fill {
                                Anim {
                                    type: Anim.DefaultEffects
                                }
                            }

                            Anim {
                                id: iconPop

                                target: tabIcon
                                property: "scale"
                                from: 0.6
                                to: 1
                                type: Anim.FastSpatial
                            }

                            StyledRect {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.rightMargin: -2
                                implicitWidth: 6
                                implicitHeight: 6
                                radius: Tokens.rounding.full
                                color: Chrono.timerFinished && tab.index === 1 ? Colours.palette.m3error : Colours.palette.m3primary
                                scale: tab.busy && !tab.selected ? 1 : 0
                                opacity: scale > 0 ? 1 : 0

                                Behavior on scale {
                                    Anim {
                                        type: Anim.FastSpatial
                                    }
                                }
                            }
                        }

                        StyledText {
                            id: label

                            x: tabIcon.x + tabIcon.implicitWidth + Tokens.spacing.small
                            anchors.verticalCenter: parent.verticalCenter
                            text: tab.modelData.label
                            color: Colours.palette.m3onSecondaryContainer
                            font: Tokens.font.label.builders.large.size(Tokens.font.label.large.pointSize * root.fontScale).weight(Font.Bold).build()
                            opacity: Math.max(0, Math.min(1, tab.reveal * 1.5 - 0.5))
                            // Slides in from under the icon as the tab opens.
                            transform: Translate {
                                x: -tab.nudge * (1 - Math.max(0, Math.min(1, tab.reveal)))
                            }
                        }
                    }
                }
            }
        }

        // Pages slide in from the side of the tab you picked while the old one slides
        // out the other way. The popout wrapper already springs its height.
        Item {
            id: pages

            readonly property list<Item> items: [calendar, timer, stopwatch, world]

            Layout.fillWidth: true
            implicitHeight: root.statsOpen ? stats.implicitHeight : items[root.page].implicitHeight

            CalendarPage {
                id: calendar

                anchors.left: parent.left
                anchors.right: parent.right
                cellSize: root.cellSize
                fontScale: root.fontScale
                scaleOffset: root.scaleOffset
                settled: root.settled
                opacity: root.page === 0 ? 1 : 0
                visible: opacity > 0
                transform: PageSlide {
                    index: 0
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            Loader {
                id: timer

                anchors.left: parent.left
                anchors.right: parent.right
                active: root.page === 1 || root.warm
                // Finish at once if you switch here before the background build is done.
                asynchronous: root.page !== 1
                opacity: root.page === 1 && !root.statsOpen ? 1 : 0
                visible: opacity > 0

                sourceComponent: TimerPage {
                    settled: root.settled
                    fontScale: root.fontScale
                    scaleOffset: root.scaleOffset
                    onStatsRequested: root.statsOpen = true
                }

                transform: [
                    PageSlide {
                        index: 1
                    },
                    // Steps aside to the left while the stats page is open.
                    Translate {
                        x: root.statsOpen ? -root.slideDistance : 0

                        Behavior on x {
                            Anim {
                                type: Anim.DefaultSpatial
                            }
                        }
                    }
                ]

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            Loader {
                id: stats

                anchors.left: parent.left
                anchors.right: parent.right
                active: root.statsOpen || root.warm
                asynchronous: !root.statsOpen
                opacity: root.statsOpen ? 1 : 0
                visible: opacity > 0
                transform: Translate {
                    x: root.statsOpen ? 0 : root.slideDistance

                    Behavior on x {
                        Anim {
                            type: Anim.DefaultSpatial
                        }
                    }
                }

                sourceComponent: StatsPage {
                    active: root.statsOpen
                    fontScale: root.fontScale
                    scaleOffset: root.scaleOffset
                    onBack: root.statsOpen = false
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            Loader {
                id: stopwatch

                anchors.left: parent.left
                anchors.right: parent.right
                active: root.page === 2 || root.warm
                asynchronous: root.page !== 2
                opacity: root.page === 2 ? 1 : 0
                visible: opacity > 0
                transform: PageSlide {
                    index: 2
                }

                sourceComponent: StopwatchPage {
                    fontScale: root.fontScale
                    scaleOffset: root.scaleOffset
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            Loader {
                id: world

                anchors.left: parent.left
                anchors.right: parent.right
                active: root.page === 3 || root.warm
                asynchronous: root.page !== 3
                opacity: root.page === 3 ? 1 : 0
                visible: opacity > 0
                transform: PageSlide {
                    index: 3
                }

                sourceComponent: WorldPage {
                    fontScale: root.fontScale
                    scaleOffset: root.scaleOffset
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }
        }
    }


    component PageSlide: Translate {
        required property int index

        x: Math.sign(index - root.page) * root.slideDistance

        Behavior on x {
            Anim {
                type: Anim.DefaultSpatial
            }
        }
    }
}
