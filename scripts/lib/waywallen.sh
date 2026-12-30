#!/usr/bin/env bash
if [[ -z "${CAELESTIA_WAYWALLEN_SOURCED:-}" ]]; then
CAELESTIA_WAYWALLEN_SOURCED=1

source "${BUNDLE_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}/scripts/lib/log.sh" 2>/dev/null || true
source "${BUNDLE_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}/scripts/lib/privileges.sh" 2>/dev/null || true
source "${BUNDLE_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}/scripts/lib/packages.sh" 2>/dev/null || true

waywallen_binary_present() {
    command -v waywallen >/dev/null 2>&1 || \
    package_present "waywallen" 2>/dev/null
}

waywallen_plasma_plugin_present() {
    package_present "plasma-wallpaper-waywallen" 2>/dev/null || \
    [[ -d "${WAYWALLEN_PLASMA_DIR:-/usr/share/plasma/wallpapers}/org.waywallen.kde" ]] || \
    [[ -d "${XDG_DATA_HOME:-$HOME/.local/share}/plasma/wallpapers/org.waywallen.kde" ]]
}

waywallen_present() {
    waywallen_binary_present && waywallen_plasma_plugin_present
}

waywallen_owe_plugin_present() {
    package_present "open-wallpaper-engine" 2>/dev/null || \
    [[ -d "${WAYWALLEN_PLUGIN_DIR:-/usr/share/waywallen/plugins}/org.waywallen.open-wallpaper-engine" ]] || \
    [[ -d "${XDG_DATA_HOME:-$HOME/.local/share}/waywallen/plugins/org.waywallen.open-wallpaper-engine" ]]
}

