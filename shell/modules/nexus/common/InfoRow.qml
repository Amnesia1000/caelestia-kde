pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.modules.nexus.common

// A read-only row: what something is, or what it is currently set to. No
// hover, no pointer, nothing to press.
SettingsRow {
    id: root

    property string value

    rowClickable: false
    readout: root.value
}
