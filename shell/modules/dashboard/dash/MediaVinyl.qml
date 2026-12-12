pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import Caelestia.Config
import qs.components
import qs.components.images
import qs.services

// A spinning record for the dashboard's media widget. The album art sits on the
// label in the middle, the way the background visualiser's vinyl mode draws it.
Item {
    id: root

    // Defaults to the active player, so the dashboard renders exactly as before;
    // embedders pass their filtered player instead.
    property MprisPlayer player: Players.active

    readonly property string artUrl: Players.getArtUrl(root.player)
    readonly property bool isPlaying: root.player?.isPlaying ?? false

    Item {
        id: disc

        anchors.centerIn: parent
        width: Math.min(root.width, root.height)
        height: width

        Item {
            id: spin

            anchors.fill: parent

            NumberAnimation on rotation {
                running: root.visible && root.isPlaying && Tokens.anim.enabled
                from: 0
                to: 360
                duration: 16000
                loops: Animation.Infinite
            }

            Rectangle {
                anchors.fill: parent
                radius: Tokens.rounding.full
                color: Colours.palette.m3surfaceContainerHighest
                border.width: Math.max(1, Math.round(disc.width * 0.01))
                border.color: Qt.alpha(Colours.palette.m3outline, 0.5)
            }

            Repeater {
                model: 5

                Rectangle {
                    required property int index

                    anchors.centerIn: parent
                    width: disc.width * (0.61 + index * 0.065)
                    height: width
                    radius: Tokens.rounding.full
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.alpha(Colours.palette.m3outline, 0.28)
                }
            }

            StyledClippingRect {
                anchors.centerIn: parent
                width: disc.width * 0.42
                height: width
                radius: Tokens.rounding.full
                color: Colours.palette.m3primaryContainer

                MaterialIcon {
                    anchors.centerIn: parent
                    visible: art.status !== Image.Ready
                    text: "music_note"
                    color: Colours.palette.m3onPrimaryContainer
                    fontStyle: Tokens.font.icon.builders.large.scale(Math.max(0.5, disc.width / 220)).build()
                }

                FadeImage {
                    id: art

                    anchors.fill: parent
                    // Fill the round label with the middle of the cover. Album art
                    // that ships with a border or padding (e.g. Spotify's square
                    // artwork with black bars) is cropped away by the clip.
                    scale: 1.36
                    source: root.artUrl
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: Math.max(4, Math.round(disc.width * 0.035))
                height: width
                radius: Tokens.rounding.full
                color: Colours.palette.m3surfaceContainer
                border.width: 1
                border.color: Qt.alpha(Colours.palette.m3outline, 0.6)
            }
        }
    }
}
