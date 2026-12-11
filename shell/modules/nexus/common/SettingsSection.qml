pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus.common

// A group of rows under one heading. The section owns the only spacing, radius
// and divider decisions a group has, so rows stop carrying layout arithmetic and
// a group reads as one contained surface instead of a stack of separate pills.
ColumnLayout {
    id: root

    property string title
    // One line under the heading: what the group is for, when the heading alone
    // does not say it.
    property string description
    // Shown under the group when it is off, so a disabled group says why.
    property string disabledReason
    property bool first: false

    readonly property bool hasHeading: root.title.length > 0
    readonly property bool hasDescription: root.description.length > 0

    default property alias content: inner.data

    // Rows are created late (repeaters, loaders), so the outer radii and the
    // dividers are derived from whatever is actually in the group rather than
    // passed in by every call site.
    function syncRows(): void {
        if (!inner)
            return;

        const rows = [];
        for (let i = 0; i < inner.children.length; i++) {
            const child = inner.children[i];
            if (!child || child.first === undefined || child.last === undefined)
                continue;
            if (!child.visible)
                continue;
            rows.push(child);
        }

        for (let i = 0; i < rows.length; i++) {
            rows[i].first = i === 0;
            rows[i].last = i === rows.length - 1;
            if (rows[i].showDivider !== undefined)
                rows[i].showDivider = i > 0;
        }
    }

    Layout.fillWidth: true
    spacing: Tokens.spacing.extraSmall
    onChildrenChanged: Qt.callLater(root.syncRows)
    Component.onCompleted: root.syncRows()

    StyledText {
        visible: root.hasHeading
        Layout.fillWidth: true
        Layout.leftMargin: Tokens.padding.small
        Layout.rightMargin: Tokens.padding.small
        Layout.topMargin: root.first ? 0 : Math.max(0, Tokens.spacing.large - root.spacing)
        Layout.bottomMargin: -(root.spacing - 4)
        text: root.title
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.label.medium
        elide: Text.ElideRight
    }

    StyledText {
        visible: root.hasDescription
        Layout.fillWidth: true
        Layout.leftMargin: Tokens.padding.small
        Layout.rightMargin: Tokens.padding.small
        text: root.description
        color: Colours.palette.m3onSurfaceVariant
        font: NexusStyle.secondaryFont
        wrapMode: Text.Wrap
    }

    ColumnLayout {
        id: inner

        Layout.fillWidth: true
        spacing: 0
        opacity: root.enabled ? 1 : 0.5

        Behavior on opacity {
            Anim {}
        }
    }

    StyledText {
        visible: !root.enabled && root.disabledReason.length > 0
        Layout.fillWidth: true
        Layout.leftMargin: Tokens.padding.small
        Layout.rightMargin: Tokens.padding.small
        text: root.disabledReason
        color: Colours.palette.m3onSurfaceVariant
        font: NexusStyle.secondaryFont
        wrapMode: Text.Wrap
    }
}
