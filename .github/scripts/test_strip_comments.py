import pathlib
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / "tool"))

import strip_comments


def strip(path, text):
    return strip_comments.strip_text(path, text)


class DartTest(unittest.TestCase):
    def test_removes_line_doc_and_block_comments(self):
        source = "/// Doc.\nint a = 1; // trailing\n/* block\n   more */\nint b = 2;\n"
        self.assertEqual(strip("a.dart", source), "int a = 1;\nint b = 2;\n")

    def test_keeps_text_in_strings(self):
        source = "final a = 'http://x // y';\nfinal b = \"/* z */\";\nfinal c = r'// raw';\n"
        self.assertEqual(strip("a.dart", source), source)

    def test_triple_quoted_and_interpolated_strings(self):
        source = "final a = '''\n// inside\n${b('//', \"/*\")} # x\n''';\nfinal c = '${d} // e';\n"
        self.assertEqual(strip("a.dart", source), source)

    def test_comment_inside_an_interpolation_is_a_comment(self):
        self.assertEqual(
            strip("a.dart", "final a = '${b // gone\n}';\n"),
            "final a = '${b\n}';\n",
        )

    def test_nested_block_comments(self):
        self.assertEqual(strip("a.dart", "/* a /* b */ c */ int a;\n"), "int a;\n")

    def test_keeps_functional_comments(self):
        source = "// ignore_for_file: lint\n// dart format off\nint a; // ignore: lint\n// coverage:ignore-line\n"
        self.assertEqual(strip("a.dart", source), source)

    def test_drops_prose_after_a_directive(self):
        self.assertEqual(
            strip("a.dart", "int a; // ignore: lint // because\n"),
            "int a; // ignore: lint\n",
        )

    def test_drops_dash_prose_after_a_directive(self):
        self.assertEqual(strip("a.dart", "int a; // ignore: lint - because\n"), "int a; // ignore: lint\n")

    def test_block_comment_between_tokens_keeps_them_apart(self):
        self.assertEqual(strip("a.dart", "int/**/a;\n"), "int a;\n")

    def test_collapses_blank_lines_and_drops_a_header(self):
        source = "// Header\n\nint a;\n\n// note\n\nint b;\n"
        self.assertEqual(strip("a.dart", source), "int a;\n\nint b;\n")

    def test_keeps_blank_lines_without_comments(self):
        source = "int a;\n\n\nint b;\n"
        self.assertEqual(strip("a.dart", source), source)

    def test_idempotent(self):
        once = strip("a.dart", "// a\nint a; // b\n\n\n// c\nint b;\n")
        self.assertEqual(strip("a.dart", once), once)

    def test_script_tag_is_not_a_comment(self):
        source = "#!/usr/bin/env dart\nvoid main() {}\n"
        self.assertEqual(strip("a.dart", source), source)


class KotlinTest(unittest.TestCase):
    def test_strings_chars_and_raw_strings(self):
        source = 'val a = "http://x"\nval b = \'"\'\nval c = """\n// not\n${"/*"}\n"""\n'
        self.assertEqual(strip("a.kt", source), source)

    def test_removes_kdoc_and_line_comments(self):
        self.assertEqual(strip("a.kt", "/** Doc. */\nval a = 1 // x\n"), "val a = 1\n")


class PythonTest(unittest.TestCase):
    def test_comments_and_docstrings(self):
        source = (
            '"""Module."""\nimport os  # why\n\n\ndef f():\n    """Doc."""\n    return "# kept"\n\n\n'
            'def g():\n    """Only a doc."""\n'
        )
        self.assertEqual(
            strip("a.py", source),
            'import os\n\n\ndef f():\n    return "# kept"\n\n\ndef g():\n    pass\n',
        )

    def test_keeps_directives_and_the_module_doc_that_is_used(self):
        source = (
            '#!/usr/bin/env python3\n# -*- coding: utf-8 -*-\n"""Usage."""\n'
            "import os  # noqa: F401\nprint(__doc__)  # x\n"
        )
        self.assertEqual(
            strip("a.py", source),
            '#!/usr/bin/env python3\n# -*- coding: utf-8 -*-\n"""Usage."""\n'
            "import os  # noqa: F401\nprint(__doc__)\n",
        )

    def test_keeps_two_blank_lines_between_definitions(self):
        source = "def a():\n    pass\n\n\n# note\n\n\ndef b():\n    pass\n"
        self.assertEqual(strip("a.py", source), "def a():\n    pass\n\n\ndef b():\n    pass\n")


