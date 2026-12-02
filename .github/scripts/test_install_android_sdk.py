import contextlib
import io
import pathlib
import tempfile
import types
import unittest

import install_android_sdk as sdk

SOURCE = "packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt"


class InstallAndroidSdkTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.home = pathlib.Path(directory.name)

    def fake_run(self, results):
        """Each call leaves a partial download behind, then returns the next status (the last repeats)."""
        calls = []

        def run(command):
            calls.append(command)
            (self.home / "ndk/1.2").mkdir(parents=True, exist_ok=True)
            (self.home / ".temp").mkdir(exist_ok=True)
            return types.SimpleNamespace(returncode=results[min(len(calls), len(results)) - 1])

        run.calls = calls
        return run

    def main(self, args, results):
        run = self.fake_run(results)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            status = sdk.main(args, env={"ANDROID_HOME": str(self.home)}, run=run, sleep=lambda _: None)
        return status, run.calls, out.getvalue()

    def test_installs_each_package_once_when_it_works(self):
        status, calls, _ = self.main(["a;1", "b;2"], [0])
        self.assertEqual(status, 0)
        self.assertEqual([c[2] for c in calls], ["a;1", "b;2"])

    def test_retries_after_a_failure(self):
        status, calls, _ = self.main(["ndk;1.2"], [1, 1, 0])
        self.assertEqual(status, 0)
        self.assertEqual(len(calls), 3)

    def test_fails_clearly_after_three_attempts_and_leaves_no_partial_download(self):
        status, calls, out = self.main(["ndk;1.2"], [1])
        self.assertEqual(status, 1)
        self.assertEqual(len(calls), 3)
        self.assertIn("Could not install ndk;1.2 in 3 attempts", out)
        self.assertFalse((self.home / "ndk/1.2").exists())
        self.assertFalse((self.home / ".temp").exists())

    def test_stops_at_the_first_package_that_fails(self):
        status, calls, _ = self.main(["ndk;1.2", "b;2"], [1])
        self.assertEqual(status, 1)
        self.assertEqual({c[2] for c in calls}, {"ndk;1.2"})

    def test_system_image_directory(self):
        self.assertEqual(
            sdk.package_dir("/s", "system-images;android-35;default;x86_64"),
            pathlib.Path("/s/system-images/android-35/default/x86_64"),
        )

    def test_reads_the_ndk_version_of_the_flutter_sdk(self):
        source = self.home / "sdk" / SOURCE
        source.parent.mkdir(parents=True)
        source.write_text('    val ndkVersion: String = "28.2.13676358"\n')
        (self.home / "sdk/bin").mkdir()
        self.assertEqual(sdk.flutter_ndk_version(self.home / "sdk/bin/flutter"), "28.2.13676358")

    def test_no_ndk_version_is_an_error(self):
        source = self.home / "sdk" / SOURCE
        source.parent.mkdir(parents=True)
        source.write_text("nothing\n")
        with self.assertRaises(ValueError):
            sdk.flutter_ndk_version(self.home / "sdk/bin/flutter")

    def test_needs_the_sdk_location(self):
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(sdk.main(["a;1"], env={}), 1)


if __name__ == "__main__":
    unittest.main()
