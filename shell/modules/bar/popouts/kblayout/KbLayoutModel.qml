pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import Caelestia.Config
import Caelestia.Port
import qs.services

// TODO: handle this better later

Item {
    id: model

    property alias visibleModel: visibleModel
    property string activeLabel: ""
    property int activeIndex: -1
    property var _xkbMap: ({})
    property bool _notifiedLimit: false

    function start() {
        xkbXmlBase.running = true;
        if (DesktopPort.keyboard.started)
            DesktopPort.keyboard.refresh();
        else
            DesktopPort.keyboard.start();
        _syncLayouts();
    }

    function refresh() {
        _notifiedLimit = false;
        DesktopPort.keyboard.refresh();
        _syncLayouts();
    }

    function switchTo(idx) {
        DesktopPort.keyboard.switchTo(idx);
    }

    function _buildXmlMap(xml) {
        const map = {};

        const re = /<name>\s*([^<]+?)\s*<\/name>[\s\S]*?<description>\s*([^<]+?)\s*<\/description>/g;

        let m;
        while ((m = re.exec(xml)) !== null) {
            const code = (m[1] || "").trim();
            const desc = (m[2] || "").trim();
            if (!code || !desc)
                continue;
            map[code] = _short(desc);
        }

        if (Object.keys(map).length === 0)
            return;

        _xkbMap = map;
        _relabel();
        _syncActive();
    }

    function _short(desc) {
        const m = desc.match(/^(.*)\((.*)\)$/);
        if (!m)
            return desc;
        const lang = m[1].trim();
        const region = m[2].trim();
        const code = (region.split(/[,\s-]/)[0] || region).slice(0, 2).toUpperCase();
        return `${lang} (${code})`;
    }

    function _relabel() {
        if (Object.keys(_xkbMap).length === 0)
            return;

        const tmp = [];
        for (let i = 0; i < layoutsModel.count; i++) {
            const it = layoutsModel.get(i);
            tmp.push({
                layoutIndex: it.layoutIndex,
                token: it.token,
                label: _pretty(it.token)
            });
        }
        layoutsModel.clear();
        tmp.forEach(t => layoutsModel.append(t));
    }

    function _syncLayouts() {
        const layouts = DesktopPort.keyboard.layouts || [];
        layoutsModel.clear();
        for (let i = 0; i < layouts.length; ++i) {
            const token = layouts[i].token || layouts[i].name || "";
            layoutsModel.append({
                layoutIndex: i,
                token,
                label: token
            });
        }
        _relabel();
        _syncActive();
    }

    function _syncActive() {
        const idx = DesktopPort.keyboard.activeIndex;
        activeIndex = idx >= 0 && idx < layoutsModel.count ? idx : -1;
        activeLabel = activeIndex >= 0 ? layoutsModel.get(activeIndex).label : "";
        _rebuildVisible();
    }

    function _rebuildVisible() {
        visibleModel.clear();

        let arr = [];
        for (let i = 0; i < layoutsModel.count; i++)
            arr.push(layoutsModel.get(i));

        arr = arr.filter(i => i.layoutIndex !== activeIndex);
        arr.forEach(i => visibleModel.append(i));

        if (!GlobalConfig.utilities.toasts.kbLimit)
            return;

        if (layoutsModel.count > 4) {
            Toaster.toast(qsTr("Keyboard layout limit"), qsTr("XKB supports only 4 layouts at a time"), "warning");
        }
    }

    function _pretty(token) {
        const code = token.replace(/\(.*\)$/, "").trim();
        if (_xkbMap[code])
            return code.toUpperCase() + " - " + _xkbMap[code];
        return code.toUpperCase() + " - " + code;
    }

    visible: false

    ListModel {
        id: visibleModel
    }

    ListModel {
        id: layoutsModel
    }

    Connections {
        function onLayoutsChanged() {
            model._syncLayouts();
        }

        function onActiveIndexChanged() {
            model._syncActive();
        }

        target: DesktopPort.keyboard
    }

    Process {
        id: xkbXmlBase

        command: ["xmllint", "--xpath", "//layout/configItem[name and description]", "/usr/share/X11/xkb/rules/base.xml"]
        stdout: StdioCollector {
            onStreamFinished: model._buildXmlMap(text)
        }
        onRunningChanged: if (!running && (typeof xkbXmlBase.exitCode !== "undefined") && xkbXmlBase.exitCode !== 0) // qmllint disable missing-property
            xkbXmlEvdev.running = true
    }

    Process {
        id: xkbXmlEvdev

        command: ["xmllint", "--xpath", "//layout/configItem[name and description]", "/usr/share/X11/xkb/rules/evdev.xml"]
        stdout: StdioCollector {
            onStreamFinished: model._buildXmlMap(text)
        }
    }
}
