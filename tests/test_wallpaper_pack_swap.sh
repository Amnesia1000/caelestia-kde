#!/usr/bin/env bash
# suite: fast

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/scripts/03a-wallpapers.sh"

test_empty_pack_restores_previous_before_download() {
    local tmp walls fake_bin rc
    tmp="$(new_tmpdir)"
    walls="$tmp/wallpapers"
    fake_bin="$tmp/bin"
    mkdir -p "$walls/caelestia-digital" "$walls/.caelestia-digital.previous" "$fake_bin"
    : > "$walls/.caelestia-digital.previous/old-wallpaper.png"
    cat > "$fake_bin/git" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
    chmod +x "$fake_bin/git"

    (
        export PATH="$fake_bin:$PATH"
        export CAELESTIA_WALLPAPERS_DIR="$walls"
        bash "$SCRIPT"
    ) >/dev/null 2>&1
    rc=$?

    assert_status 0 "$rc" "a failed download is non-fatal"
    assert_file_exists "$walls/caelestia-digital/old-wallpaper.png"
    assert_file_missing "$walls/.caelestia-digital.previous"
}

run_tests
