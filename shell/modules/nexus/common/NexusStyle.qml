pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Config

// Single definition of the Nexus secondary text size. Every secondary
// text across Nexus points here, so future size tweaks are one line.
Singleton {
    // Taken from the scaled token rather than a point size: a hardcoded size
    // here would ignore the text size the user picked in Accessibility.
    readonly property font secondaryFont: Tokens.font.label.small

    // How much a dragged row or tile grows while it is held. A lift rather than a
    // press, so it sits above 1 instead of at the 0.96 press scale.
    readonly property real dragScale: 1.05
}
