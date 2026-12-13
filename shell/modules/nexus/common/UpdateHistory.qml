pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common
import "updateModel.js" as UpdateModel

Item {
    id: root

    required property var entries
    property int limit: 5
    property int behindCount: 0
    property string channel: ""
    property string installedShort: ""
    property bool offBranch: false
    property bool expanded: false
    property bool showHousekeeping: false
    property string expandedId: ""
    property bool selectable: true
    property double now: Date.now()

    readonly property var info: UpdateModel.historyRows(root.entries, {
        limit: root.limit,
        expanded: root.expanded,
        showHousekeeping: root.showHousekeeping,
        offBranch: root.offBranch,
        installed: root.installedShort === "" ? null : {
            id: root.installedShort,
            label: root.installedShort
        }
    })
    readonly property var rows: root.info.rows
    readonly property bool versionMode: !root.info.isCommitList

    readonly property var commitTypes: ({
        feat: {
            label: qsTr("New"),
            color: Colours.palette.m3primary
        },
        fix: {
            label: qsTr("Fixed"),
            color: Colours.palette.m3error
        },
        perf: {
            label: qsTr("Faster"),
            color: Colours.palette.m3secondaryFixedDim
        },
        refactor: {
            label: qsTr("Refactor"),
            color: Colours.palette.m3secondary
        },
        style: {
            label: qsTr("Style"),
            color: Colours.palette.m3tertiaryFixedDim
        },
        docs: {
            label: qsTr("Docs"),
            color: Colours.palette.m3tertiary
        },
        test: {
            label: qsTr("Tests"),
            color: Colours.palette.m3primaryFixedDim
        },
        build: {
            label: qsTr("Build"),
            color: Colours.palette.m3outline
        },
        ci: {
            label: qsTr("CI"),
            color: Colours.palette.m3outline
        },
        chore: {
            label: qsTr("Chore"),
            color: Colours.palette.m3outline
        },
        revert: {
            label: qsTr("Reverted"),
            color: Colours.palette.m3error
        }
    })

    readonly property string title: root.versionMode ? qsTr("Release history") : qsTr("What changed")
    readonly property string subtitle: {
        if (root.offBranch)
            return qsTr("Recent commits on %1").arg(root.channel);
        if (root.behindCount > 0)
            return root.versionMode ? (root.behindCount === 1 ? qsTr("1 release since yours") : qsTr("%1 releases since yours").arg(root.behindCount)) : (root.behindCount === 1 ? qsTr("1 commit on %1 since your build").arg(root.channel) : qsTr("%1 commits on %2 since your build").arg(root.behindCount).arg(root.channel));
        return root.versionMode ? qsTr("No release newer than yours") : qsTr("Your build is the newest on %1").arg(root.channel);
    }

    readonly property string primaryControl: {
        if (root.loading)
            return qsTr("Loading…");
        if (root.offBranch) {
            if (!root.expanded)
                return root.info.recentCount === 0 ? "" : (root.info.recentCount === 1 ? qsTr("Show the commit") : qsTr("Show all %1").arg(root.info.recentCount));
            return root.info.recentCount > root.limit ? qsTr("Show newest %1").arg(root.limit) : "";
        }
        if (!root.expanded) {
            if (root.wantedCount > 0) {
                if (root.wantedCount > root.loadCap)
                    return qsTr("Show the newest %1").arg(root.loadCap);
                return root.wantedCount === 1 ? qsTr("Show the newer commit") : qsTr("Show all %1").arg(root.wantedCount);
            }
            if (root.info.hiddenOlder > 0)
                return qsTr("Show %1 older").arg(root.info.hiddenOlder);
            return "";
        }
        if (root.info.newerCount > root.limit)
            return qsTr("Show newest %1").arg(root.limit);
        return "";
    }

    readonly property string housekeepingControl: root.showHousekeeping ? qsTr("Hide housekeeping") : qsTr("Show housekeeping (%1)").arg(root.info.housekeepingCount)
    readonly property int wantedCount: Math.max(root.behindCount, root.info.newerCount)
    readonly property int loadCap: 50
    readonly property bool loading: UpdateChecker.loadingMoreCommits

    signal installRequested(string entryId)
    signal openUrl(string url)
    signal expandRequested(bool value)
    signal housekeepingRequested(bool value)

    function typeLabel(type): string {
        const info = root.commitTypes[type];
        return info ? info.label : "";
    }

    function typeColour(type): color {
        const info = root.commitTypes[type];
        return info ? info.color : Colours.palette.m3outlineVariant;
    }

    function ago(ms): string {
        if (!ms || ms <= 0)
            return "";
        return qsTr("%1 ago").arg(UpdateStatus.formatDuration(root.now - ms));
    }

    function toggleControl(): void {
        if (root.loading)
            return;
        root.expandRequested(!root.expanded);
    }

    function toggleRow(entryId): void {
        if (entryId === "")
            return;
        root.expandedId = root.expandedId === entryId ? "" : entryId;
    }

    implicitHeight: visible ? card.implicitHeight : 0
    visible: root.entries.length > 0 || root.behindCount > 0

    Timer {
        interval: 30000
        repeat: true
        running: root.visible
        onTriggered: root.now = Date.now()
    }

    ConnectedRect {
        id: card

        anchors.left: parent.left
        anchors.right: parent.right
        first: true
        last: true
        implicitHeight: content.implicitHeight + Tokens.padding.medium * 2

        ColumnLayout {
            id: content

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.padding.largeIncreased
            spacing: Tokens.spacing.small

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: root.title
                        font: Tokens.font.label.medium
                        color: Colours.palette.m3onSurface
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: root.subtitle
                        font: NexusStyle.secondaryFont
                        color: Colours.palette.m3onSurfaceVariant
                        elide: Text.ElideRight
                    }
                }

                TextButton {
                    visible: root.primaryControl !== ""
                    text: root.primaryControl
                    type: TextButton.Text
                    font: NexusStyle.secondaryFont
                    horizontalPadding: Tokens.padding.medium
                    verticalPadding: Tokens.padding.extraSmall
                    onClicked: root.toggleControl()
                }

                TextButton {
                    visible: root.info.housekeepingCount > 0
                    text: root.housekeepingControl
                    type: TextButton.Text
                    font: NexusStyle.secondaryFont
                    horizontalPadding: Tokens.padding.medium
                    verticalPadding: Tokens.padding.extraSmall
                    onClicked: root.housekeepingRequested(!root.showHousekeeping)
                }
            }

            StyledText {
                Layout.fillWidth: true
                visible: root.rows.length === 0 && root.info.recentCount === 0 && root.info.newerCount === 0 && root.info.olderCount === 0
                text: root.versionMode ? qsTr("No releases recorded yet.") : qsTr("No commits recorded yet.")
                font: NexusStyle.secondaryFont
                color: Colours.palette.m3onSurfaceVariant
                wrapMode: Text.Wrap
            }

            Column {
                id: list

                Layout.fillWidth: true
                Layout.topMargin: Tokens.spacing.extraSmall

                Repeater {
                    model: root.rows

                    delegate: Item {
                        id: row

                        required property int index
                        required property var modelData

                        readonly property bool isDivider: modelData.kind === "divider"
                        readonly property var entry: row.isDivider ? null : modelData.entry
                        readonly property bool isOpen: row.entry !== null && root.expandedId === row.entry.id
                        readonly property bool isNewer: !row.isDivider && modelData.isNewer === true
                        readonly property bool isCurrent: row.entry !== null && row.entry.state === "current"
                        readonly property bool isRelease: row.entry !== null && row.entry.isRelease
                        readonly property bool isHousekeeping: !row.isDivider && modelData.isHousekeeping === true
                        readonly property string typeLabel: row.entry !== null ? root.typeLabel(row.entry.type) : ""
                        readonly property color accent: row.entry !== null ? root.typeColour(row.entry.type) : Colours.palette.m3primary
                        readonly property string url: {
                            if (row.entry === null)
                                return "";
                            if (row.isRelease)
                                return row.entry.url;
                            return UpdateModel.commitUrl(row.entry.fullHash);
                        }
                        readonly property string metaText: {
                            if (row.entry === null)
                                return "";
                            const parts = [];
                            if (!row.isRelease && row.entry.label !== "")
                                parts.push(row.entry.label);
                            if (row.entry.dateMs > 0)
                                parts.push(root.ago(row.entry.dateMs));
                            else if (row.entry.date !== "")
                                parts.push(row.entry.date);
                            if (!row.isRelease && row.entry.author !== "")
                                parts.push(row.entry.author);
                            return parts.join(" · ");
                        }
                        readonly property string detailText: {
                            if (row.entry === null)
                                return "";
                            const parts = [];
                            if (row.entry.author !== "" && !row.isRelease)
                                parts.push(row.entry.author);
                            if (row.entry.date !== "")
                                parts.push(row.entry.date);
                            return parts.join(" · ");
                        }
                        readonly property bool canInstall: row.entry !== null && root.selectable && (row.isNewer || row.isRelease)

                        property bool hovered: false

                        width: list.width
                        height: row.isDivider ? 42 : (row.isOpen ? 132 : 56)

                        activeFocusOnTab: !row.isDivider && root.selectable

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                root.expandedId = "";
                                event.accepted = true;
                                return;
                            }
                            if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.toggleRow(row.entry !== null ? row.entry.id : "");
                                event.accepted = true;
                            }
                        }

                        Accessible.role: row.isDivider ? Accessible.StaticText : Accessible.ListItem
                        Accessible.name: row.isDivider ? qsTr("Your build, %1").arg(row.entry !== null ? row.entry.label : "") : (row.entry !== null ? `${row.isNewer ? qsTr("Newer") : qsTr("Older")}: ${row.entry.title}` : "")
                        Accessible.description: row.metaText
                        Accessible.checkable: !row.isDivider && root.selectable
                        Accessible.checked: row.isOpen

                        Rectangle {
                            anchors.fill: parent
                            radius: Tokens.rounding.extraSmall
                            color: Colours.palette.m3onSurface
                            opacity: row.hovered && !row.isDivider ? 0.07 : 0.0

                            Behavior on opacity {
                                Anim {
                                    type: Anim.FastEffects
                                }
                            }
                        }

                        Rectangle {
                            visible: row.isDivider
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: 1
                            color: Colours.palette.m3outlineVariant
                            opacity: 0.7
                        }

                        RowLayout {
                            visible: row.isDivider
                            anchors.fill: parent
                            anchors.leftMargin: Tokens.padding.small
                            anchors.rightMargin: Tokens.padding.small
                            spacing: Tokens.spacing.small

                            Item {
                                Layout.fillWidth: true
                            }

                            StyledText {
                                text: row.isDivider && modelData.entry !== null && modelData.entry !== undefined ? qsTr("Your build · %1").arg(modelData.entry.label) : ""
                                font: Tokens.font.label.small
                                color: Colours.palette.m3primary
                            }

                            Item {
                                Layout.fillWidth: true
                            }
                        }

                        Rectangle {
                            visible: !row.isDivider
                            x: 5
                            y: 0
                            width: 2
                            height: row.height
                            color: Colours.palette.m3outlineVariant
                            opacity: 0.5
                        }

                        Rectangle {
                            id: dot

                            readonly property real diameter: row.isOpen ? 14 : 10

                            visible: !row.isDivider
                            x: 6 - diameter / 2
                            y: 24 - diameter / 2
                            width: diameter
                            height: diameter
                            radius: diameter / 2
                            color: row.isCurrent || row.isOpen ? Colours.palette.m3primary : (row.isNewer ? "transparent" : Colours.palette.m3outlineVariant)
                            border.color: row.isNewer && !row.isCurrent && !row.isOpen ? row.accent : "transparent"
                            border.width: row.isNewer && !row.isCurrent && !row.isOpen ? 2 : 0

                            Behavior on color {
                                CAnim {}
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !row.isDivider && root.selectable
                            hoverEnabled: true
                            cursorShape: root.selectable ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onEntered: row.hovered = true
                            onExited: row.hovered = false
                            onClicked: root.toggleRow(row.entry !== null ? row.entry.id : "")
                        }

                        Column {
                            visible: !row.isDivider
                            anchors {
                                left: parent.left
                                leftMargin: Tokens.padding.largeIncreased
                                right: parent.right
                                rightMargin: Tokens.padding.small
                                top: parent.top
                                topMargin: 8
                            }
                            spacing: 2

                            RowLayout {
                                width: parent.width
                                spacing: Tokens.spacing.extraSmall

                                StyledText {
                                    Layout.fillWidth: true
                                    text: row.entry !== null ? row.entry.title : ""
                                    font: row.isCurrent || row.isOpen ? Tokens.font.body.medium : Tokens.font.body.small
                                    color: row.isCurrent || row.isOpen ? Colours.palette.m3primary : (row.isNewer ? Colours.palette.m3onSurface : (row.isHousekeeping ? Colours.palette.m3outline : Colours.palette.m3onSurfaceVariant))
                                    elide: Text.ElideRight

                                    Behavior on color {
                                        CAnim {}
                                    }
                                }

                                StyledRect {
                                    visible: row.typeLabel !== ""
                                    Layout.alignment: Qt.AlignVCenter
                                    color: Qt.alpha(row.accent, 0.22)
                                    radius: Tokens.rounding.full
                                    implicitWidth: chip.implicitWidth + Tokens.padding.small * 2
                                    implicitHeight: chip.implicitHeight + Tokens.padding.extraSmall

                                    StyledText {
                                        id: chip

                                        anchors.centerIn: parent
                                        text: row.typeLabel
                                        font: NexusStyle.secondaryFont
                                        color: row.accent
                                    }
                                }
                            }

                            StyledText {
                                width: parent.width
                                visible: text !== ""
                                text: row.metaText
                                font: NexusStyle.secondaryFont
                                color: Colours.palette.m3onSurfaceVariant
                                elide: Text.ElideRight
                            }

                            StyledText {
                                width: parent.width
                                visible: row.isOpen && row.entry !== null
                                text: row.isOpen && row.entry !== null ? row.detailText : ""
                                font: NexusStyle.secondaryFont
                                color: Colours.palette.m3onSurface
                                elide: Text.ElideRight
                            }

                            RowLayout {
                                width: parent.width
                                visible: row.isOpen
                                spacing: Tokens.spacing.small

                                TextButton {
                                    visible: row.canInstall
                                    text: row.isRelease ? qsTr("Install %1").arg(row.entry !== null ? row.entry.label : "") : qsTr("Install this commit")
                                    type: TextButton.Tonal
                                    font: Tokens.font.label.medium
                                    horizontalPadding: Tokens.padding.medium
                                    verticalPadding: Tokens.padding.extraSmall
                                    onClicked: root.installRequested(row.entry !== null ? row.entry.id : "")
                                }

                                TextButton {
                                    visible: row.url !== ""
                                    text: row.isRelease ? qsTr("Release page") : qsTr("View on GitHub")
                                    type: TextButton.Text
                                    font: Tokens.font.label.medium
                                    horizontalPadding: Tokens.padding.medium
                                    verticalPadding: Tokens.padding.extraSmall
                                    onClicked: root.openUrl(row.url)
                                }

                                Item {
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: Tokens.rounding.extraSmall
                            color: "transparent"
                            border.width: 2
                            border.color: Colours.palette.m3primary
                            visible: row.activeFocus
                        }
                    }
                }
            }
        }
    }
}
