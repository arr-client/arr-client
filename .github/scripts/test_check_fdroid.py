import pathlib
import tempfile
import unittest

from check_fdroid import check, missing_changelogs, version_code_problem
from check_version import parse

REPO = pathlib.Path(__file__).resolve().parents[2]


def write(root, name, text):
    path = pathlib.Path(root, "fastlane/metadata/android/en-US", name)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(text if isinstance(text, bytes) else text.encode("utf-8"))


def metadata(root, **changes):
    files = {"title.txt": "App\n", "short_description.txt": "Short\n", "full_description.txt": "Full\n",
             "changelogs/10001.txt": "Beta\n"}
    files.update(changes)
    for name, text in files.items():
        if text is not None:
            write(root, name, text)


class CheckFdroidTest(unittest.TestCase):
    def errors(self, **changes):
        with tempfile.TemporaryDirectory() as root:
            metadata(root, **changes)
            return check(root)

    def test_the_repository_metadata_passes(self):
        self.assertEqual(check(REPO), [])

    def test_accepts_metadata_at_the_limits(self):
        self.assertEqual(self.errors(**{"title.txt": "t" * 30 + "\n", "short_description.txt": "s" * 80,
                                        "full_description.txt": "f" * 4000,
                                        "changelogs/10001.txt": b"c" * 500}), [])

    def test_refuses_text_over_a_limit(self):
        self.assertEqual(len(self.errors(**{"title.txt": "t" * 31})), 1)
        self.assertEqual(len(self.errors(**{"short_description.txt": "s" * 81})), 1)
        self.assertEqual(len(self.errors(**{"full_description.txt": "f" * 4001})), 1)

    def test_counts_characters_of_descriptions_and_bytes_of_a_changelog(self):
        self.assertEqual(self.errors(**{"title.txt": "é" * 30}), [])
        self.assertEqual(self.errors(**{"changelogs/10001.txt": "é" * 250}), [])
        self.assertEqual(len(self.errors(**{"changelogs/10001.txt": "é" * 251})), 1)

    def test_refuses_a_missing_or_empty_file(self):
        self.assertEqual(len(self.errors(**{"title.txt": None})), 1)
        self.assertEqual(len(self.errors(**{"full_description.txt": " \n"})), 1)

    def test_refuses_an_empty_changelog(self):
        for text in ["", "\n", " \n"]:
            with self.subTest(text=text):
                self.assertEqual(len(self.errors(**{"changelogs/10001.txt": text})), 1)

    def test_requires_the_changelog_of_a_release(self):
        with tempfile.TemporaryDirectory() as root:
            metadata(root)
            self.assertEqual(missing_changelogs(root, 10001), [])
            self.assertEqual(len(missing_changelogs(root, 10002)), 1)

    def test_refuses_a_changelog_that_is_not_named_after_a_version_code(self):
        for name in ["default.txt", "0.1.0.txt", "010001.txt", "10001", "10001.md", "10000.txt",
                     "2100000001.txt"]:
            with self.subTest(name=name):
                self.assertEqual(len(self.errors(**{"changelogs/10001.txt": None,
                                                    f"changelogs/{name}": "x"})), 1)

    def test_version_codes_of_release_tags_are_accepted(self):
        for tag in ["v0.1.0-beta.1", "v0.1.0", "v1.2.3-beta.98", "v2000.99.99"]:
            with self.subTest(tag=tag):
                self.assertIsNone(version_code_problem(f"{parse(tag)[1]}.txt"))


if __name__ == "__main__":
    unittest.main()
