import unittest

import check_comments


def errors(files):
    return check_comments.check(list(files), files.__getitem__)


class CheckCommentsTest(unittest.TestCase):
    def test_comment_fails_with_file_and_line(self):
        found = errors({"lib/a.dart": "int a;\n// note\n"})
        self.assertEqual(len(found), 1)
        self.assertTrue(found[0].startswith("lib/a.dart:2: comment not allowed"))

    def test_docstring_fails(self):
        found = errors({"a.py": 'def f():\n    """Doc."""\n    return 1\n'})
        self.assertTrue(found[0].startswith("a.py:2: docstring not allowed"))

    def test_functional_comments_pass(self):
        self.assertEqual(
            errors(
                {
                    "a.dart": "// ignore_for_file: x\nint a; // ignore: y\n",
                    "a.py": "#!/usr/bin/env python3\nimport os  # noqa: F401\n",
                    "a.sh": "#!/bin/sh\n# shellcheck disable=SC2086\nls $x\n",
                    "a.yml": "# yaml-language-server: $schema=x\n",
                }
            ),
            [],
        )

    def test_comment_markers_in_strings_pass(self):
        self.assertEqual(
            errors(
                {
                    "a.dart": "final a = 'http://x // y';\n",
                    "a.py": 'a = "# b"\n',
                    "a.yml": "a: 'x # y'\n",
                    "a.sh": "echo '# x'\n",
                }
            ),
            [],
        )

    def test_other_kinds_of_file_are_ignored(self):
        self.assertEqual(
            errors(
                {
                    "a.md": "# Title\n<!-- note -->\n",
                    "a.json": '{"//": "x"}\n',
                    "a.arb": '{"@a": {"description": "x"}}\n',
                    "docs/a.dart": "// doc\n",
                }
            ),
            [],
        )

    def test_prose_after_a_directive_fails(self):
        for path, text in {
            "a.dart": "int a; // ignore: lint - because\n",
            "a.py": "import os  # noqa: F401 - used later\n",
            "a.sh": "# shellcheck disable=SC2086 - one word\nls $x\n",
            "a.dart.2": "int a; // ignore: lint // because\n",
        }.items():
            with self.subTest(path):
                self.assertEqual(len(errors({path.removesuffix(".2"): text})), 1)

    def test_directive_with_several_rules_passes(self):
        self.assertEqual(errors({"a.dart": "int a; // ignore: a_b, c\n"}), [])

    def test_yaml_shell_comment_fails(self):
        found = errors({"a.yml": "run: |\n  echo # x\n"})
        self.assertTrue(found[0].startswith("a.yml:2:"))


if __name__ == "__main__":
    unittest.main()
