#!/usr/bin/env python3
"""Run clang-tidy over the C++ sources a change touches.

The plugin predates the tidy config in shell/.clang-tidy, so linting the whole
tree would fail on a backlog that has nothing to do with the change. The rule
matches check_cpp_format.py: touch a source file, lint it.

Headers are skipped on purpose. clang-tidy resolves a header through a
translation unit, and picking one for an arbitrary header would lint code the
change never touched. Header-only edits are still covered by the build.

The compilation database comes from a configured build directory:

    cmake -G Ninja -B build-tidy -S shell -DCMAKE_BUILD_TYPE=Debug \\
        -DCAELESTIA_CACHE_DEPS=ON -DCAELESTIA_OFFLINE=ON \\
        -DCAELESTIA_PACKAGE=OFF -DCMAKE_EXPORT_COMPILE_COMMANDS=ON

Usage:
    python3 .github/scripts/check_cpp_tidy.py --build-dir build-tidy
    python3 .github/scripts/check_cpp_tidy.py --build-dir build-tidy FILE...
    python3 .github/scripts/check_cpp_tidy.py --build-dir build-tidy --all
"""

import argparse
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PATH_CWD = Path.cwd()
CPP_TREES = ("shell/plugin",)
CPP_SUFFIXES = (".cpp", ".cc")

RED = "\033[0;31m"
GREEN = "\033[0;32m"
YELLOW = "\033[0;33m"
BOLD = "\033[1m"
RESET = "\033[0m"


def clang_tidy() -> str | None:
    return shutil.which("clang-tidy")


def changed_files() -> list[str]:
    base_ref = os.environ.get("GITHUB_BASE_REF")
    if base_ref:
        target = f"origin/{base_ref}"
    elif os.environ.get("GITHUB_EVENT_NAME") == "push":
        target = "HEAD^"
    else:
        print("Not a pull request or push - pass files or --all")
        return []
    result = subprocess.run(
        ["git", "diff", "--name-only", target, "HEAD"],
        capture_output=True,
        text=True,
        cwd=ROOT,
    )
    if result.returncode != 0:
        print(f"Could not diff against {target}: {result.stderr.strip()}")
        return []
    return [line.strip() for line in result.stdout.splitlines() if line.strip()]


def tracked_sources() -> list[str]:
    result = subprocess.run(["git", "ls-files"], capture_output=True, text=True, cwd=ROOT)
    files = [line.strip() for line in result.stdout.splitlines() if line.strip()]
    return [name for name in files if is_source(name)]


def is_source(rel: str) -> bool:
    return rel.endswith(CPP_SUFFIXES) and rel.startswith(CPP_TREES)


def compilation_database(build_dir: Path) -> set[str]:
    """Every source path the build knows about, resolved.

    A path is stored twice when relative: resolved against the current directory
    and against the build directory, so a database written from another checkout
    root still matches here.
    """
    path = build_dir / "compile_commands.json"
    if not path.is_file():
        return set()
    entries = json.loads(path.read_text(encoding="utf-8"))
    known: set[str] = set()
    for entry in entries:
        raw = entry["file"]
        if os.path.isabs(raw):
            known.add(str(Path(raw).resolve()))
        else:
            known.add(str((PATH_CWD / raw).resolve()))
            known.add(str((build_dir / raw).resolve()))
    return known


def has_entry(known: set[str], absolute: Path, rel: str) -> bool:
    if str(absolute) in known:
        return True
    # The build may have been configured from a different mount point, so fall
    # back to the part of the path that lives inside the repository.
    suffix = "/" + rel.replace("\\", "/")
    return any(candidate.replace("\\", "/").endswith(suffix) for candidate in known)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-dir", default=os.environ.get("TIDY_BUILD_DIR", "build-tidy"))
    parser.add_argument("--all", action="store_true", help="lint every plugin source")
    parser.add_argument("files", nargs="*")
    args = parser.parse_args()

    exe = clang_tidy()
    if not exe:
        print("clang-tidy is not installed")
        return 1

    build_dir = (ROOT / args.build_dir).resolve()
    database = compilation_database(build_dir)
    if not database:
        print(f"No compilation database in {build_dir}")
        print("Configure with -DCMAKE_EXPORT_COMPILE_COMMANDS=ON first")
        return 1

    if args.all:
        files = tracked_sources()
    elif args.files:
        files = [name for name in args.files if is_source(name)]
    else:
        files = [name for name in changed_files() if is_source(name)]

    files = [name for name in files if (ROOT / name).exists()]
    if not files:
        print("No C++ sources to lint")
        return 0

    print(f"Linting {len(files)} file(s) with {exe}")
    failed: list[str] = []
    checked = 0
    for rel in files:
        absolute = (ROOT / rel).resolve()
        if not has_entry(database, absolute, rel):
            print(f"{YELLOW}skipping {rel}: no compile command{RESET}")
            continue

        checked += 1
        result = subprocess.run(
            [exe, "-p", str(build_dir), "--quiet", "--warnings-as-errors=*", str(absolute)],
            capture_output=True,
            text=True,
            cwd=ROOT,
        )
        if result.returncode != 0:
            failed.append(rel)
            print(f"\n{BOLD}{RED}{rel}{RESET}")
            print((result.stdout or "") + (result.stderr or ""))

    if files and checked == 0:
        print(f"{BOLD}{RED}None of the {len(files)} changed file(s) are in the compilation database{RESET}")
        return 1

    if failed:
        print(f"\n{BOLD}{RED}{len(failed)} of {len(files)} file(s) have clang-tidy findings{RESET}")
        return 1

    print(f"{GREEN}No clang-tidy findings in the checked file(s).{RESET}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
