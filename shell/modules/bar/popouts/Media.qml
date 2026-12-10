pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Caelestia.Components
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.components.effects
import qs.components.images
import qs.services
import qs.utils
import qs.modules.nexus
import qs.modules.dashboard.media

// Bar popout media player: the album art with the vinyl behind it and the
// synchronised lyrics on the right, with a wavy seek bar and the transport
// row underneath.
Item {
    id: root

    required property var popouts

    property real scaleOffset: 1.0
    property real fontScale: 1.0
    property bool _isSidebarOpen: false

    readonly property MprisPlayer player: Players.sourcePlayer(Config.bar.media.excludedSources)
    readonly property string sourceName: Players.getIdentity(root.player)
    readonly property bool isPlaying: player?.isPlaying ?? false
    readonly property bool available: player !== null
    readonly property string artUrl: root.available ? Players.getArtUrl(root.player) : ""
    readonly property real progress: (root.player?.length ?? 0) > 0 ? (root.player.position % root.player.length) / root.player.length : 0
    readonly property string trackTitle: root.player?.trackTitle || qsTr("Nothing playing")
    readonly property string trackSubtitle: {
        if (!root.player)
            return qsTr("No media");
        const artist = root.player.trackArtist || qsTr("Unknown artist");
        return root.player.trackAlbum ? `${artist} · ${root.player.trackAlbum}` : artist;
    }

    readonly property real coverSize: 188
    readonly property real vinylOffset: Math.round(root.coverSize * 0.5)
    readonly property real topHeight: root.coverSize + Tokens.spacing.extraLarge

    // Same scroll volume as the bar icon: matching PipeWire stream app
    // volume, global sink when nothing is playing.
    readonly property var playerStream: Audio.appStreams ? Players.playerStream(root.player, Audio) : null
    readonly property real currentVolume: (root.playerStream && root.playerStream.audio) ? root.playerStream.audio.volume : (root.playerStream ? Audio.getAppVolume(root.playerStream) : Audio.volume)

    function setVolumeLevel(v: real): void {
        Players.setPlayerVolume(root.player, root.playerStream, Audio, v);
    }

    width: 640
    height: 400

    // The dashboard's media tab tints its surface with the album art and lets
    // a few shapes drift across it; the popout mirrors that so the two feel
    // like the same player. The whole backdrop is masked to a rounded card so
    // it does not run into the popout's own corners.
    Item {
        id: ambientCard

        anchors.fill: parent

        layer.enabled: true
        layer.effect: Mask {
            maskSource: ambientMask

            Rectangle {
                id: ambientMask

                layer.enabled: true
                visible: false
                implicitWidth: ambientCard.width
                implicitHeight: ambientCard.height
                radius: Tokens.rounding.large
            }
        }

        AmbientGlow {
            anchors.fill: parent
            source: root.artUrl
            active: Config.dashboard.ambientColor && !Colours.light
            glowOpacity: Config.dashboard.ambientOpacity
            useFallback: false
            radius: Tokens.rounding.large
            clip: true
        }

        BackgroundShapes {
            anchors.fill: parent
        }
    }

    ColumnLayout {
        id: layout

        anchors.fill: parent
        anchors.margins: Tokens.padding.small
        spacing: Tokens.spacing.small

    // MPRIS players only publish position changes on request; the seek bar and
    // the lyric highlight would freeze without this.
    Timer {
        running: root.visible && root.isPlaying
        interval: GlobalConfig.dashboard.mediaUpdateInterval
        triggeredOnStart: true
        repeat: true
        onTriggered: root.player?.positionChanged()
    }

    Item {
        id: sourceSelector

        Layout.fillWidth: true
        Layout.preferredHeight: sourceClickArea.implicitHeight
        visible: root.sourceName !== "" || Players.list.length > 0

        CustomMouseArea {
            id: sourceClickArea

            anchors.right: parent.right
            implicitWidth: sourceRow.implicitWidth
            implicitHeight: sourceRow.implicitHeight + Tokens.padding.extraSmall
            cursorShape: Players.list.length > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
            hoverEnabled: true

            onClicked: {
                if (Players.list.length > 1)
                    sourceMenu.expanded = !sourceMenu.expanded;
            }

            RowLayout {
                id: sourceRow

                anchors.centerIn: parent
                spacing: Tokens.spacing.extraSmall

                StyledText {
                    id: sourceLabel

                    text: root.sourceName || qsTr("No media")
                    font: Tokens.font.label.small
                    color: sourceClickArea.containsMouse && Players.list.length > 1 ? Colours.palette.m3primary : Colours.palette.m3outline
                    elide: Text.ElideRight
                }

                MaterialIcon {
                    id: sourceExpandIcon

                    visible: Players.list.length > 1
                    text: "expand_more"
                    fontStyle: Tokens.font.icon.small
                    color: sourceClickArea.containsMouse ? Colours.palette.m3primary : Colours.palette.m3outline
                    rotation: sourceMenu.expanded ? 180 : 0

                    Behavior on rotation {
                        Anim {}
                    }
                }
            }
        }

        Menu {
            id: sourceMenu

            attachTo: sourceSelector
            attachSideY: Menu.Bottom
            thisSideY: Menu.Top
            attachSideX: Menu.Right
            thisSideX: Menu.Right
            marginY: Tokens.spacing.extraSmall

            items: playerList.instances
            onItemSelected: item => Players.manualActive = (item as PlayerItem).modelData
        }

        Variants {
            id: playerList

            model: Players.list

            PlayerItem {}
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: root.topHeight
        spacing: Tokens.spacing.large

        ColumnLayout {
            Layout.alignment: Qt.AlignTop
            spacing: Tokens.spacing.small

            Item {
                id: coverStage

                implicitWidth: root.coverSize + root.vinylOffset
                implicitHeight: root.coverSize
                Layout.alignment: Qt.AlignHCenter

                Item {
                    id: vinyl

                    visible: root.available
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.coverSize * 0.5
                    width: root.coverSize
                    height: width

                    Item {
                        id: vinylSpin

                        anchors.fill: parent

                        NumberAnimation on rotation {
                            running: root.available && Tokens.anim.enabled
                            from: 0
                            to: 360
                            duration: 16000
                            loops: Animation.Infinite
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: Tokens.rounding.full
                            color: "#17171b"
                            border.width: 1
                            border.color: Qt.alpha("#ffffff", 0.18)
                        }

                        Repeater {
                            model: [0.92, 0.82, 0.72, 0.62, 0.52]

                            Rectangle {
                                required property real modelData

                                anchors.centerIn: parent
                                width: vinyl.width * modelData
                                height: width
                                radius: Tokens.rounding.full
                                color: "transparent"
                                border.width: 1
                                border.color: Qt.alpha("#ffffff", 0.10)
                            }
                        }

                        Item {
                            id: labelClip

                            anchors.centerIn: parent
                            width: vinyl.width * 0.36
                            height: width

                            layer.enabled: true
                            layer.effect: Mask {
                                maskSource: labelMask

                                Rectangle {
                                    id: labelMask

                                    layer.enabled: true
                                    visible: false
                                    implicitWidth: labelClip.width
                                    implicitHeight: labelClip.height
                                    radius: labelClip.width / 2
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                color: Colours.palette.m3surfaceContainerHighest
                            }

                            FadeImage {
                                // Same overscan trick as the bar badge: the art has
                                // to keep covering the label while the disc spins.
                                anchors.centerIn: parent
                                width: labelClip.width * 1.4143
                                height: width
                                source: root.artUrl
                            }
                        }

                        // Spindle hole, the one thing a record label always has in
                        // the middle.
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.max(5, Math.round(vinyl.width * 0.035))
                            height: width
                            radius: Tokens.rounding.full
                            color: Colours.palette.m3surfaceContainer
                            border.width: 1
                            border.color: Qt.alpha("#ffffff", 0.16)
                        }
                    }
                }

                Item {
                    id: coverFrame

                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.coverSize
                    height: width

                    layer.enabled: true
                    layer.effect: Mask {
                        maskSource: coverMask

                        Rectangle {
                            id: coverMask

                            layer.enabled: true
                            visible: false
                            implicitWidth: coverFrame.width
                            implicitHeight: coverFrame.height
                            radius: Tokens.rounding.small
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: Colours.palette.m3surfaceContainerHighest
                    }

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "music_note"
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.builders.large.scale(1.6).build()
                    }

                    FadeImage {
                        anchors.fill: parent
                        source: root.available ? Players.getArtUrl(root.player) : ""
                    }
                }
            }

            StyledText {
                Layout.preferredWidth: root.coverSize
                Layout.maximumWidth: root.coverSize
                Layout.alignment: Qt.AlignLeft
                horizontalAlignment: Text.AlignHCenter
                text: root.trackTitle
                font: Tokens.font.title.small
                color: Colours.palette.m3onSurface
                elide: Text.ElideRight
                animate: true
            }

            StyledText {
                Layout.preferredWidth: root.coverSize
                Layout.maximumWidth: root.coverSize
                Layout.alignment: Qt.AlignLeft
                horizontalAlignment: Text.AlignHCenter
                text: root.trackSubtitle
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
                animate: true
            }
        }

        StyledRect {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Colours.tPalette.m3surfaceContainerHigh
            radius: Tokens.rounding.large

            LyricList {
                player: root.player
                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.extraSmall

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            StyledText {
                id: positionLabel

                Layout.preferredWidth: timeMetrics.width
                text: Units.formatDuration(root.player?.position ?? -1)
                color: Colours.palette.m3onSurfaceVariant
                font: timeMetrics.font
                horizontalAlignment: Text.AlignHCenter
            }

            TextMetrics {
                id: timeMetrics

                text: Units.formatDuration(Math.max(root.player?.position ?? 0, root.player?.length ?? 0)).replace(/[1-9]/g, "0")
                font: Tokens.font.label.medium
            }

            StyledSlider {
                id: seekBar

                Layout.fillWidth: true
                value: root.progress
                enabled: root.player?.canSeek ?? false
                wavy: true
                animateWave: root.isPlaying
                waveFrequency: 5
                waveDuration: 2000
                interactionOnMove: false
                onInteraction: value => {
                    if (root.player?.canSeek && root.player?.positionSupported)
                        root.player.position = value * root.player.length;
                }
            }

            StyledText {
                id: lengthLabel

                Layout.preferredWidth: timeMetrics.width
                text: Units.formatDuration(root.player?.length ?? -1)
                color: Colours.palette.m3onSurfaceVariant
                font: timeMetrics.font
                horizontalAlignment: Text.AlignHCenter
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Tokens.spacing.small

            IconButton {
                type: IconButton.Text
                icon: "shuffle"
                isRound: true
                shapeMorph: true
                checked: root.player?.shuffle ?? false
                font: Tokens.font.icon.medium
                disabled: !root.player?.shuffleSupported
                accessibleName: qsTr("Shuffle")
                onClicked: root.player.shuffle = !root.player?.shuffle
            }

            IconButton {
                type: IconButton.Text
                icon: "skip_previous"
                isRound: true
                shapeMorph: true
                font: Tokens.font.icon.large
                disabled: !root.player?.canGoPrevious
                accessibleName: qsTr("Previous")
                onClicked: root.player?.previous()
            }

            IconButton {
                type: IconButton.Filled
                icon: root.isPlaying ? "pause" : "play_arrow"
                animateIcon: true
                isRound: true
                shapeMorph: true
                font: Tokens.font.icon.large
                disabled: !root.player?.canTogglePlaying
                accessibleName: root.isPlaying ? qsTr("Pause") : qsTr("Play")
                onClicked: root.player?.togglePlaying()
            }

            IconButton {
                type: IconButton.Text
                icon: "skip_next"
                isRound: true
                shapeMorph: true
                font: Tokens.font.icon.large
                disabled: !root.player?.canGoNext
                accessibleName: qsTr("Next")
                onClicked: root.player?.next()
            }

            IconButton {
                type: IconButton.Text
                icon: root.player?.loopState === MprisLoopState.Track ? "repeat_one" : "repeat"
                isRound: true
                shapeMorph: true
                checked: root.player?.loopState === MprisLoopState.Track || root.player?.loopState === MprisLoopState.Playlist
                font: Tokens.font.icon.medium
                disabled: !root.player?.loopSupported
                accessibleName: qsTr("Repeat")
                onClicked: {
                    const state = root.player.loopState;
                    if (state === MprisLoopState.None)
                        root.player.loopState = MprisLoopState.Track;
                    else if (state === MprisLoopState.Track)
                        root.player.loopState = MprisLoopState.Playlist;
                    else
                        root.player.loopState = MprisLoopState.None;
                }
            }
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const step = GlobalConfig.services.audioIncrement || 0.05;
            if (event.angleDelta.y > 0)
                root.setVolumeLevel(root.currentVolume + step);
            else if (event.angleDelta.y < 0)
                root.setVolumeLevel(root.currentVolume - step);
        }
    }
    }

    component PlayerItem: MenuItem {
        required property MprisPlayer modelData

        icon: modelData === Players.active ? "check" : ""
        text: Players.getIdentity(modelData)
        activeIcon: "animated_images"
    }
}
