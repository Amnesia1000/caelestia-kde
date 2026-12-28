import contextlib
import io
import tempfile
import unittest
from pathlib import Path

import check_source_grep


def write_test(root: Path, name: str, text: str) -> Path:
    path = root / "tests" / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")
    return path


class SourceGrepBudgetTests(unittest.TestCase):
    def test_undeclared_static_assertion_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_test(root, "test_foo.sh", 'assert_contains "$qml" "x" "why"\n')
            baseline = root / "baseline.txt"
            baseline.write_text("", encoding="utf-8")

            failures = check_source_grep.check(root / "tests", baseline)

        self.assertEqual(1, len(failures))
        self.assertIn("undeclared", failures[0])

    def test_commented_assertion_is_not_counted(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_test(root, "test_foo.sh", '# assert_contains "$qml" "x"\nassert_eq 1 1\n')
            baseline = root / "baseline.txt"
            baseline.write_text("", encoding="utf-8")

            failures = check_source_grep.check(root / "tests", baseline)

        self.assertEqual([], failures)

    def test_budget_may_not_grow(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_test(root, "test_foo.sh", 'assert_contains "$a" "b" "c"\nassert_file_contains "$p" "q"\n')
            baseline = root / "baseline.txt"
            baseline.write_text("tests/test_foo.sh\t1\n", encoding="utf-8")

            failures = check_source_grep.check(root / "tests", baseline)

        self.assertEqual(1, len(failures))
        self.assertIn("grew from 1 to 2", failures[0])

    def test_budget_may_shrink(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_test(root, "test_foo.sh", 'assert_contains "$a" "b" "c"\n')
            baseline = root / "baseline.txt"
            baseline.write_text("tests/test_foo.sh\t3\n", encoding="utf-8")

            failures = check_source_grep.check(root / "tests", baseline)

        self.assertEqual([], failures)

    def test_every_assertion_helper_is_counted(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_test(
                root,
                "test_foo.sh",
                'assert_contains "$a" "b"\n'
                'assert_not_contains "$a" "c"\n'
                'assert_file_contains "$p" "d"\n'
                'assert_file_not_contains "$p" "e"\n'
                'assert_file_matches "$p" "f"\n'
                'assert_eq 1 1\n',
            )
            actual = check_source_grep.scan_tests(root / "tests")

        self.assertEqual({"tests/test_foo.sh": 5}, actual)

    def test_update_lowers_budgets(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_test(root, "test_foo.sh", 'assert_contains "$a" "b"\n')
            baseline = root / "baseline.txt"
            baseline.write_text("tests/test_foo.sh\t3\ntests/test_gone.sh\t1\n", encoding="utf-8")

            failures = check_source_grep.update(root / "tests", baseline)

            self.assertEqual([], failures)
            self.assertEqual({"tests/test_foo.sh": 1}, check_source_grep.load_baseline(baseline))

    def test_update_refuses_to_raise_without_flag(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_test(root, "test_foo.sh", 'assert_contains "$a" "b"\nassert_contains "$a" "c"\n')
            baseline = root / "baseline.txt"
            baseline.write_text("tests/test_foo.sh\t1\n", encoding="utf-8")

            failures = check_source_grep.update(root / "tests", baseline)
            kept = check_source_grep.load_baseline(baseline)
            raised = check_source_grep.update(root / "tests", baseline, allow_raise=True)
            updated = check_source_grep.load_baseline(baseline)

        self.assertEqual(1, len(failures))
        self.assertIn("grew from 1 to 2", failures[0])
        self.assertEqual({"tests/test_foo.sh": 1}, kept)
        self.assertEqual([], raised)
        self.assertEqual({"tests/test_foo.sh": 2}, updated)

    def test_update_refuses_to_declare_a_new_file_without_flag(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_test(root, "test_foo.sh", 'assert_contains "$a" "b"\n')
            baseline = root / "baseline.txt"
            baseline.write_text("", encoding="utf-8")

            failures = check_source_grep.update(root / "tests", baseline)
            unchanged = baseline.read_text(encoding="utf-8")
            raised = check_source_grep.update(root / "tests", baseline, allow_raise=True)
            declared = check_source_grep.load_baseline(baseline)

        self.assertEqual(1, len(failures))
        self.assertIn("grew from 0 to 1", failures[0])
        self.assertEqual("", unchanged)
        self.assertEqual([], raised)
        self.assertEqual({"tests/test_foo.sh": 1}, declared)

    def test_raise_without_update_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            args = [
                "--tests-root",
                str(root / "tests"),
                "--baseline",
                str(root / "baseline.txt"),
                "--raise",
            ]
            with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
                check_source_grep.main(args)


if __name__ == "__main__":
    unittest.main()
