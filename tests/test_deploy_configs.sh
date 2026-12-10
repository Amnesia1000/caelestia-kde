#!/usr/bin/env bash
# suite: isolated
#
# Runs the config step for real in a throwaway bundle. It is the step that takes the
# pre-install snapshot, and the one the uninstaller reads back, so both the snapshot it
# leaves behind and the environment it survives matter.

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STEP="$REPO_ROOT/scripts/03-deploy-configs.sh"

# A bundle the step will accept: it refuses to run without dotfiles to deploy, so the
# tree carries one file where the dots would be, and the tools it shells out to are stubs.
make_bundle() {
    local root="$1" home="$2" bin="$3"
    mkdir -p "$root/scripts/lib" "$root/src/dots/.config" "$home/.config" "$bin"
    cp "$STEP" "$root/scripts/03-deploy-configs.sh"
    cp "$REPO_ROOT"/scripts/lib/*.sh "$root/scripts/lib/"
    printf 'dots\n' > "$root/src/dots/.config/marker"
    printf '[KDE]\nColorScheme=BreezeLight\n' > "$home/.config/kdeglobals"

    local command
    for command in kwriteconfig6 kreadconfig6 systemctl sudo getent pkexec \
                   update-desktop-database fc-cache kbuildsycoca6; do
        stub_bin "$bin" "$command" 'exit 0'
    done
}

# The step as update.sh and the installer run it: nothing hands it a backup directory.
run_step() {
    local root="$1" home="$2" bin="$3" fresh="$4"
    # env wants its own flags before the assignments it runs with.
    local -a opts=(-u BACKUP_DIR)
    if [[ "$fresh" == "1" ]]; then
        opts+=(CAELESTIA_FRESH_INSTALL=1)
    else
        opts+=(-u CAELESTIA_FRESH_INSTALL)
    fi

    env "${opts[@]}" \
        HOME="$home" \
        XDG_CACHE_HOME="$home/.cache" \
        XDG_STATE_HOME="$home/.local/state" \
        BUNDLE_DIR="$root" \
        PATH="$bin:$PATH" \
        bash "$root/scripts/03-deploy-configs.sh" 2>&1
}

# caelestia-update exports a backup directory; update.sh and setup.sh do not, and the step
# runs under `set -u`. Reading the variable before giving it a default took the whole step
# down on those two paths with "BACKUP_DIR: unbound variable", before a single config was
# deployed - so a run with nothing exported is the case that has to work.
test_the_step_runs_with_no_backup_directory_handed_to_it() {
    local root home bin out status snapshot
    root="$(new_tmpdir)"
    home="$root/home"
    bin="$root/bin"
    make_bundle "$root/bundle" "$home" "$bin"

    out="$(run_step "$root/bundle" "$home" "$bin" 0)"
    status=$?

    assert_status 0 "$status" "the config step should not fail when no backup directory is exported"
    assert_not_contains "$out" "unbound variable" "nothing should be read before it is set"
    assert_contains "$out" "Config deployment complete" "and it should get all the way through"

    snapshot="$(find "$root/bundle/backups" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
    assert_ne "" "$snapshot" "the update should leave a snapshot of its own"
    assert_file_contains "$snapshot/.config/kdeglobals" "ColorScheme=BreezeLight" \
        "the KDE files the uninstaller restores are part of that snapshot"
}

# A snapshot taken after the install is not the desktop the user had before it, so the
# uninstaller has to be able to tell the two apart, and an update must not be mistaken for
# a fresh install's pre-install copy.
test_an_update_snapshot_is_marked_as_one() {
    local root home bin snapshot
    root="$(new_tmpdir)"
    home="$root/home"
    bin="$root/bin"
    make_bundle "$root/bundle" "$home" "$bin"

    run_step "$root/bundle" "$home" "$bin" 0 > /dev/null
    snapshot="$(find "$root/bundle/backups" -mindepth 1 -maxdepth 1 -type d | head -n 1)"

    assert_file_exists "$snapshot/update-backup"
    assert_file_missing "$snapshot/install-backup"
}

# The install's own backup is the one complete restore point there is, so the config step
# adds to it rather than taking a second snapshot on top of it. 00-backup-themes.sh took it
# and filled it with the KDE files; what this step has to do is write into the same one.
test_a_fresh_install_adds_to_the_snapshot_it_was_handed() {
    local root home bin shared out snapshots
    root="$(new_tmpdir)"
    home="$root/home"
    bin="$root/bin"
    shared="$root/install-backup"
    make_bundle "$root/bundle" "$home" "$bin"

    mkdir -p "$shared/.config" "$home/.cache/caelestia-kde"
    printf 'install\n' > "$shared/install-backup"
    printf '%s\n' "$shared" > "$home/.cache/caelestia-kde/backup-dir.txt"

    out="$(run_step "$root/bundle" "$home" "$bin" 1)"
    assert_contains "$out" "Config deployment complete" "a fresh install should still deploy its configs"
    assert_file_exists "$shared/previous_shell.txt" \
        "the step should write its record into the snapshot the install already took"
    assert_file_exists "$shared/install-backup" "which keeps saying it is the install's own"

    snapshots="$(find "$root/bundle/backups" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l)"
    assert_eq "0" "$snapshots" "and no second snapshot is layered over it"
}

run_tests
