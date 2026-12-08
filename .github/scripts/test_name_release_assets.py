import os
import pathlib
import subprocess
import sys
import tempfile
import unittest

from name_release_assets import collect, prefix

SCRIPT = pathlib.Path(__file__).with_name("name_release_assets.py")
COMMIT = "f47174bc9da09eb687202e72e7c0cdc149c73da2"
ABIS = ["arm64-v8a", "armeabi-v7a", "x86_64"]


class NameReleaseAssetsTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = pathlib.Path(directory.name)
        self.built = self.root / "flutter-apk"
        self.dist = self.root / "dist"
        self.built.mkdir()

    def build(self, *names):
        for name in names:
            (self.built / name).write_bytes(name.encode())

    def build_release(self):
        self.build(*(f"app-{abi}-release.apk" for abi in ABIS))

    def test_names_every_apk_with_the_tag_the_short_sha_and_the_abi(self):
        self.build_release()
        self.build("app-arm64-v8a-release.apk.sha1")
        names = collect("v0.5.0-beta.1", COMMIT, self.built, self.dist)
        self.assertEqual(names, [f"arr-client-v0.5.0-beta.1-f47174b-{abi}.apk" for abi in ABIS])
        self.assertEqual(sorted(path.name for path in self.dist.iterdir()), ["SHA256SUMS", *names])
        for abi, name in zip(ABIS, names):
            self.assertEqual((self.dist / name).read_bytes(), f"app-{abi}-release.apk".encode())

    def test_sha256sum_checks_the_downloaded_files(self):
        self.build_release()
        names = collect("v1.0.0", COMMIT, self.built, self.dist)
        checked = subprocess.run(
            ["sha256sum", "--check", "--strict", "SHA256SUMS"], cwd=self.dist, capture_output=True, text=True
        )
        self.assertEqual(checked.returncode, 0, checked.stderr)
        self.assertEqual(checked.stdout, "".join(f"{name}: OK\n" for name in names))

    def test_refuses_a_build_without_apks_or_with_an_unexpected_one(self):
        with self.assertRaises(ValueError):
            collect("v1.0.0", COMMIT, self.built, self.dist)
        for unexpected in ["app-release.apk", "app-x86_64-debug.apk"]:
            with self.subTest(unexpected=unexpected):
                self.build_release()
                self.build(unexpected)
                with self.assertRaises(ValueError):
                    collect("v1.0.0", COMMIT, self.built, self.dist)
                (self.built / unexpected).unlink()
        self.assertFalse(self.dist.exists())

    def test_refuses_anything_but_a_full_commit_sha(self):
        for commit in ["", "f47174b", "v1.0.0", COMMIT.upper()]:
            with self.subTest(commit=commit), self.assertRaises(ValueError):
                prefix("v1.0.0", commit)

    def test_takes_the_sha_from_the_checked_out_commit_not_the_annotated_tag(self):
        def git(*arguments):
            identity = ["-c", "user.name=test", "-c", "user.email=test@example.invalid"]
            signing = ["-c", "commit.gpgsign=false", "-c", "tag.gpgsign=false"]
            done = subprocess.run(
                ["git", *identity, *signing, *arguments], cwd=self.root, check=True, capture_output=True, text=True
            )
            return done.stdout.strip()

        git("init", "--quiet")
        git("commit", "--quiet", "--allow-empty", "-m", "release")
        git("tag", "-a", "v1.0.0", "-m", "v1.0.0")
        self.build_release()
        output = self.root / "output"
        subprocess.run(
            [sys.executable, str(SCRIPT), "v1.0.0", str(self.built), str(self.dist)],
            cwd=self.root,
            env={**os.environ, "GITHUB_OUTPUT": str(output)},
            check=True,
            capture_output=True,
        )
        stem = f"arr-client-v1.0.0-{git('rev-parse', 'HEAD')[:7]}"
        self.assertEqual(output.read_text(), f"prefix={stem}\n")
        self.assertTrue((self.dist / f"{stem}-arm64-v8a.apk").is_file())


if __name__ == "__main__":
    unittest.main()
