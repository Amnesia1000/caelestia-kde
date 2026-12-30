#!/usr/bin/env bash
# suite: fast

set -uo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WALLPAPER_QUERY="$REPO_ROOT/shell/modules/launcher/services/wallpaperQuery.js"

have_node() {
    command -v node >/dev/null 2>&1
}

test_wallpaper_search_text_handles_standalone_and_prefixed_modes() {
    have_node || { skip_test "node is not installed"; return 0; }

    check_js "standalone keeps raw trimmed query and launcher strips prefix" "$WALLPAPER_QUERY" WallpaperQuery '
assert.strictEqual(WallpaperQuery.searchText("", true), "");
assert.strictEqual(WallpaperQuery.searchText("   ", true), "");
assert.strictEqual(WallpaperQuery.searchText("sunset", true), "sunset");
assert.strictEqual(WallpaperQuery.searchText("  blue sky  ", true), "blue sky");
assert.strictEqual(WallpaperQuery.searchText("日本の風景", true), "日本の風景");
assert.strictEqual(WallpaperQuery.searchText(null, true), "");
assert.strictEqual(WallpaperQuery.searchText(">wallpaper ", false), "");
assert.strictEqual(WallpaperQuery.searchText(">wallpaper sunset", false), "sunset");
assert.strictEqual(WallpaperQuery.searchText(">wallpaper blue sky", false), "blue sky");
assert.strictEqual(WallpaperQuery.searchText(">wallpaper", false), "");
assert.strictEqual(WallpaperQuery.searchText(undefined, false), "");
'
}

test_wallpaper_category_for_current_finds_matching_tab() {
    have_node || { skip_test "node is not installed"; return 0; }

    check_js "matches current wallpaper folder including cold-start fallback" "$WALLPAPER_QUERY" WallpaperQuery '
const categories = ["Main", "Anime", "Nature"];
const grouped = {
    Main: [{ path: "/w/root.png" }],
    Anime: [{ path: "/w/Anime/sky.png" }],
    Nature: [{ path: "/w/Nature/lake.jpg" }]
};
assert.strictEqual(WallpaperQuery.categoryForCurrent(categories, grouped, "/w/Nature/lake.jpg"), "Nature");
assert.strictEqual(WallpaperQuery.categoryForCurrent(categories, grouped, "/w/root.png"), "Main");
assert.strictEqual(WallpaperQuery.categoryForCurrent(categories, grouped, "/w/missing.png"), "");
assert.strictEqual(WallpaperQuery.categoryForCurrent(categories, grouped, ""), "");
assert.strictEqual(WallpaperQuery.categoryForCurrent([], grouped, "/w/root.png"), "");
assert.strictEqual(WallpaperQuery.categoryForCurrent(categories, null, "/w/root.png"), "");
'
}

run_tests
