#!/usr/bin/env bash
# suite: fast

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$REPO_ROOT/tests/helpers.sh"
source "$REPO_ROOT/scripts/lib/log.sh"
source "$REPO_ROOT/scripts/lib/privileges.sh"
source "$REPO_ROOT/scripts/lib/packages.sh"
source "$REPO_ROOT/scripts/lib/waywallen.sh"

stub_qdbus6() {
    local dir="$1" status="${2:-0}"
    mkdir -p "$dir"
    cat > "$dir/qdbus6" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "\$QDBUS_LOG"
if [[ "\$*" == *"PlasmaShell.shell"* ]]; then
    printf 'caelestia.desktop\n'
    exit 0
fi
if [[ "\$*" == *"evaluateScript"* ]]; then
    exit $status
fi
exit 1
EOF
    chmod +x "$dir/qdbus6"
}

stub_systemctl() {
    local dir="$1"
    mkdir -p "$dir"
    cat > "$dir/systemctl" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$SYSTEMCTL_LOG"
exit 0
EOF
    chmod +x "$dir/systemctl"
}

fake_waywallen_packages() {
    local tmp="$1"
    mkdir -p "$tmp/packages" "$tmp/bin"
    : > "$tmp/packages/waywallen"
    : > "$tmp/packages/plasma-wallpaper-waywallen"
    printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/waywallen"
    chmod +x "$tmp/bin/waywallen"
}

test_ensure_waywallen_skips_non_arch() {
    local rc=0
    (
        BASE_DISTRO=debian
        ensure_waywallen
    ) || rc=$?
    assert_eq 2 "$rc" "ensure_waywallen should return 2 on non-Arch distros"
}

test_ensure_waywallen_installs_and_configures() {
    local tmp
    tmp="$(new_tmpdir)"
    mkdir -p "$tmp/home/.config/caelestia" "$tmp/packages" "$tmp/bin"
    cat > "$tmp/home/.config/caelestia/shell.json" <<'JSON'
{
    "appearance": {
        "blur": true
    },
    "background": {
        "wallpaperEngine": "auto",
        "spanScreens": true
    }
}
JSON
    stub_qdbus6 "$tmp/bin" 0
    stub_systemctl "$tmp/bin"
    cat > "$tmp/home/.config/plasma-caelestia.desktop-appletsrc" <<'CONF'
[Containments][1]
formfactor=0
plugin=org.kde.plasma.folder
wallpaperplugin=org.kde.image

[Containments][2]
formfactor=2
plugin=org.kde.panel
CONF

    (
        HOME="$tmp/home"
        XDG_CONFIG_HOME="$tmp/home/.config"
        XDG_CACHE_HOME="$tmp/home/.cache"
        PATH="$tmp/bin:/usr/bin:/bin"
        QDBUS_LOG="$tmp/qdbus.log"
        SYSTEMCTL_LOG="$tmp/systemctl.log"
        export QDBUS_LOG SYSTEMCTL_LOG
        BASE_DISTRO=arch
        package_present() {
            case "$1" in
                waywallen|plasma-wallpaper-waywallen|open-wallpaper-engine)
                    [[ -f "$tmp/packages/$1" ]]
                    ;;
                *) return 1 ;;
            esac
        }
        waywallen_binary_present() {
            package_present waywallen && [[ -x "$tmp/bin/waywallen" ]]
        }
        waywallen_plasma_plugin_present() { package_present plasma-wallpaper-waywallen; }
        waywallen_owe_plugin_present() { package_present open-wallpaper-engine; }
        yay() {
            printf '%s\n' "$*" >> "$tmp/yay.log"
            local arg
            for arg in "$@"; do
                case "$arg" in
                    waywallen|plasma-wallpaper-waywallen|open-wallpaper-engine)
                        : > "$tmp/packages/$arg"
                        ;;
                esac
            done
            if [[ " $* " == *" waywallen "* ]]; then
                printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/waywallen"
                chmod +x "$tmp/bin/waywallen"
            fi
        }
        if ! ensure_waywallen; then
            exit 1
        fi
    ) || fail "ensure_waywallen should install and configure Waywallen on Arch"

    python3 - "$tmp/home/.config/caelestia/shell.json" <<'PY' || fail "ensure_waywallen should configure Caelestia background settings"
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    data = json.load(handle)
assert data["appearance"]["blur"] is True, data
background = data["background"]
assert background["wallpaperEngine"] == "waywallen", background
assert background["wallpaperEnabled"] is False, background
assert background["disableQuickshellDesktop"] is False, background
assert background["spanScreens"] is True, background
PY

    local entry="$tmp/home/.config/autostart/org.waywallen.waywallen.desktop"
    assert_file_exists "$entry" "ensure_waywallen should enable Waywallen login autostart"
    local expected_entry
    expected_entry="[Desktop Entry]
