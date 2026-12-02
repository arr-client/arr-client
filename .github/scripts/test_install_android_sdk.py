import contextlib
import io
import pathlib
import tempfile
import time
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

        def run(command, timeout):
            calls.append((command, timeout))
            (self.home / "ndk/1.2").mkdir(parents=True, exist_ok=True)
            (self.home / ".temp").mkdir(exist_ok=True)
            return results[min(len(calls), len(results)) - 1]

        run.calls = calls
        return run

    def main(self, args, results):
        run = self.fake_run(results)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            status = sdk.main(args, env={"ANDROID_HOME": str(self.home)}, run=run, sleep=lambda _: None)
        return status, run.calls, out.getvalue()

    def complete(self, package):
        directory = sdk.package_dir(self.home, package)
        directory.mkdir(parents=True)
        (directory / "package.xml").touch()

    def test_installs_each_package_with_the_sdks_sdkmanager_and_a_timeout(self):
        status, calls, _ = self.main(["a;1", "b;2"], [0])
        self.assertEqual(status, 0)
        self.assertEqual([c[0][2] for c in calls], ["a;1", "b;2"])
        self.assertEqual(calls[0][0][0], str(self.home / "cmdline-tools/latest/bin/sdkmanager"))
        self.assertEqual(calls[0][1], sdk.ATTEMPT_TIMEOUT)

    def test_retries_after_a_failure(self):
        status, calls, _ = self.main(["ndk;1.2"], [1, None, 0])
        self.assertEqual(status, 0)
        self.assertEqual(len(calls), 3)

    def test_says_when_an_attempt_timed_out(self):
        _, _, out = self.main(["ndk;1.2"], [None, 0])
        self.assertIn("took more than", out)

    def test_fails_clearly_after_three_attempts_and_leaves_no_partial_download(self):
        status, calls, out = self.main(["ndk;1.2"], [1])
        self.assertEqual(status, 1)
        self.assertEqual(len(calls), 3)
        self.assertIn("Could not install ndk;1.2 in 3 attempts or", out)
        self.assertFalse((self.home / "ndk/1.2").exists())
        self.assertFalse((self.home / ".temp").exists())

    def test_all_the_packages_share_one_time_budget(self):
        now = [0.0]
        calls = []

        def run(command, timeout):
            calls.append((command[2], timeout))
            now[0] += timeout  # every attempt hangs until it is killed
            return None

        def sleep(seconds):
            now[0] += seconds

        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            status = sdk.main(["a;1", "b;2"], env={"ANDROID_HOME": str(self.home)}, run=run, sleep=sleep, clock=lambda: now[0])
        self.assertEqual(status, 1)
        self.assertEqual(calls, [("a;1", 300), ("a;1", 290)])
        self.assertLessEqual(now[0], sdk.TOTAL_BUDGET)
        self.assertIn("used up", out.getvalue())
        self.assertIn("Could not install a;1", out.getvalue())

    def test_a_package_that_is_slow_leaves_the_next_the_rest_of_the_budget(self):
        now = [0.0]
        limits = []

        def run(command, timeout):
            limits.append(timeout)
            now[0] += 200
            return 0

        with contextlib.redirect_stdout(io.StringIO()):
            status = sdk.main(["a;1", "b;2", "c;3", "d;4"], env={"ANDROID_HOME": str(self.home)}, run=run, clock=lambda: now[0])
        self.assertEqual(status, 1)
        self.assertEqual(limits, [300, 300, 200])
        self.assertEqual(now[0], 600)

    def test_leaves_an_installed_package_alone_and_does_not_run_sdkmanager(self):
        self.complete("emulator")
        status, calls, out = self.main(["emulator"], [1])
        self.assertEqual(status, 0)
        self.assertEqual(calls, [])
        self.assertIn("installed already", out)

    def test_never_removes_a_complete_package_when_a_later_attempt_fails(self):
        # The package becomes complete, yet sdkmanager fails (for instance fetching the manifest).
        calls = []

        def run(command, timeout):
            calls.append(command)
            if not sdk.installed(self.home, "ndk;1.2"):
                self.complete("ndk;1.2")
            return 1

        with contextlib.redirect_stdout(io.StringIO()):
            sdk.install(str(self.home), "ndk;1.2", run, lambda _: None)
        self.assertEqual(len(calls), 3)
        self.assertTrue(sdk.installed(self.home, "ndk;1.2"))

    def test_cleans_a_partial_package_but_keeps_a_complete_one(self):
        (self.home / "ndk/1.2").mkdir(parents=True)
        self.complete("emulator")
        sdk.clean(str(self.home), "ndk;1.2")
        sdk.clean(str(self.home), "emulator")
        self.assertFalse((self.home / "ndk/1.2").exists())
        self.assertTrue(sdk.installed(self.home, "emulator"))

    def test_stops_at_the_first_package_that_fails(self):
        status, calls, _ = self.main(["ndk;1.2", "b;2"], [1])
        self.assertEqual(status, 1)
        self.assertEqual({c[0][2] for c in calls}, {"ndk;1.2"})

    def test_system_image_directory(self):
        self.assertEqual(
            sdk.package_dir("/s", "system-images;android-35;default;x86_64"),
            pathlib.Path("/s/system-images/android-35/default/x86_64"),
        )

    def test_run_command_returns_the_exit_status(self):
        self.assertEqual(sdk.run_command(["true"], 10), 0)
        self.assertEqual(sdk.run_command(["false"], 10), 1)

    def test_run_command_kills_a_hung_command_and_what_it_started(self):
        marker = self.home / "survivor"
        started = time.monotonic()
        status = sdk.run_command(["sh", "-c", f"(sleep 2; touch {marker}) & sleep 30"], 0.5)
        self.assertIsNone(status)
        self.assertLess(time.monotonic() - started, 10)
        time.sleep(2.5)
        self.assertFalse(marker.exists())

    def test_run_command_reports_a_missing_program(self):
        with contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertEqual(sdk.run_command(["/no/such/sdkmanager"], 10), 127)
        self.assertIn("Cannot run", out.getvalue())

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
