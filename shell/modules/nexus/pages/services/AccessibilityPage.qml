pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus
import qs.modules.nexus.common

PageBase {
    id: root

    /// The KWin effects this page offers, as data: adding one is a row here rather than
    /// a fourth near-identical toggle.
    readonly property var effectRows: [
        {
            id: "zoom",
            label: qsTr("Magnifier"),
            subtext: qsTr("Load KWin's zoom effect (Meta+= by default)")
        },
        {
            id: "invert",
            label: qsTr("Invert colours"),
            subtext: qsTr("Load KWin's colour inversion effect")
        },
        {
            id: "colorblindnesscorrection",
            label: qsTr("Colour filters"),
            subtext: qsTr("Load KWin's colour blindness correction effect")
        }
    ]

    function systemTextStatus(): string {
        if (!Accessibility.followSystem)
            return qsTr("The shell has its own scale, so KDE's text size does not reach it");
        if (Accessibility.systemPointSize > 0)
            return qsTr("KDE's text is %1 pt, so the shell follows at %2%").arg(Accessibility.systemPointSize).arg(Math.round(Accessibility.systemScale * 100));

        return qsTr("KDE is using its default text size, so the shell stays at 100%");
    }

    title: qsTr("Accessibility")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SettingsSection {
            title: qsTr("Text")
            description: qsTr("KDE owns text size. The shell follows it, so setting it twice would only let the two disagree.")

            NavRow {
                icon: "font_download"
                label: qsTr("KDE text size")
                status: root.systemTextStatus()
                onClicked: Launch.kcm("kcm_fonts")
            }

            NavRow {
                icon: "format_size"
                label: qsTr("Shell font scale")
                status: qsTr("Only the shell, on top of KDE's text size")
                onClicked: root.nState.goToSubPage(PageRegistry.indexForKey("typography"), "typography")
            }
        }

        SettingsSection {
            title: qsTr("Motion")

            ToggleRow {
                text: qsTr("Reduce motion")
                subtext: qsTr("Land every animation immediately instead of animating it")
                reset: ({ node: GlobalConfig.appearance.anim, setting: "enabled" })
                checked: !GlobalConfig.appearance.anim.enabled
                onToggled: {
                    GlobalConfig.appearance.anim.enabled = !checked;
                    GlobalConfig.save();
                }
            }
        }

        SettingsSection {
            title: qsTr("Screen")
            description: qsTr("These load KWin's effects. Their shortcuts and the filter itself are set in System Settings, so they keep working outside the shell.")

            Repeater {
                model: root.effectRows

                delegate: ToggleRow {
                    required property var modelData

                    text: modelData.label
                    subtext: modelData.subtext
                    checked: Accessibility.isEffectLoaded(modelData.id)
                    onToggled: Accessibility.setEffect(modelData.id, checked)
                }
            }

            NavRow {
                icon: "open_in_new"
                label: qsTr("KDE accessibility settings")
                status: qsTr("Zoom, filters, and their shortcuts")
                onClicked: Launch.kcm("kcm_access")
            }
        }

        SettingsSection {
            title: qsTr("Screen reader")

            ConnectedRect {
                Layout.fillWidth: true
                implicitHeight: readerRow.implicitHeight + Tokens.padding.medium * 2

                RowLayout {
                    id: readerRow

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.largeIncreased
                    spacing: Tokens.spacing.medium

                    StyledText {
                        Layout.fillWidth: true
                        text: Accessibility.screenReaderInstalled ? qsTr("Orca is installed") : qsTr("Orca is not installed. Install the orca package to use it")
                        color: Accessibility.screenReaderInstalled ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3error
                        font: NexusStyle.secondaryFont
                        elide: Text.ElideRight
                    }

                    TextButton {
                        text: qsTr("Start Orca")
                        type: Accessibility.screenReaderInstalled ? TextButton.Filled : TextButton.Tonal
                        enabled: Accessibility.screenReaderInstalled
                        onClicked: Accessibility.startScreenReader()
                    }
                }
            }
        }
    }
}
