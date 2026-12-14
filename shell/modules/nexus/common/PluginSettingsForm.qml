pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtCore
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

ColumnLayout {
    id: root

    required property string pluginId

    property var schema: PluginLoader.settingsSchemaFor(root.pluginId)
    property var values: ({})
    property bool dirty: false

    signal edited

    function defaultFor(field): var {
        if (field.default !== undefined)
            return field.default;
        if (field.type === "toggle")
            return false;
        if (field.type === "text")
            return "";
        return 0;
    }

    function loadValues(): void {
        const next = {};
        for (const field of root.schema)
            next[field.id] = pSettings.value(field.id, root.defaultFor(field));
        root.values = next;
        root.dirty = false;
    }

    function valueOf(id, fallback): var {
        return root.values[id] !== undefined ? root.values[id] : fallback;
    }

    function setValue(id, value): void {
        pSettings.setValue(id, value);
        const next = Object.assign({}, root.values);
        next[id] = value;
        root.values = next;
        root.dirty = true;
        root.edited();
    }

    function apply(): void {
        if (!root.dirty)
            return;
        pSettings.sync();
        PluginLoader.applySettings(root.pluginId);
        root.dirty = false;
    }

    spacing: Tokens.spacing.medium
    visible: root.schema.length > 0

    onPluginIdChanged: root.loadValues()
    onSchemaChanged: root.loadValues()
    Component.onCompleted: root.loadValues()

    Settings {
        id: pSettings

        category: "Plugin_" + root.pluginId
    }

    Repeater {
        model: root.schema

        delegate: RowLayout {
            id: delegateRow

            required property var modelData

            Layout.fillWidth: true

            StyledText {
                Layout.fillWidth: true
                text: delegateRow.modelData.label
                font: Tokens.font.body.medium
                color: Colours.palette.m3onSurface
                wrapMode: Text.Wrap
            }

            RowLayout {
                visible: delegateRow.modelData.type === "enum"
                spacing: Tokens.spacing.extraSmall

                Repeater {
                    model: delegateRow.modelData.options ?? []

                    delegate: TextButton {
                        required property string modelData

                        readonly property var current: root.valueOf(delegateRow.modelData.id, delegateRow.modelData.default)

                        text: modelData
                        enabled: current !== modelData
                        onClicked: root.setValue(delegateRow.modelData.id, modelData)
                    }
                }
            }

            StyledSwitch {
                visible: delegateRow.modelData.type === "toggle"
                checked: root.valueOf(delegateRow.modelData.id, root.defaultFor(delegateRow.modelData))
                onToggled: root.setValue(delegateRow.modelData.id, checked)
            }

            StyledTextField {
                visible: delegateRow.modelData.type === "text"
                Layout.preferredWidth: 180
                text: root.valueOf(delegateRow.modelData.id, root.defaultFor(delegateRow.modelData))
                placeholderText: delegateRow.modelData.placeholder ?? ""
                onEditingFinished: root.setValue(delegateRow.modelData.id, text)
            }

            CustomSpinBox {
                visible: delegateRow.modelData.type === "number"
                Layout.preferredWidth: 140
                min: delegateRow.modelData.min ?? 0
                max: delegateRow.modelData.max ?? 100
                step: delegateRow.modelData.step ?? 1
                value: Number(root.valueOf(delegateRow.modelData.id, root.defaultFor(delegateRow.modelData)))
                onValueModified: value => root.setValue(delegateRow.modelData.id, value)
            }
        }
    }
}
