pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.components.effects
import qs.components.images
import qs.services

Item {
    id: root

    required property bool available
    required property bool isPlaying
    required property string artUrl

    property real scaleOffset: 1.0
    property real coverSize: 188 * root.scaleOffset
    readonly property real vinylOffset: Math.round(root.coverSize * 0.5)

    implicitWidth: root.coverSize + root.vinylOffset
    implicitHeight: root.coverSize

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
                running: root.visible && root.isPlaying && Tokens.anim.enabled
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
                    anchors.centerIn: parent
                    width: labelClip.width * 1.4143
                    height: width
                    source: root.artUrl
                }
            }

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
                radius: Tokens.rounding.small * root.scaleOffset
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
            fontStyle: Tokens.font.icon.builders.large.scale(1.6 * root.scaleOffset).build()
        }

        FadeImage {
            anchors.fill: parent
            source: root.artUrl
        }
    }
}
