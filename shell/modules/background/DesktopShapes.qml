pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.services
import qs.modules.dashboard.dash as Dash
import "MusicScene.js" as MusicScene

Item {
    id: root

    property var frame: null
    property var controller: null
    readonly property bool immersiveMusic: Config.background.visualiser.enabled && Config.background.visualiser.immersiveMusic
        && MusicScene.usesBuiltIn(Config.background.visualiser.engine, Config.background.wallpaperEnabled, PlasmaWidgets.hasVisualizer, Config.background.disableQuickshellDesktop)
    readonly property bool circularBars: immersiveMusic
    readonly property bool recordMode: immersiveMusic && Config.background.visualiser.vinylRecord
    readonly property bool musicParticles: immersiveMusic && !recordMode
    property ShellScreen screen: controller?.screenData ?? null
    property Item wallpaper: controller?.wallpaper ?? null
    property real absX: (controller?.gridOrigin.x ?? 0) + (frame?.x ?? 0)
    property real absY: (controller?.gridOrigin.y ?? 0) + (frame?.y ?? 0)

    property real shapesScale: frame ? Math.min(frame.width / 220, frame.height / 220) : 1
    readonly property bool autoHide: Config.background.desktopShapes.autoHide
    readonly property bool windowHidesShapes: Kwin.windowHidesDesktopWidgets(root.screen ? root.screen.name : "", false)
    readonly property bool shouldHide: autoHide && windowHidesShapes
    readonly property bool isPlaying: Players.active?.isPlaying ?? false


    implicitWidth: 220 * root.shapesScale
    implicitHeight: 220 * root.shapesScale
    width: frame ? frame.width : implicitWidth
    height: frame ? frame.height : implicitHeight

    opacity: ((root.isPlaying || (root.recordMode && Players.active)) && !root.shouldHide) ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        Anim {
            type: Anim.SlowEffects
        }
    }

    Behavior on shapesScale {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Behavior on implicitWidth {
        Anim {
            type: Anim.StandardSmall
        }
    }

    Behavior on implicitHeight {
        Anim {
            type: Anim.StandardSmall
        }
    }

    Dash.MediaShapes {
        id: shapes

        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height) * (root.circularBars ? 0.70 : 0.92)
        height: width
        visible: !root.recordMode && root.visible && (!root.immersiveMusic || !root.windowHidesShapes)
        active: !root.recordMode && root.visible && root.isPlaying && (!root.immersiveMusic || !root.windowHidesShapes)
    }

    // A record and its tonearm replace the media shape in this optional style.
    Item {
        id: recordPlayer

        readonly property string artwork: recordPlayer.visible ? Players.getArtUrl(Players.active) : ""
        property int visibleArtwork: -1

        function loadArtwork(): void {
            if (!artwork) {
                visibleArtwork = -1;
                return;
            }
            const next = visibleArtwork === 0 ? artB : artA;
            next.source = artwork;
            if (next.status === Image.Ready)
                visibleArtwork = next === artA ? 0 : 1;
            else if (next.status === Image.Error)
                visibleArtwork = -1;
        }

        anchors.centerIn: parent
        width: Math.min(root.width, root.height) * 0.72
        height: width
        visible: root.recordMode && root.visible && !root.windowHidesShapes
        onArtworkChanged: loadArtwork()
        Component.onCompleted: loadArtwork()

        Item {
            id: spinningRecord

            // One frame callback moves the record; it stops after the deceleration.
            property real spinSpeed: recordPlayer.visible && root.isPlaying && Tokens.anim.enabled ? 40 : 0

            anchors.centerIn: parent
            width: parent.width * 0.92
            height: width

            Behavior on spinSpeed {
                NumberAnimation { duration: Tokens.anim.enabled ? 1100 : 0; easing.type: Easing.InOutQuad }
            }
            FrameAnimation {
                running: recordPlayer.visible && Tokens.anim.enabled && (root.isPlaying || spinningRecord.spinSpeed > 0.01)
                onTriggered: spinningRecord.rotation = (spinningRecord.rotation + spinningRecord.spinSpeed * frameTime) % 360
            }
            Rectangle {
                anchors.fill: parent
                radius: Tokens.rounding.full
                color: "#16191e"
                border.width: 2
                border.color: "#52606a"
            }
            Repeater {
                model: 5

                Rectangle {
                    required property int index

                    anchors.centerIn: parent
                    width: spinningRecord.width * (0.61 + index * 0.065)
                    height: width
                    radius: Tokens.rounding.full
                    color: "transparent"
                    border.width: 1
                    border.color: "#48515a"
                    opacity: 0.45
                }
            }
            StyledClippingRect {
                anchors.centerIn: parent
                width: parent.width * 0.56
                height: width
                radius: Tokens.rounding.full
                color: Colours.palette.m3primaryContainer
                // Both images are clipped by the label; only the incoming image
                // is loaded when the track changes.

                Repeater {
                    model: 2

                    Rectangle {
                        required property int index

                        anchors.centerIn: parent
                        width: parent.width * (index === 0 ? 0.86 : 0.68)
                        height: width
                        radius: Tokens.rounding.full
                        color: "transparent"
                        border.width: 1
                        border.color: Colours.palette.m3onPrimaryContainer
                        opacity: 0.28
                    }
                }
                Text {
                    anchors.centerIn: parent
                    text: "♫"
                    color: Colours.palette.m3onPrimaryContainer
                    font.pixelSize: parent.width * 0.42
                }
                Image {
                    id: artA

                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 256
                    sourceSize.height: 256
                    opacity: recordPlayer.visibleArtwork === 0 ? 1 : 0
                    onStatusChanged: {
                        if (String(source) === recordPlayer.artwork) {
                            if (status === Image.Ready) recordPlayer.visibleArtwork = 0;
                            else if (status === Image.Error) recordPlayer.visibleArtwork = -1;
                        }
                    }

                    Behavior on opacity { NumberAnimation { duration: Tokens.anim.enabled ? 350 : 0 } }
                }
                Image {
                    id: artB

                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 256
                    sourceSize.height: 256
                    opacity: recordPlayer.visibleArtwork === 1 ? 1 : 0
                    onStatusChanged: {
                        if (String(source) === recordPlayer.artwork) {
                            if (status === Image.Ready) recordPlayer.visibleArtwork = 1;
                            else if (status === Image.Error) recordPlayer.visibleArtwork = -1;
                        }
                    }

                    Behavior on opacity { NumberAnimation { duration: Tokens.anim.enabled ? 350 : 0 } }
                }
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(4, parent.width * 0.035)
                height: width
                radius: Tokens.rounding.full
                color: "#e2e4e6"
                border.width: 1
                border.color: "#44474b"
            }
        }

        Rectangle {
            anchors.centerIn: spinningRecord
            width: spinningRecord.width * 0.33
            height: width
            radius: Tokens.rounding.full
            color: "#b01a2026"
            opacity: recordMouse.containsMouse && recordMouse.enabled ? 1 : 0
            visible: opacity > 0

            Behavior on opacity { NumberAnimation { duration: Tokens.anim.enabled ? 160 : 0 } }
            Text {
                anchors.centerIn: parent
                text: root.isPlaying ? "Ⅱ" : "▶"
                color: "white"
                font.pixelSize: parent.width * 0.52
                font.bold: true
            }
        }

        MouseArea {
            id: recordMouse

            anchors.fill: spinningRecord
            enabled: recordPlayer.visible && !(root.controller?.widgetEditMode ?? false) && (Players.active?.canTogglePlaying ?? false)
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Players.active?.togglePlaying()
        }

        Item {
            id: tonearm

            x: parent.width * 0.82
            y: parent.height * 0.09
            width: parent.width * 0.12
            height: parent.height * 0.56
            transformOrigin: Item.Top
            rotation: root.isPlaying ? 20 : -18

            Behavior on rotation {
                NumberAnimation { duration: Tokens.anim.enabled ? 650 : 0; easing.type: Easing.InOutCubic }
            }
            Rectangle {
                x: (parent.width - width) / 2
                y: parent.height * 0.04
                width: Math.max(3, parent.width * 0.22)
                height: parent.height * 0.86
                radius: Tokens.rounding.full
                color: "#d5d9dc"
                border.color: "#62686c"
                border.width: 1
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.79
                width: parent.width * 0.65
                height: parent.height * 0.19
                radius: width * 0.2
                color: "#292f36"
                border.color: "#aeb4b8"
                border.width: 1
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: -width * 0.2
                width: parent.width * 0.75
                height: width
                radius: Tokens.rounding.full
                color: "#afb7bd"
                border.color: "#50565b"
                border.width: 2
            }
        }
    }

    Loader {
        active: root.circularBars && root.visible && root.isPlaying && !root.windowHidesShapes
        sourceComponent: ServiceRef { service: Audio.cava }
    }

    // All bars share a single update timer and the existing Cava subscription.
    Item {
        id: circularSpectrum

        readonly property real baseSize: Math.min(root.width, root.height)
        readonly property int barCount: 72
        property var displayed: []
        readonly property color spectrumColor: Qt.alpha(Colours.palette.m3primary, 0.9)

        function advance(): void {
            const values = Audio.cava?.values ?? [];
            const next = [];
            let changed = false;
            for (let i = 0; i < barCount; i++) {
                const value = values.length ? Math.max(0, Math.min(1, values[Math.floor(i * values.length / barCount)] ?? 0)) : 0;
                const target = Math.pow(value, 1.45);
                const old = displayed[i] ?? 0;
                const current = old + (target - old) * (target > old ? 0.7 : 0.32);
                next.push(current);
                if (Math.abs(current - old) > 0.001)
                    changed = true;
            }
            if (changed)
                displayed = next;
        }

        anchors.centerIn: parent
        width: baseSize
        height: width
        visible: root.circularBars && root.visible && !root.windowHidesShapes

        Repeater {
            model: circularSpectrum.visible ? circularSpectrum.barCount : 0

            delegate: Item {
                id: spoke

                required property int index

                anchors.fill: circularSpectrum
                rotation: index * 360 / circularSpectrum.barCount

                Rectangle {
                    width: Math.max(2, circularSpectrum.baseSize * 0.015)
                    height: Math.max(3, circularSpectrum.baseSize * (0.015 + (circularSpectrum.displayed[spoke.index] ?? 0) * 0.85))
                    radius: Tokens.rounding.full
                    x: (parent.width - width) / 2
                    // Maximum orb radius is 0.70 * 0.82 * 1.45 / 2 = 0.416.
                    y: parent.height / 2 - circularSpectrum.baseSize * 0.45 - height
                    color: circularSpectrum.spectrumColor
                }
            }
        }

        Timer {
            interval: 33
            repeat: true
            running: circularSpectrum.visible && root.isPlaying && Tokens.anim.enabled
            onTriggered: circularSpectrum.advance()
        }
    }

    Item {
        id: particles

        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height)
        height: width
        visible: root.musicParticles && root.visible && !root.windowHidesShapes

        NumberAnimation on rotation {
            from: 0
            to: 360
            duration: 36000
            loops: Animation.Infinite
            running: particles.visible && root.isPlaying && Tokens.anim.enabled
        }

        Repeater {
            model: particles.visible ? 16 : 0

            delegate: Rectangle {
                required property int index
                readonly property var values: Audio.cava?.values ?? []
                readonly property real level: values.length > 0 ? Math.max(0, Math.min(1, values[Math.floor(index * values.length / 16)] ?? 0)) : 0
                readonly property real angle: index * 2.399963
                readonly property real distance: particles.width * (0.38 + (index % 3) * 0.035)

                width: Math.max(2, particles.width * (0.012 + level * 0.012))
                height: width
                radius: Tokens.rounding.full
                x: particles.width / 2 + Math.cos(angle) * distance - width / 2
                y: particles.height / 2 + Math.sin(angle) * distance - height / 2
                opacity: 0.25 + level * 0.6
                color: index % 2 ? Colours.palette.m3secondary : Colours.palette.m3primary

                Behavior on opacity {
                    Anim { type: Anim.FastEffects }
                }
            }
        }
    }
}
