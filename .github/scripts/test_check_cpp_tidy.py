import contextlib
import io
import sys
import unittest
from unittest import mock

import check_cpp_tidy


class SourceSelectionTests(unittest.TestCase):
    def test_plugin_source_is_linted(self) -> None:
        self.assertTrue(check_cpp_tidy.is_source("shell/plugin/src/Caelestia/Port/desktopport.cpp"))

    def test_test_source_is_left_out(self) -> None:
        self.assertFalse(check_cpp_tidy.is_source("shell/plugin/tests/port-test.cpp"))

    def test_other_trees_are_left_out(self) -> None:
        self.assertFalse(check_cpp_tidy.is_source("shell/extras/version.cpp"))

    def test_test_only_change_lints_nothing(self) -> None:
        with (
            mock.patch.object(sys, "argv", ["check_cpp_tidy.py"]),
            mock.patch.object(check_cpp_tidy, "clang_tidy", return_value="clang-tidy"),
            mock.patch.object(check_cpp_tidy, "compilation_database", return_value={"/x"}),
            mock.patch.object(
                check_cpp_tidy,
                "changed_files",
                return_value=["shell/plugin/tests/port-test.cpp"],
            ),
        ):
            self.assertEqual(0, check_cpp_tidy.main())

    def test_source_missing_from_the_database_fails(self) -> None:
        with (
            mock.patch.object(sys, "argv", ["check_cpp_tidy.py"]),
            mock.patch.object(check_cpp_tidy, "clang_tidy", return_value="clang-tidy"),
            mock.patch.object(check_cpp_tidy, "compilation_database", return_value={"/x"}),
            mock.patch.object(
                check_cpp_tidy,
                "changed_files",
                return_value=["shell/plugin/src/Caelestia/Port/desktopport.cpp"],
            ),
            contextlib.redirect_stdout(io.StringIO()),
        ):
            self.assertEqual(1, check_cpp_tidy.main())


if __name__ == "__main__":
    unittest.main()
