#!/usr/bin/env python3
"""Check the test suite's static source-assertion budget.

UI behaviour is assured at the adapter seams: the desktop-port contract suite
(`caelestia-port-test`) drives fake adapters, and pure state modules are run
under Node. Assertions that grep QML expressions, function names or C++
implementation lines pin private shapes, block refactors, and miss real
regressions.

Existing static assertions are recorded in `.github/ci-baselines/source-grep.txt`.
The budget may only shrink: a new assertion in an undeclared file fails, and a
file's count may fall but never rise. `--update` lowers budgets to the current
counts; declaring a new file or raising an existing budget needs `--raise` and
a reason in review.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TESTS_DIR = ROOT / "tests"
BASELINE = ROOT / ".github" / "ci-baselines" / "source-grep.txt"

# The helpers in tests/helpers.sh that assert on repository text rather than on
# a computed result.
ASSERT_RE = re.compile(r"\bassert_(?:(?:file_)?(?:not_)?contains|file_matches)\b")


def display_path(path: Path) -> str:
    try:
        return path.relative_to(ROOT).as_posix()
    except ValueError:
        return path.as_posix()


def count_assertions(text: str) -> int:
    count = 0
    for line in text.splitlines():
        stripped = line.strip()
        if stripped.startswith("#"):
            continue
        count += len(ASSERT_RE.findall(stripped))
    return count


def scan_tests(tests_dir: Path) -> dict[str, int]:
    found: dict[str, int] = {}
    base = tests_dir.parent
    for path in sorted(tests_dir.glob("test_*.sh")):
        count = count_assertions(path.read_text(encoding="utf-8", errors="replace"))
        if count:
            found[path.relative_to(base).as_posix()] = count
    return found


def load_baseline(path: Path) -> dict[str, int]:
    entries: dict[str, int] = {}
    if not path.exists():
        return entries
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = [part.strip() for part in line.split("\t")]
        if len(parts) != 2:
            raise SystemExit(f"{path}: malformed baseline line: {raw!r}")
        rel, count_text = parts
        try:
            entries[rel] = int(count_text)
        except ValueError:
            raise SystemExit(f"{path}: bad count for {rel}: {count_text!r}") from None
    return entries


def format_baseline(entries: dict[str, int]) -> str:
    lines = [
        "# Static source-assertion baseline",
        "# file<TAB>count",
        "# A budget may only shrink: prove behaviour at the seam and lower the count.",
    ]
    for rel in sorted(entries):
        lines.append(f"{rel}\t{entries[rel]}")
    return "\n".join(lines) + "\n"


def check(tests_dir: Path, baseline_path: Path) -> list[str]:
    actual = scan_tests(tests_dir)
    entries = load_baseline(baseline_path)
    failures: list[str] = []
    for rel, count in sorted(actual.items()):
        budget = entries.get(rel)
        if budget is None:
            failures.append(
                f"{rel}: {count} static assertion(s) undeclared. Prove the behaviour at the seam "
                f"(caelestia-port-test or a Node-run module), or declare the file in "
                f"{display_path(baseline_path)}."
            )
            continue
        if count > budget:
            failures.append(
                f"{rel}: static assertions grew from {budget} to {count}. Prove the behaviour at "
                "the seam instead of pinning source text, or shrink another assertion."
            )
    return failures


def update(tests_dir: Path, baseline_path: Path, allow_raise: bool = False) -> list[str]:
    actual = scan_tests(tests_dir)
    entries = load_baseline(baseline_path)
    failures: list[str] = []
    updated: dict[str, int] = {}
    for rel, count in sorted(actual.items()):
        budget = entries.get(rel, 0)
        if count > budget and not allow_raise:
            failures.append(f"{rel}: static assertions grew from {budget} to {count}; --raise was not given")
            continue
        updated[rel] = count
    if failures:
        return failures
    baseline_path.parent.mkdir(parents=True, exist_ok=True)
    baseline_path.write_text(format_baseline(updated), encoding="utf-8", newline="\n")
    return []


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tests-root", type=Path, default=TESTS_DIR)
    parser.add_argument("--baseline", type=Path, default=BASELINE)
    parser.add_argument("--update", action="store_true", help="lower budgets to the current counts")
    parser.add_argument("--raise", dest="allow_raise", action="store_true", help="with --update, allow a budget to grow")
    args = parser.parse_args(argv)

    if args.allow_raise and not args.update:
        parser.error("--raise only applies with --update")

    if args.update:
        failures = update(args.tests_root, args.baseline, args.allow_raise)
        for failure in failures:
            print(f"  {failure}", file=sys.stderr)
        if failures:
            return 1
        print(f"Updated {args.baseline}")
        return 0

    failures = check(args.tests_root, args.baseline)
    if failures:
        print("Source-grep budget violations:", file=sys.stderr)
        for failure in failures:
            print(f"  {failure}", file=sys.stderr)
        return 1

    actual = scan_tests(args.tests_root)
    total = sum(actual.values())
    print(f"Source-grep budget OK ({total} static assertions across {len(actual)} test files)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
