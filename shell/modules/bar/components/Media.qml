pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.components.controls
import qs.components.effects
import qs.components.images
import qs.services
import qs.modules.bar

// Now-playing card: a round progress badge, the track title and the player it
// comes from, with transport controls that stay put even when nothing plays.
StyledRect {
    id: root

    required property var popouts

    readonly property bool isHorizontal: Config.bar.position === "top" || Config.bar.position === "bottom"
    readonly property int barThickness: BarWidgets.barThickness
    readonly property MprisPlayer player: Players.sourcePlayer(Config.bar.media.excludedSources)

    readonly property int maxLen: Config.bar.media.maxTitleLength
    readonly property string rawTitle: player?.trackTitle || qsTr("Nothing playing")
    readonly property string trackTitle: rawTitle.length > maxLen ? rawTitle.substring(0, maxLen) + "…" : rawTitle
    readonly property string sourceName: player ? Players.getIdentity(root.player) : qsTr("No media")
    readonly property bool isPlaying: player?.isPlaying ?? false
    readonly property bool available: player !== null
    readonly property string artUrl: root.available ? Players.getArtUrl(root.player) : ""
    readonly property bool showTitle: Config.bar.media.showTitle
    readonly property real progress: (root.player?.length ?? 0) > 0 ? Math.min(1, Math.max(0, root.player.position / root.player.length)) : 0

    readonly property real circleSize: Math.max(22, root.barThickness - Tokens.padding.extraSmall * 2)
    readonly property int textMaxWidth: Math.round(root.maxLen * 6.2)
    readonly property font titleFont: Qt.font({
        family: Tokens.font.body.medium.family,
        pointSize: Tokens.font.body.medium.pointSize,
        weight: Font.DemiBold
    })
    // A notch under the body small size: two lines have to share the bar's
    // height, and the source line is the one that can give.
    readonly property font sourceFont: Qt.font({
        family: Tokens.font.body.small.family,
        pointSize: Math.max(8, Tokens.font.body.small.pointSize - 2),
        weight: Font.Normal
    })

    // Same scroll volume as the popout: matching PipeWire stream app volume,
    // the global sink when nothing is playing.
    readonly property PwNode playerStream: Audio.appStreams ? Players.playerStream(root.player, Audio) : null
    readonly property real currentVolume: (root.playerStream && root.playerStream.audio) ? root.playerStream.audio.volume : (root.playerStream ? Audio.getAppVolume(root.playerStream) : Audio.volume)

    function setVolumeLevel(v: real): void {
        Players.setPlayerVolume(root.player, root.playerStream, Audio, v);
    }

    implicitWidth: root.isHorizontal ? contentLayout.implicitWidth + Tokens.padding.medium * 2 : root.barThickness
    implicitHeight: root.isHorizontal ? root.barThickness : contentLayout.implicitHeight + Tokens.padding.medium * 2

    color: Qt.alpha(Colours.tPalette.m3surfaceContainer, Config.bar.media.background ? Config.bar.widgetBackgroundOpacity : 0)
    radius: Config.bar.roundedWidgets ? Tokens.rounding.small : Tokens.rounding.full

    // MPRIS players only publish position changes on request; without this the
    // ring would stay frozen while the track plays.
    Timer {
        running: root.visible && root.isPlaying
        interval: GlobalConfig.dashboard.mediaUpdateInterval
        triggeredOnStart: true
        repeat: true
        onTriggered: root.player?.positionChanged()
    }

    // Below the card so the transport buttons keep their own clicks; clicks on
    // the rest of the card still open the popout.
    PopoutMouseArea {
        target: root
        popouts: root.popouts
        isHorizontal: root.isHorizontal
        popoutName: "media"
        contextName: "mediacontext"
    }

    GridLayout {
        id: contentLayout

        anchors.centerIn: parent
        flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
        rowSpacing: Tokens.spacing.small
        columnSpacing: Tokens.spacing.small

        Item {
            id: progressBadge

            implicitWidth: root.circleSize
            implicitHeight: root.circleSize
            Layout.alignment: Qt.AlignCenter

            Rectangle {
                id: circle

                anchors.centerIn: parent
                width: parent.width - ring.strokeWidth * 2 - Tokens.padding.extraSmall
                height: width
                radius: Tokens.rounding.full
                color: Colours.palette.m3surfaceContainerHighest

                Item {
                    id: coverClip

                    anchors.fill: parent
                    visible: root.artUrl !== ""

                    layer.enabled: true
                    layer.effect: Mask {
                        maskSource: coverMask

                        Rectangle {
                            id: coverMask

                            layer.enabled: true
                            visible: false
                            implicitWidth: coverClip.width
                            implicitHeight: coverClip.height
                            radius: coverClip.width / 2
                        }
                    }

                    FadeImage {
                        // Overscan so the square art still covers the circle once
                        // it starts spinning.
                        anchors.centerIn: parent
                        width: coverClip.width * 1.4143
                        height: width
                        source: root.artUrl

                        NumberAnimation on rotation {
                            running: root.visible && root.isPlaying && root.artUrl !== "" && Tokens.anim.enabled
                            from: 0
                            to: 360
                            duration: 24000
                            loops: Animation.Infinite
                        }
                    }
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    visible: root.artUrl === ""
                    text: root.isPlaying ? "graphic_eq" : "music_note"
                    color: root.available ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    fontStyle: Tokens.font.icon.builders.medium.scale(root.circleSize / 34).build()
                }
            }

            CircularProgress {
                id: ring

                anchors.fill: parent
                implicitSize: parent.width
                padding: 0
                strokeWidth: Math.max(2, Math.round(root.circleSize * 0.09))
                value: root.progress
                fgColour: Colours.palette.m3primary
                bgColour: Qt.alpha(Colours.palette.m3outlineVariant, 0.25)
                hasEndIndicator: false
            }
        }

        TextMetrics {
            id: titleMetrics

            font: root.titleFont
            text: root.trackTitle
        }

        TextMetrics {
            id: sourceMetrics

            font: root.sourceFont
            text: root.sourceName
        }

        ColumnLayout {
            id: textColumn

            readonly property real textWidth: Math.min(root.textMaxWidth, Math.max(titleMetrics.advanceWidth, sourceMetrics.advanceWidth))

            visible: root.isHorizontal && root.showTitle
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: visible ? textWidth : 0
            Layout.maximumWidth: visible ? textWidth : 0
            spacing: 0

            StyledText {
                id: titleText

                Layout.fillWidth: true
                text: root.trackTitle
                font: root.titleFont
                color: Colours.palette.m3onSurface
                elide: Text.ElideRight
                animate: true
            }

            StyledText {
                id: sourceText

                Layout.fillWidth: true
                text: root.sourceName
                font: root.sourceFont
                color: Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
                animate: true
            }
        }

        GridLayout {
            visible: Config.bar.media.showControls
            Layout.alignment: Qt.AlignCenter
            flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
            rowSpacing: 0
            columnSpacing: 0

            IconButton {
                type: IconButton.Text
                icon: "skip_previous"
                font: Tokens.font.icon.small
                disabled: !root.player?.canGoPrevious
                accessibleName: qsTr("Previous")
                onClicked: root.player?.previous()
            }

            IconButton {
                type: IconButton.Text
                icon: root.isPlaying ? "pause" : "play_arrow"
                animateIcon: true
                font: Tokens.font.icon.small
                disabled: !root.player?.canTogglePlaying
                accessibleName: root.isPlaying ? qsTr("Pause") : qsTr("Play")
                onClicked: root.player?.togglePlaying()
            }

            IconButton {
                type: IconButton.Text
                icon: "skip_next"
                font: Tokens.font.icon.small
                disabled: !root.player?.canGoNext
                accessibleName: qsTr("Next")
                onClicked: root.player?.next()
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