Type=Application
Name=Waywallen
Exec=env \"$tmp/bin/waywallen\" --no-ui
TryExec=$tmp/bin/waywallen
Icon=org.waywallen.waywallen
Terminal=false
X-Waywallen-Autostart=true"
    assert_eq "$expected_entry" "$(cat "$entry")" \
        "autostart entry should point to the installed executable"

    local expected_yay
    expected_yay="-S --needed --noconfirm waywallen plasma-wallpaper-waywallen
-S --needed --noconfirm open-wallpaper-engine"
    assert_eq "$expected_yay" "$(cat "$tmp/yay.log")" \
        "ensure_waywallen should install core packages first and Wallpaper Engine support separately"

    python3 - "$tmp/qdbus.log" <<'PY' || fail "ensure_waywallen should configure the live Plasma wallpaper plugin"
import sys

lines = open(sys.argv[1], encoding="utf-8").read().splitlines()
assert any("evaluateScript" in line and "org.waywallen.kde" in line for line in lines), lines
PY

    python3 - "$tmp/systemctl.log" <<'PY' || fail "ensure_waywallen should disable the conflicting skwd-walld service"
import sys

lines = open(sys.argv[1], encoding="utf-8").read().splitlines()
assert "--user disable --now skwd-walld.service" in lines, lines
PY

    python3 - "$tmp/home/.config/plasma-caelestia.desktop-appletsrc" <<'PY' || fail "ensure_waywallen should persist org.waywallen.kde even when the live apply succeeds"
import re
import sys

text = open(sys.argv[1], encoding="utf-8").read()
sections = {}
for part in re.split(r"(?m)(?=^\[)", text):
    lines = part.splitlines()
    if not lines:
        continue
    sections[lines[0]] = "\n".join(lines[1:])
assert "wallpaperplugin=org.waywallen.kde" in sections["[Containments][1]"], sections["[Containments][1]"]
assert "wallpaperplugin=" not in sections["[Containments][2]"], sections["[Containments][2]"]
PY
}

test_ensure_waywallen_edits_appletsrc_without_plasma() {
    local tmp
    tmp="$(new_tmpdir)"
    fake_waywallen_packages "$tmp"
    : > "$tmp/packages/open-wallpaper-engine"
    mkdir -p "$tmp/home/.config"
    cat > "$tmp/home/.config/plasma-caelestia.desktop-appletsrc" <<'CONF'
[Containments][1]
formfactor=0
lastScreen=0
plugin=org.kde.plasma.folder
wallpaperplugin=org.kde.image

[Containments][1][Wallpaper][org.kde.image][General]
Image=file:///tmp/one.png

[Containments][2]
formfactor=0
lastScreen=1
plugin=org.kde.desktopcontainment

[Containments][3]
formfactor=2
plugin=org.kde.panel
CONF
    stub_qdbus6 "$tmp/bin" 1
    stub_systemctl "$tmp/bin"

    (
        HOME="$tmp/home"
        XDG_CONFIG_HOME="$tmp/home/.config"
        XDG_CACHE_HOME="$tmp/home/.cache"
        PATH="$tmp/bin:/usr/bin:/bin"
        QDBUS_LOG="$tmp/qdbus.log"
        SYSTEMCTL_LOG="$tmp/systemctl.log"
        export QDBUS_LOG SYSTEMCTL_LOG
        BASE_DISTRO=arch
        package_present() {
            case "$1" in
                waywallen|plasma-wallpaper-waywallen|open-wallpaper-engine)
                    [[ -f "$tmp/packages/$1" ]]
                    ;;
                *) return 1 ;;
            esac
        }
        waywallen_binary_present() { package_present waywallen; }
        waywallen_plasma_plugin_present() { package_present plasma-wallpaper-waywallen; }
        waywallen_owe_plugin_present() { package_present open-wallpaper-engine; }
        yay() {
            printf 'yay must not run when Waywallen is already installed\n' >&2
            return 1
        }
        if ! ensure_waywallen; then
            exit 1
        fi
    ) || fail "ensure_waywallen should succeed using live apply or appletsrc fallback"

    python3 - "$tmp/home/.config/plasma-caelestia.desktop-appletsrc" <<'PY' || fail "ensure_waywallen should persist org.waywallen.kde in desktop containments only"
import re
import sys

text = open(sys.argv[1], encoding="utf-8").read()
sections = {}
for part in re.split(r"(?m)(?=^\[)", text):
    lines = part.splitlines()
    if not lines:
        continue
    sections[lines[0]] = "\n".join(lines[1:])
assert "wallpaperplugin=org.waywallen.kde" in sections["[Containments][1]"], sections["[Containments][1]"]
assert "wallpaperplugin=org.waywallen.kde" in sections["[Containments][2]"], sections["[Containments][2]"]
assert "wallpaperplugin=" not in sections["[Containments][3]"], sections["[Containments][3]"]
assert "[Containments][1][Wallpaper][org.kde.image][General]" in sections, sections.keys()
PY
}

