pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.components.filedialog
import qs.services
import qs.utils
import qs.modules.bar
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).bar : GlobalConfig.bar

    readonly property list<MenuItem> modeItems: [
        MenuItem { text: qsTr("Time of day"); icon: "schedule" },
        MenuItem { text: qsTr("Slideshow"); icon: "slideshow" }
    ]
    readonly property list<string> mediaFilters: [
        "gif", "webp", "png", "jpg", "jpeg", "svg", "mp4", "webm", "mkv", "mov", "avi"
    ]

    function formatHour(h: int): string {
        if (Units.twelveHourClock) {
            const period = h >= 12 ? qsTr("PM") : qsTr("AM");
            const hour12 = (h % 12 === 0) ? 12 : (h % 12);
            return `${hour12}:00 ${period}`;
        }
        return `${h < 10 ? "0" + h : h}:00`;
    }

    function resetToDefaults(): void {
        const bar = root.cfg;
        const popouts = root.cfg.popouts;
        bar.resetOption("greeter");
        popouts.resetOption("greeter");
        GlobalConfig.save();
    }

    title: qsTr("Greeter")
    isSubPage: true
    scrollable: true
    headerActions: [
        IconTextButton {
            text: qsTr("Reset Defaults")
            icon: "restart_alt"
            type: TextButton.Tonal
            onClicked: root.resetToDefaults()
        }
    ]

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
            extraNodes: [root.cfg.greeter, root.cfg.popouts]
        }

        SettingsSection {
            title: qsTr("General Settings")

            ToggleRow {
                text: qsTr("Enable component")
                checked: BarPlacements.placementOf("greeter", monitorTarget.targetScreen) !== "off"
                reset: ({
                    customGet: () => BarPlacements.placementOf("greeter", monitorTarget.targetScreen) !== "off",
                    customDef: true,
                    customSet: v => {
                        BarPlacements.setShown("greeter", v, monitorTarget.targetScreen);
                        GlobalConfig.save();
                    }
                })
                onToggled: {
                    BarPlacements.setShown("greeter", checked, monitorTarget.targetScreen);
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                text: qsTr("Inverted")
                enabled: BarPlacements.placementOf("greeter", monitorTarget.targetScreen) !== "off"
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.greeter, setting: "inverted" })
                checked: root.cfg.greeter?.inverted ?? false
                onToggled: {
                    root.cfg.greeter.inverted = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                last: !(root.cfg.popouts?.greeter ?? true)
                text: qsTr("Enable popout")
                enabled: BarPlacements.placementOf("greeter", monitorTarget.targetScreen) !== "off"
                subtext: qsTr("Show a popout panel for the greeter")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.popouts, setting: "greeter" })
                checked: root.cfg.popouts?.greeter ?? true
                onToggled: {
                    root.cfg.popouts.greeter = checked;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                enabled: BarPlacements.placementOf("greeter", monitorTarget.targetScreen) !== "off" && (root.cfg.popouts?.greeter ?? true)
                opacity: enabled ? 1 : 0.5
                text: qsTr("Open on hover")
                subtext: qsTr("Open popout on hover instead of on click")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.greeter, setting: "showOnHover" })
                checked: root.cfg.greeter?.showOnHover ?? true
                onToggled: {
                    root.cfg.greeter.showOnHover = checked;
                    GlobalConfig.save();
                }
            }
        }

        SettingsSection {
            title: qsTr("Animation Mechanism")
            enabled: BarPlacements.placementOf("greeter", monitorTarget.targetScreen) !== "off"
            disabledReason: qsTr("Turn on Enable component above to change these.")

            SelectRow {
                label: qsTr("Mode")
                subtext: qsTr("Switch media according to time of day or cycle through a slideshow")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.greeter, setting: "mode" })
                menuItems: root.modeItems
                active: (root.cfg.greeter?.mode === "slideshow") ? root.modeItems[1] : root.modeItems[0]
                onSelected: item => {
                    root.cfg.greeter.mode = (item === root.modeItems[1]) ? "slideshow" : "timeOfDay";
                    GlobalConfig.save();
                }
            }
        }

        SettingsSection {
            title: qsTr("Time of Day Periods & Media")
            visible: (root.cfg.greeter?.mode ?? "timeOfDay") !== "slideshow"
            enabled: BarPlacements.placementOf("greeter", monitorTarget.targetScreen) !== "off"

            NavRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") !== "slideshow"
                icon: "wb_twilight"
                label: qsTr("Morning Media")
                status: root.cfg.greeter?.morningGif ? root.cfg.greeter.morningGif.split("/").pop() : qsTr("Not set")
                onClicked: morningDialog.open()

                FileDialog {
                    id: morningDialog

                    title: qsTr("Morning media")
                    filterLabel: qsTr("Multimedia files (Images, GIFs, Videos)")
                    filters: root.mediaFilters
                    onAccepted: path => {
                        root.cfg.greeter.morningGif = path;
                        GlobalConfig.save();
                    }
                }
            }

            StepperRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") !== "slideshow"
                label: qsTr("Morning start time")
                subtext: root.formatHour(root.cfg.greeter?.morningStart ?? 5)
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.greeter, setting: "morningStart" })
                value: root.cfg.greeter?.morningStart ?? 5
                from: 0
                to: 23
                stepSize: 1
                onMoved: v => {
                    root.cfg.greeter.morningStart = Math.round(v);
                    GlobalConfig.save();
                }
            }

            TextFieldRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") !== "slideshow"
                label: qsTr("Morning greeting")
                placeholderText: qsTr("Good Morning")
                value: root.cfg.greeter?.morningText || ""
                onEditingFinished: text => {
                    root.cfg.greeter.morningText = text;
                    GlobalConfig.save();
                }
            }

            NavRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") !== "slideshow"
                icon: "light_mode"
                label: qsTr("Afternoon Media")
                status: root.cfg.greeter?.afternoonGif ? root.cfg.greeter.afternoonGif.split("/").pop() : qsTr("Not set")
                onClicked: afternoonDialog.open()

                FileDialog {
                    id: afternoonDialog

                    title: qsTr("Afternoon media")
                    filterLabel: qsTr("Multimedia files (Images, GIFs, Videos)")
                    filters: root.mediaFilters
                    onAccepted: path => {
                        root.cfg.greeter.afternoonGif = path;
                        GlobalConfig.save();
                    }
                }
            }

            StepperRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") !== "slideshow"
                label: qsTr("Afternoon start time")
                subtext: root.formatHour(root.cfg.greeter?.afternoonStart ?? 12)
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.greeter, setting: "afternoonStart" })
                value: root.cfg.greeter?.afternoonStart ?? 12
                from: 0
                to: 23
                stepSize: 1
                onMoved: v => {
                    root.cfg.greeter.afternoonStart = Math.round(v);
                    GlobalConfig.save();
                }
            }

            TextFieldRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") !== "slideshow"
                label: qsTr("Afternoon greeting")
                placeholderText: qsTr("Good Afternoon")
                value: root.cfg.greeter?.afternoonText || ""
                onEditingFinished: text => {
                    root.cfg.greeter.afternoonText = text;
                    GlobalConfig.save();
                }
            }

            NavRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") !== "slideshow"
                icon: "wb_twilight"
                label: qsTr("Evening Media")
                status: root.cfg.greeter?.eveningGif ? root.cfg.greeter.eveningGif.split("/").pop() : qsTr("Not set")
                onClicked: eveningDialog.open()

                FileDialog {
                    id: eveningDialog

                    title: qsTr("Evening media")
                    filterLabel: qsTr("Multimedia files (Images, GIFs, Videos)")
                    filters: root.mediaFilters
                    onAccepted: path => {
                        root.cfg.greeter.eveningGif = path;
                        GlobalConfig.save();
                    }
                }
            }

            StepperRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") !== "slideshow"
                label: qsTr("Evening start time")
                subtext: root.formatHour(root.cfg.greeter?.eveningStart ?? 17)
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.greeter, setting: "eveningStart" })
                value: root.cfg.greeter?.eveningStart ?? 17
                from: 0
                to: 23
                stepSize: 1
                onMoved: v => {
                    root.cfg.greeter.eveningStart = Math.round(v);
                    GlobalConfig.save();
                }
            }

            TextFieldRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") !== "slideshow"
                label: qsTr("Evening greeting")
                placeholderText: qsTr("Good Evening")
                value: root.cfg.greeter?.eveningText || ""
                onEditingFinished: text => {
                    root.cfg.greeter.eveningText = text;
                    GlobalConfig.save();
                }
            }

            NavRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") !== "slideshow"
                icon: "bedtime"
                label: qsTr("Night Media")
                status: root.cfg.greeter?.nightGif ? root.cfg.greeter.nightGif.split("/").pop() : qsTr("Not set")
                onClicked: nightDialog.open()

                FileDialog {
                    id: nightDialog

                    title: qsTr("Night media")
                    filterLabel: qsTr("Multimedia files (Images, GIFs, Videos)")
                    filters: root.mediaFilters
                    onAccepted: path => {
                        root.cfg.greeter.nightGif = path;
                        GlobalConfig.save();
                    }
                }
            }

            StepperRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") !== "slideshow"
                label: qsTr("Night start time")
                subtext: root.formatHour(root.cfg.greeter?.nightStart ?? 20)
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.greeter, setting: "nightStart" })
                value: root.cfg.greeter?.nightStart ?? 20
                from: 0
                to: 23
                stepSize: 1
                onMoved: v => {
                    root.cfg.greeter.nightStart = Math.round(v);
                    GlobalConfig.save();
                }
            }

            TextFieldRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") !== "slideshow"
                label: qsTr("Night greeting")
                placeholderText: qsTr("Good Night")
                value: root.cfg.greeter?.nightText || ""
                onEditingFinished: text => {
                    root.cfg.greeter.nightText = text;
                    GlobalConfig.save();
                }
            }
        }

        SettingsSection {
            title: qsTr("Slideshow timing & order")
            visible: (root.cfg.greeter?.mode ?? "timeOfDay") === "slideshow"
            enabled: BarPlacements.placementOf("greeter", monitorTarget.targetScreen) !== "off"

            StepperRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") === "slideshow"
                label: qsTr("Slide interval")
                subtext: qsTr("%1 seconds").arg(Math.round(root.cfg.greeter?.slideshowInterval ?? 60))
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.greeter, setting: "slideshowInterval" })
                value: root.cfg.greeter?.slideshowInterval ?? 60
                from: 5
                to: 3600
                stepSize: 5
                onMoved: v => {
                    root.cfg.greeter.slideshowInterval = v;
                    GlobalConfig.save();
                }
            }

            ToggleRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") === "slideshow"
                text: qsTr("Random shuffle")
                subtext: qsTr("Pick random media instead of cycling sequentially")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg.greeter, setting: "slideshowRandom" })
                checked: root.cfg.greeter?.slideshowRandom ?? false
                onToggled: {
                    root.cfg.greeter.slideshowRandom = checked;
                    GlobalConfig.save();
                }
            }

            TextFieldRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") === "slideshow"
                label: qsTr("Slideshow greeting")
                subtext: qsTr("Custom text in the bar; supports {user}")
                placeholderText: qsTr("Blank for defaults")
                value: root.cfg.greeter?.slideshowText || ""
                onEditingFinished: text => {
                    root.cfg.greeter.slideshowText = text;
                    GlobalConfig.save();
                }
            }

            TextFieldRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") === "slideshow"
                label: qsTr("Slideshow greeting icon")
                subtext: qsTr("Material icon name for the bar widget")
                placeholderText: qsTr("Blank for defaults")
                value: root.cfg.greeter?.slideshowIcon || ""
                onEditingFinished: text => {
                    root.cfg.greeter.slideshowIcon = text;
                    GlobalConfig.save();
                }
            }
        }

        SettingsSection {
            title: qsTr("Slideshow Folders")
            visible: (root.cfg.greeter?.mode ?? "timeOfDay") === "slideshow"
            enabled: BarPlacements.placementOf("greeter", monitorTarget.targetScreen) !== "off"

            NavRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") === "slideshow"
                last: (root.cfg.greeter?.slideshowFolders || []).length === 0
                icon: "create_new_folder"
                label: qsTr("Add media folder")
                status: qsTr("Select a folder containing images, GIFs, or videos")
                onClicked: addFolderDialog.open()

                FileDialog {
                    id: addFolderDialog

                    title: qsTr("Media folder")
                    selectFolder: true
                    onAccepted: path => {
                        let folders = [...(root.cfg.greeter?.slideshowFolders || [])];
                        if (!folders.includes(path)) {
                            folders.push(path);
                            root.cfg.greeter.slideshowFolders = folders;
                            GlobalConfig.save();
                        }
                    }
                }
            }

            Repeater {
                model: (root.cfg.greeter?.mode ?? "timeOfDay") === "slideshow" ? (root.cfg.greeter?.slideshowFolders || []) : []

                delegate: ConnectedRect {
                    id: folderRow

                    required property string modelData
                    required property int index

                    last: index === ((root.cfg.greeter?.slideshowFolders?.length ?? 1) - 1)
                    implicitHeight: fRow.implicitHeight + Tokens.padding.medium * 2
                    Layout.fillWidth: true

                    RowLayout {
                        id: fRow

                        anchors.fill: parent
                        anchors.margins: Tokens.padding.medium
                        anchors.leftMargin: Tokens.padding.largeIncreased
                        anchors.rightMargin: Tokens.padding.largeIncreased
                        spacing: Tokens.spacing.medium

                        MaterialIcon {
                            text: "folder"
                            color: Colours.palette.m3primary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: folderRow.modelData
                            font: Tokens.font.body.small
                            elide: Text.ElideMiddle
                        }

                        IconButton {
                            type: IconButton.Text
                            icon: "close"
                            onClicked: {
                                let folders = [...(root.cfg.greeter?.slideshowFolders || [])];
                                folders.splice(folderRow.index, 1);
                                root.cfg.greeter.slideshowFolders = folders;
                                GlobalConfig.save();
                            }
                        }
                    }
                }
            }
        }

        SettingsSection {
            title: qsTr("Slideshow media")
            visible: (root.cfg.greeter?.mode ?? "timeOfDay") === "slideshow"
            enabled: BarPlacements.placementOf("greeter", monitorTarget.targetScreen) !== "off"

            NavRow {
                visible: (root.cfg.greeter?.mode ?? "timeOfDay") === "slideshow"
                last: (root.cfg.greeter?.slideshowGifs || []).length === 0
                icon: "add_photo_alternate"
                label: qsTr("Add media file")
                status: qsTr("Select specific image, GIF, or video file to include")
                onClicked: addMediaDialog.open()

                FileDialog {
                    id: addMediaDialog

                    title: qsTr("Media file")
                    filterLabel: qsTr("Multimedia files (Images, GIFs, Videos)")
                    filters: root.mediaFilters
                    onAccepted: path => {
                        let files = [...(root.cfg.greeter?.slideshowGifs || [])];
                        if (!files.includes(path)) {
                            files.push(path);
                            root.cfg.greeter.slideshowGifs = files;
                            GlobalConfig.save();
                        }
                    }
                }
            }

            Repeater {
                model: (root.cfg.greeter?.mode ?? "timeOfDay") === "slideshow" ? (root.cfg.greeter?.slideshowGifs || []) : []

                delegate: ConnectedRect {
                    id: fileRow

                    required property string modelData
                    required property int index

                    last: index === ((root.cfg.greeter?.slideshowGifs?.length ?? 1) - 1)
                    implicitHeight: gRow.implicitHeight + Tokens.padding.medium * 2
                    Layout.fillWidth: true

                    RowLayout {
                        id: gRow

                        anchors.fill: parent
                        anchors.margins: Tokens.padding.medium
                        anchors.leftMargin: Tokens.padding.largeIncreased
                        anchors.rightMargin: Tokens.padding.largeIncreased
                        spacing: Tokens.spacing.medium

                        MaterialIcon {
                            text: "perm_media"
                            color: Colours.palette.m3secondary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: fileRow.modelData.split("/").pop()
                            font: Tokens.font.body.small
                            elide: Text.ElideMiddle
                        }

                        IconButton {
                            type: IconButton.Text
                            icon: "close"
                            onClicked: {
                                let files = [...(root.cfg.greeter?.slideshowGifs || [])];
                                files.splice(fileRow.index, 1);
                                root.cfg.greeter.slideshowGifs = files;
                                GlobalConfig.save();
                            }
                        }
                    }
                }
            }
        }
    }
}
