pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia

Item {
    id: root

    property url source
    property int fillMode: VideoOutput.PreserveAspectFit
    property real playbackRate: 1.0
    readonly property alias playing: player.playing

    AudioOutput {
        id: audioOut

        muted: true
    }

    VideoOutput {
        id: videoOut

        anchors.fill: parent
        fillMode: root.fillMode
    }

    MediaPlayer {
        id: player

        source: root.source
        videoOutput: videoOut
        audioOutput: audioOut
        autoPlay: true
        loops: MediaPlayer.Infinite
        playbackRate: root.playbackRate
    }
}
