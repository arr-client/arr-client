import json
import pathlib
import shutil
import subprocess
import sys
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).with_name("check_repo.py")


class CheckRepoWeightsTest(unittest.TestCase):
    def write(self, root, files):
        for name, text in (files or {}).items():
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text)

    def check(self, weights, files=("a_test.dart",), decisions=None, tracked=None, untracked=None):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        root = pathlib.Path(directory.name)
        (root / ".github/scripts").mkdir(parents=True)
        for script in (SCRIPT, SCRIPT.with_name("check_fdroid.py")):
            shutil.copy(script, root / ".github/scripts" / script.name)
        (root / ".github/labels.json").write_text("[]")
        (root / ".github/labeler.yml").write_text("")
        (root / ".github/scripts/integration_weights.json").write_text(json.dumps(weights))
        for name, text in (decisions or {}).items():
            record = root / "docs/decisions" / name
            record.parent.mkdir(parents=True, exist_ok=True)
            record.write_text(text)
        for file in files:
            path = root / "apps/arr_client/integration_test" / file
            path.parent.mkdir(parents=True, exist_ok=True)
            path.touch()
        self.write(root, {"docs/release-checks.md": "[checks](release-checks/)\n", "docs/release-checks/a.md": "## A\n"})
        self.write(root, tracked)
        subprocess.run(["git", "init", "-q", str(root)], check=True)
        subprocess.run(["git", "-C", str(root), "add", "-A"], check=True)
        self.write(root, untracked)
        done = subprocess.run(
            [sys.executable, "-B", str(root / ".github/scripts/check_repo.py")], capture_output=True, text=True
        )
        return done.returncode, done.stdout

    def test_matching_positive_weights_pass(self):
        self.assertEqual(self.check({"integration_test/a_test.dart": 60.5})[0], 0)

    def test_a_file_without_a_weight_or_a_weight_without_a_file_fails(self):
        status, out = self.check({})
        self.assertEqual(status, 1)
        self.assertIn("add a weight", out)
        status, out = self.check({"integration_test/a_test.dart": 1, "integration_test/b_test.dart": 1})
        self.assertEqual(status, 1)
        self.assertIn("no such test file", out)

    def test_a_weight_that_is_not_a_positive_number_fails(self):
        for bad in ["60", None, 0, -1, True]:
            status, out = self.check({"integration_test/a_test.dart": bad})
            self.assertEqual(status, 1, bad)
            self.assertIn("must be a positive number", out)

    weights = {"integration_test/a_test.dart": 1}
    good = '---\ndate: 2026-12-07\ntitle: "One thing"\n---\n\nText.\n'

    def run_with(self, decisions):
        return self.check(self.weights, decisions=decisions)

    def test_a_complete_record_passes(self):
        self.assertEqual(self.run_with({"2026-12-07-one.md": self.good, "README.md": "x"})[0], 0)

    def test_a_record_missing_a_field_fails(self):
        bad = {
            "2026-12-07-a.md": "Text only",
            "2026-12-07-b.md": '---\ndate: 7 Dec\ntitle: "T"\n---\n\nText\n',
            "2026-12-08-c.md": self.good,
            "2026-12-07-d.md": '---\ndate: 2026-12-07\ntitle: ""\n---\n\nText\n',
            "2026-12-07-e.md": '---\ndate: 2026-12-07\ntitle: "T"\n---\n\n',
        }
        status, out = self.run_with(bad)
        self.assertEqual(status, 1)
        for name in bad:
            self.assertIn(name, out)

    def release_check(self, files):
        return self.check(self.weights, tracked={f"docs/release-checks/{name}": text for name, text in files.items()})

    def test_a_release_check_with_the_right_count_passes(self):
        text = "## One\n\nAll 2 steps below are unchecked.\n\n- [ ] a\n- [x] b\n- [ ] c\n"
        status, out = self.release_check({"one.md": text})
        self.assertEqual(status, 0, out)

    def test_a_release_check_with_a_wrong_count_says_the_right_one(self):
        text = "## One\n\nAll 3 steps below are unchecked.\n\n- [ ] a\n- [ ] b\n"
        status, out = self.release_check({"one.md": text})
        self.assertEqual(status, 1)
        self.assertIn("docs/release-checks/one.md: says All 3 steps below are unchecked but has 2 unticked boxes; write 2", out)

    def test_a_release_check_that_is_not_a_markdown_file_with_a_heading_fails(self):
        status, out = self.release_check({"one.txt": "## One\n", "two.md": "No heading\n"})
        self.assertEqual(status, 1)
        self.assertIn("one.txt: only .md files", out)
        self.assertIn("two.md: must start with a ## heading", out)

    def test_the_index_must_link_the_folder(self):
        status, out = self.check(self.weights, tracked={"docs/release-checks.md": "No link\n"})
        self.assertEqual(status, 1)
        self.assertIn("link the folder", out)

    def parity(self, summary, rows):
        table = "".join(f"| Row {n} | ours | {status} | files | none | note |\n" for n, status in enumerate(rows))
        text = "| Status | Rows |\n|---|---|\n" + "".join(f"| {key} | {value} |\n" for key, value in summary.items()) + table
        return self.check(self.weights, tracked={"docs/product/x-parity.md": text})

    def test_a_parity_summary_that_matches_the_table_passes(self):
        summary = {"Done": 2, "Partial": 1, "Missing": 0, "Out of scope": 1, "Total": 4}
        status, out = self.parity(summary, ["Done", "Done", "Partial", "Out of scope"])
        self.assertEqual(status, 0, out)

    def test_a_stale_parity_count_says_the_right_number(self):
        summary = {"Done": 2, "Partial": 1, "Missing": 0, "Out of scope": 1, "Total": 4}
        status, out = self.parity(summary, ["Done", "Done", "Done", "Partial", "Out of scope"])
        self.assertEqual(status, 1)
        self.assertIn("x-parity.md: the summary says Done 2 but the table has 3; write 3", out)
        self.assertIn("the summary says Total 4 but the table has 5; write 5", out)

    def test_a_duplicate_key_in_a_tracked_arb_or_json_file_fails(self):
        for name in ["lib/l10n/app_en.arb", "data/some file.json"]:
            status, out = self.check(self.weights, tracked={name: '{"title": "a", "title": "a"}'})
            self.assertEqual(status, 1, name)
            self.assertIn(f"{name}: duplicate key title", out)

    def test_a_duplicate_key_in_a_nested_object_fails(self):
        text = '{"@title": {"placeholders": [{"count": {}, "count": {}}]}}'
        status, out = self.check(self.weights, tracked={"app_en.arb": text})
        self.assertEqual(status, 1)
        self.assertIn("app_en.arb: duplicate key count", out)

    def test_the_same_key_in_different_objects_passes(self):
        text = '{"a": {"type": "x"}, "b": {"type": "x"}, "c": [{"type": 1}, {"type": 2}]}'
        self.assertEqual(self.check(self.weights, tracked={"app_en.arb": text})[0], 0)

    def test_an_untracked_file_or_one_that_is_not_json_is_left_alone(self):
        status, out = self.check(
            self.weights, tracked={"broken.json": "{"}, untracked={"scratch.json": '{"a": 1, "a": 2}'}
        )
        self.assertEqual(status, 0, out)


if __name__ == "__main__":
    unittest.main()