test_ensure_waywallen_reuses_existing_install() {
    local tmp
    tmp="$(new_tmpdir)"
    fake_waywallen_packages "$tmp"
    : > "$tmp/packages/open-wallpaper-engine"
    mkdir -p "$tmp/home/.config/autostart"
    printf 'user-custom-autostart\n' > "$tmp/home/.config/autostart/org.waywallen.waywallen.desktop"
    stub_qdbus6 "$tmp/bin" 0
    stub_systemctl "$tmp/bin"

    (
        HOME="$tmp/home"
        XDG_CONFIG_HOME="$tmp/home/.config"
        XDG_CACHE_HOME="$tmp/home/.cache"
        PATH="$tmp/bin:/usr/bin:/bin"
        QDBUS_LOG="$tmp/qdbus.log"
        SYSTEMCTL_LOG="$tmp/systemctl.log"
        export QDBUS_LOG SYSTEMCTL_LOG
        BASE_DISTRO=arch
        package_present() {
            case "$1" in
                waywallen|plasma-wallpaper-waywallen|open-wallpaper-engine) return 0 ;;
                *) return 1 ;;
            esac
        }
        waywallen_binary_present() { package_present waywallen; }
        waywallen_plasma_plugin_present() { package_present plasma-wallpaper-waywallen; }
        waywallen_owe_plugin_present() { package_present open-wallpaper-engine; }
        yay() {
            printf 'yay must not run when Waywallen is already installed\n' >&2
            return 1
        }
        if ! ensure_waywallen; then
            exit 1
        fi
    ) || fail "ensure_waywallen should succeed when Waywallen is already installed"

    assert_eq "user-custom-autostart" \
        "$(cat "$tmp/home/.config/autostart/org.waywallen.waywallen.desktop")" \
        "ensure_waywallen must not overwrite an existing autostart entry"
    python3 - "$tmp/home/.config/caelestia/shell.json" <<'PY' || fail "ensure_waywallen should create shell.json when absent"
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    data = json.load(handle)
assert data["background"]["wallpaperEngine"] == "waywallen", data
PY
}

test_ensure_waywallen_adds_missing_wallpaper_engine_support() {
    local tmp
    tmp="$(new_tmpdir)"
    fake_waywallen_packages "$tmp"
    stub_qdbus6 "$tmp/bin" 0
    stub_systemctl "$tmp/bin"

    (
        HOME="$tmp/home"
        XDG_CONFIG_HOME="$tmp/home/.config"
        XDG_CACHE_HOME="$tmp/home/.cache"
        PATH="$tmp/bin:/usr/bin:/bin"
        QDBUS_LOG="$tmp/qdbus.log"
        SYSTEMCTL_LOG="$tmp/systemctl.log"
        export QDBUS_LOG SYSTEMCTL_LOG
        BASE_DISTRO=arch
        package_present() {
            case "$1" in
                waywallen|plasma-wallpaper-waywallen|open-wallpaper-engine)
                    [[ -f "$tmp/packages/$1" ]]
                    ;;
                *) return 1 ;;
            esac
        }
        waywallen_binary_present() { package_present waywallen; }
        waywallen_plasma_plugin_present() { package_present plasma-wallpaper-waywallen; }
        waywallen_owe_plugin_present() { package_present open-wallpaper-engine; }
        yay() {
            printf '%s\n' "$*" >> "$tmp/yay.log"
            : > "$tmp/packages/open-wallpaper-engine"
        }
        if ! ensure_waywallen; then
            exit 1
        fi
    ) || fail "ensure_waywallen should add Wallpaper Engine support to an existing install"

    assert_eq "-S --needed --noconfirm open-wallpaper-engine" "$(cat "$tmp/yay.log")" \
        "ensure_waywallen should only install the missing open-wallpaper-engine package"
    assert_file_exists "$tmp/packages/open-wallpaper-engine" \
        "open-wallpaper-engine should be installed when missing"
}

test_ensure_waywallen_reports_failure_without_aur_helper() {
    local tmp
    tmp="$(new_tmpdir)"
    mkdir -p "$tmp/home" "$tmp/bin"

    local rc=0
    (
        HOME="$tmp/home"
        XDG_CONFIG_HOME="$tmp/home/.config"
        XDG_CACHE_HOME="$tmp/home/.cache"
        PATH="$tmp/bin"
        BASE_DISTRO=arch
        package_present() { return 1; }
        waywallen_binary_present() { return 1; }
        waywallen_plasma_plugin_present() { return 1; }
        waywallen_owe_plugin_present() { return 1; }
        ensure_waywallen
    ) || rc=$?
    assert_eq 1 "$rc" "ensure_waywallen should fail when Waywallen is missing and no AUR helper exists"
}

run_tests