install_waywallen_arch() {
    local aur_helper=""
    if command -v yay >/dev/null 2>&1; then
        aur_helper="yay"
    elif command -v paru >/dev/null 2>&1; then
        aur_helper="paru"
    fi
    if [[ -z "$aur_helper" ]]; then
        warn "No AUR helper (yay or paru) found; cannot install Waywallen."
        return 1
    fi

    local -a missing=()
    local pkg
    for pkg in waywallen plasma-wallpaper-waywallen; do
        package_present "$pkg" || missing+=("$pkg")
    done
    if [[ ${#missing[@]} -gt 0 ]]; then
        info "Installing Waywallen packages from the AUR: ${missing[*]}"
        "$aur_helper" -S --needed --noconfirm "${missing[@]}" || true
    fi

    for pkg in "${missing[@]}"; do
        if ! package_present "$pkg"; then
            warn "$pkg was not installed."
            record_failed_package "$pkg" 2>/dev/null || true
        fi
    done

    if ! waywallen_present; then
        return 1
    fi

    if ! waywallen_owe_plugin_present; then
        info "Installing Wallpaper Engine support (open-wallpaper-engine) from the AUR..."
        "$aur_helper" -S --needed --noconfirm open-wallpaper-engine || true
    fi
    if ! waywallen_owe_plugin_present; then
        warn "open-wallpaper-engine was not installed; Wallpaper Engine scenes will not be available."
        record_failed_package "open-wallpaper-engine" 2>/dev/null || true
    fi
    return 0
}

apply_waywallen_shell_config() {
    local config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
    local shell_config="$config_dir/caelestia/shell.json"
    if ! command -v python3 >/dev/null 2>&1; then
        warn "python3 not found; cannot update $shell_config for Waywallen."
        return 1
    fi
    mkdir -p "$config_dir/caelestia"
    if ! python3 - "$shell_config" <<'PY'
import json
import os
import sys
from pathlib import Path

path = Path(sys.argv[1])
data = {}
if path.exists():
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except Exception as exc:
        print(f"could not read {path}: {exc}", file=sys.stderr)
        sys.exit(1)
if not isinstance(data, dict):
    print(f"{path} does not contain a JSON object", file=sys.stderr)
    sys.exit(1)

background = data.get("background")
if not isinstance(background, dict):
    background = {}
    data["background"] = background
background["wallpaperEngine"] = "waywallen"
background["wallpaperEnabled"] = False
background["disableQuickshellDesktop"] = False

mode = path.stat().st_mode & 0o777 if path.exists() else 0o644
tmp = path.with_name(f".{path.name}.{os.getpid()}.tmp")
try:
    tmp.write_text(json.dumps(data, indent=4) + "\n", encoding="utf-8")
    os.chmod(tmp, mode)
    tmp.replace(path)
except Exception:
    tmp.unlink(missing_ok=True)
    raise
PY
    then
        warn "Could not update $shell_config for Waywallen."
        return 1
    fi
    ok "Configured Caelestia to use Waywallen."
}

enable_waywallen_autostart() {
    local autostart_dir="${XDG_CONFIG_HOME:-$HOME/.config}/autostart"
    local entry="$autostart_dir/org.waywallen.waywallen.desktop"
    local bin="${WAYWALLEN_BIN:-}"
    if [[ -z "$bin" ]]; then
        bin="$(command -v waywallen 2>/dev/null || true)"
    fi
    if [[ -z "$bin" || ! -x "$bin" ]]; then
        warn "Waywallen executable not found; skipping login autostart."
        return 1
    fi
    if [[ -e "$entry" ]]; then
        return 0
    fi
    mkdir -p "$autostart_dir"
    local tmp="$entry.tmp.$$"
    cat > "$tmp" <<EOF
[Desktop Entry]
Type=Application
Name=Waywallen
Exec=env "$bin" --no-ui
TryExec=$bin
Icon=org.waywallen.waywallen
Terminal=false
X-Waywallen-Autostart=true
EOF
    chmod 644 "$tmp"
    mv -f "$tmp" "$entry"
    ok "Enabled Waywallen at login."
}

configure_waywallen_plasma_file() {
    local file="$1"
    [[ -f "$file" ]] || return 1
    python3 - "$file" <<'PY'
import os
import re
import sys
from pathlib import Path

path = Path(sys.argv[1])
try:
    text = path.read_text(encoding="utf-8")
except OSError as exc:
    print(f"could not read {path}: {exc}", file=sys.stderr)
    sys.exit(1)

sections = re.split(r"(?m)(?=^\[)", text)
changed = False
desktop_sections = 0
result = []
for section in sections:
    lines = section.splitlines(keepends=True)
    if not lines:
        result.append(section)
        continue
    if not re.fullmatch(r"\[Containments\]\[\d+\]", lines[0].strip()):
        result.append(section)
        continue

    values = {}
    for line in lines[1:]:
        stripped = line.strip()
        if "=" in stripped:
            key, value = stripped.split("=", 1)
            values[key.lower()] = value.strip()
    formfactor = values.get("formfactor", "")
    plugin = values.get("plugin", "")
    is_desktop = (
        plugin in ("org.kde.desktopcontainment", "org.kde.plasma.folder")
        or formfactor == "0"
    )
    if not is_desktop or formfactor in ("2", "3") or plugin == "org.kde.panel":
        result.append(section)
        continue

    desktop_sections += 1
    rebuilt = [lines[0]]
    inserted = False
    for line in lines[1:]:
        stripped = line.strip()
        if stripped.lower().startswith("wallpaperplugin="):
            if not inserted:
                ending = "\n" if line.endswith("\n") else ""
                rebuilt.append(f"wallpaperplugin=org.waywallen.kde{ending}")
                inserted = True
                if stripped != "wallpaperplugin=org.waywallen.kde":
                    changed = True
            else:
                changed = True
            continue
        rebuilt.append(line)

    if not inserted:
        out = [lines[0]]
        added = False
        for line in lines[1:]:
            out.append(line)
            if not added and line.strip().startswith("plugin="):
                if not line.endswith("\n"):
                    out[-1] = line + "\n"
                out.append("wallpaperplugin=org.waywallen.kde\n")
                added = True
        if not added:
            if not out[0].endswith("\n"):
                out[0] += "\n"
            out.insert(1, "wallpaperplugin=org.waywallen.kde\n")
        rebuilt = out
        changed = True
    result.append("".join(rebuilt))

if desktop_sections == 0:
    sys.exit(1)

if changed:
    new_text = "".join(result)
    mode = path.stat().st_mode & 0o777
    tmp = path.with_name(f".{path.name}.{os.getpid()}.tmp")
    try:
        tmp.write_text(new_text, encoding="utf-8")
        os.chmod(tmp, mode)
        tmp.replace(path)
    except Exception:
        tmp.unlink(missing_ok=True)
        raise
PY
}

apply_waywallen_plasma_live() {
    command -v qdbus6 >/dev/null 2>&1 || return 1
    local script="var allDesktops = desktops(); for (var i = 0; i < allDesktops.length; i++) { allDesktops[i].wallpaperPlugin = 'org.waywallen.kde'; }"
    qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$script" >/dev/null 2>&1
}

configure_waywallen_plasma() {
    local config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
    local live_applied=0
    if apply_waywallen_plasma_live; then
        live_applied=1
    fi

    local shell_pkg=""
    if command -v qdbus6 >/dev/null 2>&1; then
        shell_pkg="$(qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.shell 2>/dev/null || true)"
    fi

    local -a files=()
    local candidate existing=""
    if [[ -n "$shell_pkg" && -f "$config_dir/plasma-${shell_pkg}-appletsrc" ]]; then
        files+=("$config_dir/plasma-${shell_pkg}-appletsrc")
    fi
    for candidate in \
        "$config_dir/plasma-caelestia.desktop-appletsrc" \
        "$config_dir/plasma-org.kde.plasma.desktop-appletsrc"; do
        if [[ -f "$candidate" ]]; then
            for existing in "${files[@]}"; do
                [[ "$existing" == "$candidate" ]] && continue 2
            done
            files+=("$candidate")
        fi
    done

    local updated=0 file
    for file in "${files[@]}"; do
        if configure_waywallen_plasma_file "$file"; then
            updated=1
        fi
    done
    if [[ "$live_applied" -eq 1 || "$updated" -eq 1 ]]; then
        ok "Configured Plasma to use the Waywallen wallpaper plugin."
        return 0
    fi

    warn "Could not configure Plasma to use the Waywallen wallpaper plugin yet; Caelestia will apply it when the shell starts."
    return 1
}

disable_skwd_walld() {
    if command -v systemctl >/dev/null 2>&1; then
        systemctl --user disable --now skwd-walld.service >/dev/null 2>&1 || true
    fi
}

apply_waywallen_config() {
    local rc=0
    apply_waywallen_shell_config || rc=1
    enable_waywallen_autostart || rc=1
    disable_skwd_walld
    configure_waywallen_plasma || true
    return "$rc"
}

ensure_waywallen() {
    if [[ "${BASE_DISTRO:-unknown}" != "arch" ]]; then
        return 2
    fi
    if ! waywallen_present; then
        install_waywallen_arch || return 1
    elif ! waywallen_owe_plugin_present; then
        install_waywallen_arch || true
    fi
    if ! waywallen_present; then
        warn "Waywallen installation failed."
        return 1
    fi
    if ! waywallen_owe_plugin_present; then
        warn "open-wallpaper-engine is missing; Wallpaper Engine scenes will not be available."
    fi
    if ! apply_waywallen_config; then
        warn "Waywallen was installed, but its Caelestia configuration could not be applied."
        return 1
    fi
    ok "Waywallen is installed and configured."
    return 0
}

fi
