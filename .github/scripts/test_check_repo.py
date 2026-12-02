import json
import pathlib
import shutil
import subprocess
import sys
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).with_name("check_repo.py")


class CheckRepoWeightsTest(unittest.TestCase):
    def check(self, weights, files=("a_test.dart",)):
        """The exit status and output of check_repo.py on a repository with these files and weights."""
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        root = pathlib.Path(directory.name)
        (root / ".github/scripts").mkdir(parents=True)
        for script in (SCRIPT, SCRIPT.with_name("check_fdroid.py")):
            shutil.copy(script, root / ".github/scripts" / script.name)
        (root / ".github/labels.json").write_text("[]")
        (root / ".github/labeler.yml").write_text("")
        (root / ".github/scripts/integration_weights.json").write_text(json.dumps(weights))
        for file in files:
            path = root / "apps/arr_client/integration_test" / file
            path.parent.mkdir(parents=True, exist_ok=True)
            path.touch()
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


if __name__ == "__main__":
    unittest.main()
