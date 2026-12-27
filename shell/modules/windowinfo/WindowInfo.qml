import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.Port
import qs.components
import qs.services

StyledRect {
    id: root

    property string clientAddress: ""
    property var client: {
        const wins = DesktopPort.windows.windowList;
        if (wins.length > 0) {
            if (clientAddress !== "") {
                for (let i = 0; i < wins.length; ++i) {
                    if (wins[i].address === clientAddress) {
                        return wins[i];
                    }
                }
            } else {
                const active = DesktopPort.windows.activeWindow;
                if (active?.address) {
                    for (let i = 0; i < wins.length; ++i) {
                        if (wins[i].address === active.address) {
                            return wins[i];
                        }
                    }
                }
            }
        }
        return null;
    }

    signal closeRequested()

    color: Colours.palette.m3surfaceContainer
    radius: Tokens.rounding.large
    clip: true
    implicitWidth: 1100
    implicitHeight: 650

    RowLayout {
        id: child

        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        Preview {
            client: root.client
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        ColumnLayout {
            spacing: Tokens.spacing.medium

            Details {
                client: root.client
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
            Buttons {
                id: buttons

                client: root.client
                onCloseRequested: root.closeRequested()
                Layout.fillWidth: true
            }
            Layout.preferredWidth: 420
            Layout.fillHeight: true
        }
    }
}
