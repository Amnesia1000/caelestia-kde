pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cfg: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).session : GlobalConfig.session
    readonly property var cfgGeneral: monitorTarget.targetScreen ? GlobalConfig.forScreen(monitorTarget.targetScreen).general : GlobalConfig.general

    readonly property var predefinedIds: ["logout", "reboot", "shutdown", "sleep", "hibernate", "lock", "changeUser"]
    readonly property var defaultLabels: ({
        logout: qsTr("Log out"),
        reboot: qsTr("Restart"),
        shutdown: qsTr("Shut down"),
        sleep: qsTr("Sleep"),
        hibernate: qsTr("Hibernate"),
        lock: qsTr("Lock"),
        changeUser: qsTr("Switch user")
    })
    readonly property var predefinedItems: {
        const present = (root.cfg.entries.values ?? []).filter(e => e?.id).map(e => e.id);
        return root.predefinedIds.filter(id => !present.includes(id)).map(id => ({
            id: id,
            label: root.defaultLabels[id],
            icon: root.cfg.icons[id] || "help_outline",
            commandText: (root.cfg.commands[id] ?? []).join(" ")
        }));
    }
    readonly property bool hasMediaEntry: (root.cfg.entries.values ?? []).some(e => e?.type === "media")

    function commandList(text: string): var {
        return text.trim().split(/\s+/).filter(s => s.length > 0);
    }

    title: qsTr("Session")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        MonitorTargetSelector {
            id: monitorTarget

            configNode: root.cfg
            extraNodes: [root.cfgGeneral]
        }

        SettingsSection {
            title: qsTr("General")

            ToggleRow {
                Layout.fillWidth: true
                text: qsTr("Enabled")
                subtext: qsTr("Show the session (power) menu")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "enabled" })
                checked: root.cfg.enabled
                onToggled: root.cfg.enabled = checked
            }

            ToggleRow {
                Layout.fillWidth: true
                enabled: root.cfg.enabled
                text: qsTr("Vim keybinds")
                subtext: qsTr("Navigate the session menu with hjkl")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfg, setting: "vimKeybinds" })
                checked: root.cfg.vimKeybinds
                onToggled: root.cfg.vimKeybinds = checked
            }

            StepperRow {
                visible: root.hasMediaEntry
                enabled: root.cfg.enabled
                opacity: enabled ? 1 : 0.5
                label: qsTr("Animation speed")
                subtext: qsTr("Playback speed multiplier for the session animation")
                reset: ({ perScreen: monitorTarget.targetScreen !== "", node: root.cfgGeneral, setting: "sessionGifSpeed" })
                value: root.cfgGeneral.sessionGifSpeed
                from: 0.2
                to: 2.5
                stepSize: 0.1
                onMoved: v => root.cfgGeneral.sessionGifSpeed = v
            }
        }

        SettingsSection {
            title: qsTr("Menu entries")
            enabled: root.cfg.enabled
            disabledReason: qsTr("Turn on Enabled above to change these.")
            description: qsTr("Drag entries to rearrange the session menu. Predefined actions keep their shared Launcher commands; custom entries and media are fully configurable.")

            action: SectionAction {
                text: qsTr("Reset defaults")
                onClicked: resetDialog.open()
            }

            SessionEntryList {
                id: entryList

                entries: root.cfg.entries.values
                predefinedIds: root.predefinedIds
                defaultLabels: root.defaultLabels
                mediaSpeed: root.cfgGeneral.sessionGifSpeed

                onEntryMoved: (from, to) => {
                    root.cfg.entries.move(from, to);
                    GlobalConfig.save();
                }

                onEntryRemoved: index => {
                    root.cfg.entries.remove(index);
                    GlobalConfig.save();
                }

                onEntryLabelChanged: (index, label) => {
                    const entry = root.cfg.entries.at(index);
                    if (entry) {
                        // Keep a predefined entry translated while its label is the default one.
                        entry.label = label === root.defaultLabels[entry.id] ? "" : label;
                        GlobalConfig.save();
                    }
                }

                onEntryIconChanged: (index, icon) => {
                    const entry = root.cfg.entries.at(index);
                    if (entry) {
                        entry.icon = icon;
                        GlobalConfig.save();
                    }
                }

                onEntryCommandChanged: (index, command) => {
                    const entry = root.cfg.entries.at(index);
                    if (entry && (!entry.id || !root.predefinedIds.includes(entry.id))) {
                        entry.command = command;
                        GlobalConfig.save();
                    }
                }

                onEntryMediaChanged: (index, media) => {
                    const entry = root.cfg.entries.at(index);
                    if (entry) {
                        entry.media = media;
                        GlobalConfig.save();
                    }
                }
            }

            AddSessionEntryButton {
                rootParent: root.flickable
                predefinedItems: root.predefinedItems

                onAddPredefined: id => {
                    root.cfg.entries.insert({
                        type: "button",
                        id: id,
                        label: ""
                    });
                    GlobalConfig.save();
                }

                onAddCustom: (label, icon, command) => {
                    root.cfg.entries.insert({
                        type: "button",
                        id: "",
                        label: label,
                        icon: icon,
                        command: root.commandList(command)
                    });
                    GlobalConfig.save();
                }

                onAddMedia: (label, mediaPath) => {
                    root.cfg.entries.insert({
                        type: "media",
                        id: mediaPath === "" ? "gif" : "",
                        label: label,
                        media: mediaPath
                    });
                    GlobalConfig.save();
                }
            }

            NexusDialog {
                id: resetDialog

                title: qsTr("Reset session entries?")
                message: qsTr("This will restore the default 5 session menu entries and their original order.")
                confirmText: qsTr("Reset")
                destructive: true
                onConfirmed: {
                    entryList.collapse();
                    const session = root.cfg;
                    session.resetOption("entries");
                    session.resetOption("icons");
                    GlobalConfig.save();
                }
            }
        }
    }
}
