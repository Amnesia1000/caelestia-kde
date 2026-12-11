# Popout blur lifecycle diagnostics

Tracks [issue #1353](https://github.com/caelestia-kde/caelestia/issues/1353). The experimental change gates the shared popout blur mask on `popoutBg.shown`, matching the background visibility. It does not modify KDE or disable global blur. It may not resolve switching between two visible popouts, or stale compositor damage after a correct region update.

## Setup

Use a KDE Plasma Wayland test session. Record Plasma/KWin, Qt, Quickshell and Caelestia versions, GPU/driver, output scale, bar position, transparency and blur settings. Back up configuration and use the project's normal development launch procedure; stop the existing shell before launching a second instance. Compare the unmodified main branch and this branch with identical settings.

## Reproduction and regression checks

- Enable shell transparency and blur. Open Wi-Fi or battery, then move to the tray overflow arrow. Record whether a rectangle remains after animations settle.
- Repeat in reverse, switch between differently sized popouts, dismiss with Escape and outside clicks, and repeat rapidly.
- Check top, bottom and vertical bars, island and non-island layouts, and fractional scaling if available.
- Check rounded masks enabled and disabled, native KWin blur and Better Blur DX separately if installed. Check self-drawing popouts and detached window info; confirm intended blur is preserved.
- Confirm unrelated bar, sidebar and launcher blur remains unchanged. With global blur disabled, no popout blur should appear.

## Protocol diagnostics

Prefix the normal development shell launch command with `WAYLAND_DEBUG=client` and redirect stderr to a local log (for example, `2>wayland-blur.log`). Capture only a short reproduction. Inspect the blur protocol requests, associated region additions/subtractions, and surface commits; correlate object IDs and timestamps with the affected output. Protocol names vary with compositor and Quickshell versions. Do not assume the entire shared drawer region should become empty: other panels can still require blur. Compare the old popup rectangle with the final combined region, accounting for overlapping panels. Logs can contain sensitive desktop metadata; redact before sharing.

If the obsolete rectangle remains in the submitted region, investigate Caelestia/Quickshell geometry or lifecycle. If the committed region correctly excludes it but the artifact persists, investigate compositor repaint or protocol handling; this is evidence, not definitive attribution. If both popouts keep the background shown, the guard may never deactivate; inspect geometry changes rather than adding arbitrary delays.

## Acceptance and rollback

A successful fix removes the persistent artifact without disabling intended blur or introducing flicker or layout regressions. Record before/after results and attach sanitized traces if useful. No runtime validation is claimed by this document. To roll back, switch to the original branch in the development checkout and restart the shell using the normal procedure; restore configuration if changed.
