#!/usr/bin/env bash
# ci:allow-no-strict-mode - every failure below is checked explicitly and exits

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib/log.sh"
source "$(dirname "${BASH_SOURCE[0]}")/lib/skwd-wall.sh"

apply_skwd_drawing_config() {
    if skwd_wall_binary_present 2>/dev/null; then
        apply_skwd_wall_config
    fi
}

if [[ -n "${CAELESTIA_WALLPAPERS_DIR:-}" ]]; then
    WALLS_DIR="$CAELESTIA_WALLPAPERS_DIR"
elif [[ -n "${XDG_PICTURES_DIR:-}" ]]; then
    WALLS_DIR="$XDG_PICTURES_DIR/Wallpapers"
elif command -v xdg-user-dir >/dev/null 2>&1 \
        && PICTURES_DIR="$(xdg-user-dir PICTURES 2>/dev/null)" \
        && [[ -n "$PICTURES_DIR" ]]; then
    WALLS_DIR="$PICTURES_DIR/Wallpapers"
else
    WALLS_DIR="$HOME/Pictures/Wallpapers"
fi
PACK_DIR="$WALLS_DIR/caelestia-digital"
PREVIOUS_PACK="$WALLS_DIR/.caelestia-digital.previous"
STAGING="$WALLS_DIR/.caelestia-digital.tmp"
DEFAULT_IMAGE="$PACK_DIR/a_house_in_the_snow.png"

# A failed swap can leave an empty destination beside the only good pack.
if [[ -e "$PREVIOUS_PACK" && ( ! -e "$PACK_DIR" || ( -d "$PACK_DIR" && -z "$(ls -A "$PACK_DIR" 2>/dev/null)" ) ) ]]; then
    if [[ -e "$PACK_DIR" ]] && ! rm -rf "$PACK_DIR"; then
        warn "Could not remove the empty wallpaper pack at $PACK_DIR."
        exit 0
    fi
    if ! mv "$PREVIOUS_PACK" "$PACK_DIR"; then
        warn "Could not restore the wallpaper pack from $PREVIOUS_PACK."
        exit 0
    fi
fi
rm -rf "$STAGING"

info "Downloading wallpaper pack (caelestia-kde/wallpaper-collection digital)..."

if [[ -d "$PACK_DIR" ]] && [[ -n "$(ls -A "$PACK_DIR" 2>/dev/null)" ]]; then
    ok "Wallpaper pack already present at $PACK_DIR"
    apply_skwd_drawing_config
    exit 0
fi

if ! command -v git >/dev/null 2>&1; then
    warn "git not found - skipping wallpaper pack download."
    exit 0
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

if ! git clone --depth 1 --filter=blob:none --sparse \
        "https://github.com/caelestia-kde/wallpaper-collection.git" "$TMP_DIR/walls" >/dev/null 2>&1; then
    warn "Failed to clone the wallpaper repository - skipping pack download."
    exit 0
fi

if ! git -C "$TMP_DIR/walls" sparse-checkout set digital >/dev/null 2>&1; then
    warn "Failed to check out the digital wallpapers - skipping pack download."
    exit 0
fi

if ! mkdir -p "$WALLS_DIR"; then
    warn "Could not create $WALLS_DIR - skipping pack."
    exit 0
fi
mkdir -p "$STAGING"

shopt -s nullglob nocaseglob
files=( "$TMP_DIR/walls/digital"/*.png \
        "$TMP_DIR/walls/digital"/*.jpg \
        "$TMP_DIR/walls/digital"/*.jpeg \
        "$TMP_DIR/walls/digital"/*.webp \
        "$TMP_DIR/walls/digital"/*.gif )
shopt -u nullglob nocaseglob

if [[ ${#files[@]} -eq 0 ]]; then
    rm -rf "$STAGING"
    warn "Wallpaper pack came back empty - skipping."
    exit 0
fi

cp "${files[@]}" "$STAGING/" || {
    rm -rf "$STAGING"
    warn "Failed to copy wallpapers into the library - skipping."
    exit 0
}

if [[ -e "$PACK_DIR" ]] && ! mv "$PACK_DIR" "$PREVIOUS_PACK"; then
    rm -rf "$STAGING"
    warn "Could not move the current wallpaper pack aside - keeping it."
    exit 0
fi
if ! mv "$STAGING" "$PACK_DIR"; then
    if [[ -e "$PREVIOUS_PACK" ]]; then
        mv "$PREVIOUS_PACK" "$PACK_DIR" || warn "Could not restore the previous wallpaper pack."
    fi
    rm -rf "$STAGING"
    warn "Could not install the new wallpaper pack - keeping the previous one."
    exit 0
fi
rm -rf "$PREVIOUS_PACK"

ok "Downloaded ${#files[@]} wallpapers to $PACK_DIR"

if [[ -f "$DEFAULT_IMAGE" ]]; then
    info "Default wallpaper available: $DEFAULT_IMAGE"
else
    warn "Expected default wallpaper missing from the pack: $DEFAULT_IMAGE"
fi

apply_skwd_drawing_config

exit 0