class ShellTest(unittest.TestCase):
    def test_comments_and_quotes(self):
        source = "#!/bin/sh\n# gone\necho \"a # b\" '# c' ${#x} $# # tail\n"
        self.assertEqual(strip("a.sh", source), "#!/bin/sh\necho \"a # b\" '# c' ${#x} $#\n")

    def test_heredoc_body_is_kept(self):
        source = "cat <<EOF\n# data\nEOF\n# gone\n"
        self.assertEqual(strip("a.sh", source), "cat <<EOF\n# data\nEOF\n")

    def test_nested_quotes_in_command_substitution(self):
        source = 'x="$(tr -d "\'\\"")"\n# gone\ny=1\n'
        self.assertEqual(strip("a.sh", source), 'x="$(tr -d "\'\\"")"\ny=1\n')

    def test_here_string_is_not_a_heredoc(self):
        source = 'x=$(sed p <<<"$c")\n# gone\n'
        self.assertEqual(strip("a.sh", source), 'x=$(sed p <<<"$c")\n')

    def test_keeps_shellcheck_directive_without_prose(self):
        self.assertEqual(
            strip("a.sh", "# shellcheck disable=SC2086 # why\nls $x\n"),
            "# shellcheck disable=SC2086\nls $x\n",
        )


class YamlTest(unittest.TestCase):
    def test_comments_and_quotes(self):
        source = "# gone\na: 1 # gone\nb: 'x # y'\nc: \"#z\"\nd: x#y\n"
        self.assertEqual(strip("a.yml", source), "a: 1\nb: 'x # y'\nc: \"#z\"\nd: x#y\n")

    def test_block_scalar_text_is_data(self):
        source = "a: |\n  # text\n  more\nb: 1 # gone\n"
        self.assertEqual(strip("a.yml", source), "a: |\n  # text\n  more\nb: 1\n")

    def test_shell_comments_in_run_blocks_go(self):
        source = "steps:\n  - run: |\n      # gone\n      echo hi # gone\n  - run: ls\n"
        self.assertEqual(strip("a.yml", source), "steps:\n  - run: |\n      echo hi\n  - run: ls\n")

    def test_script_block_line_comments_go(self):
        source = "with:\n  script: |\n    // gone\n    const a = 'x';\n"
        self.assertEqual(strip("a.yml", source), "with:\n  script: |\n    const a = 'x';\n")

    def test_keeps_pin_versions_and_language_server_directive(self):
        sha = "a" * 40
        source = f"# yaml-language-server: $schema=x\nsteps:\n  - uses: actions/checkout@{sha} # v7\n"
        self.assertEqual(strip("a.yml", source), source)


class OtherTest(unittest.TestCase):
    def test_properties_and_nix(self):
        self.assertEqual(strip("a.properties", "# gone\na=b # not a comment\n"), "a=b # not a comment\n")
        self.assertEqual(
            strip("a.nix", "# gone\n{ a = \"#x\"; b = ''# y''; } # tail\n"),
            "{ a = \"#x\"; b = ''# y''; }\n",
        )

    def test_check_alone_covers_the_repository(self):
        self.assertEqual(strip_comments.main(["--check"]), 0)

    def test_scope(self):
        self.assertTrue(strip_comments.in_scope("tool/a.dart"))
        for path in ("docs/a.dart", "a.md", "a.arb", "a.json", ".specify/a.sh", "third_party/a.dart"):
            self.assertFalse(strip_comments.in_scope(path), path)


if __name__ == "__main__":
    unittest.main()
