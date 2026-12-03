import contextlib
import io
import itertools
import os
import sys
import time
import unittest
import xml.etree.ElementTree
from unittest import mock

import integration_host

APP_ON_TOP = f"  topResumedActivity=ActivityRecord{{1 u0 {integration_host.PACKAGE}/.MainActivity t1}}"
SHADE = '<node text="Imported" bounds="[0,0][100,20]"/><node text="A.Film" bounds="[10,40][90,60]"/>'


class FakeAdb:
    """A device whose screen is what `screen` says; a tap empties it."""

    def __init__(self, screen="", top=APP_ON_TOP):
        self.screen = screen
        self.top = top
        self.calls = []

    def __call__(self, *args):
        self.calls.append(args)
        if args[1:3] == ("dumpsys", "activity"):
            return self.top
        if args[1] == "uiautomator":
            return f"<?xml version='1.0' ?><hierarchy>{self.screen}</hierarchy>UI dumped"
        if args[1:3] == ("input", "tap"):
            self.screen = ""
        return ""


def device(adb):
    return integration_host.Device(run=adb, sleep=lambda _: None, clock=itertools.count().__next__)


class DeviceTest(unittest.TestCase):
    def test_taps_the_middle_of_the_notification_that_shows_the_text(self):
        adb = FakeAdb(SHADE)
        device(adb).perform("tap-notification", "A.Film")
        # The element has no children, so as a condition it would count as false.
        self.assertIn(("shell", "input", "tap", "50", "50"), adb.calls)

    def test_a_notification_that_is_not_shown_fails_and_closes_the_shade(self):
        adb = FakeAdb(SHADE)
        with self.assertRaisesRegex(integration_host.HostError, "B.Film.*Imported"):
            device(adb).perform("tap-notification", "B.Film")
        self.assertEqual(adb.calls[-1], ("shell", "cmd", "statusbar", "collapse"))

    def test_refuses_the_permission_question(self):
        adb = FakeAdb(
            '<node resource-id="x:id/permission_deny_button" bounds="[0,0][10,10]"/>',
            top="topResumedActivity=ActivityRecord{1 u0 x/.GrantPermissionsActivity t1}",
        )

        def run(*args):
            if args[1:3] == ("input", "tap"):
                adb.top = APP_ON_TOP
            return adb(*args)

        device(run).perform("refuse-permission", "")
        self.assertIn(("shell", "input", "tap", "5", "5"), adb.calls)

    def test_grants_the_permission(self):
        adb = FakeAdb()
        device(adb).perform("allow", "")
        self.assertEqual(
            adb.calls, [("shell", "pm", "grant", integration_host.PACKAGE, integration_host.PERMISSION)]
        )

    def test_an_unknown_action_fails(self):
        with self.assertRaises(integration_host.HostError):
            device(FakeAdb()).perform("reboot", "")


class TimeoutTest(unittest.TestCase):
    class Recording:
        stopped = False

        def perform(self, action, argument):
            pass

        def stop_app(self):
            self.stopped = True

    def test_a_hung_test_is_killed_with_all_it_started_and_fails(self):
        # The program starts a child that outlives it unless the whole group is killed.
        program = (
            "import subprocess, sys, time\n"
            "child = subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(60)'])\n"
            "print('CHILD', child.pid, flush=True)\n"
            "time.sleep(60)\n"
        )
        out = io.StringIO()
        device = self.Recording()
        started = time.monotonic()
        with contextlib.redirect_stdout(out):
            code = integration_host.run([sys.executable, "-c", program], cwd=".", device=device, timeout=1)
        self.assertEqual(code, 1)
        self.assertLess(time.monotonic() - started, 30)
        self.assertIn("Timed out after 1 s", out.getvalue())
        self.assertTrue(device.stopped)
        pid = int(out.getvalue().split("CHILD ")[1].split()[0])
        for _ in range(50):
            try:
                os.kill(pid, 0)
            except ProcessLookupError:
                break
            time.sleep(0.1)
        else:
            os.kill(pid, 9)
            self.fail("the child of the test was left running")

    def test_a_test_in_time_is_not_killed(self):
        device = self.Recording()
        with contextlib.redirect_stdout(io.StringIO()):
            code = integration_host.run([sys.executable, "-c", "print('ok')"], cwd=".", device=device, timeout=30)
        self.assertEqual(code, 0)
        self.assertFalse(device.stopped)

    def test_stopping_the_app_survives_a_failure_of_adb(self):
        def broken(*args, **kwargs):
            raise integration_host.HostError("no device")

        device(broken).stop_app()

    def test_stopping_the_app_gives_adb_only_a_short_time(self):
        calls = []

        def recording(*args, **kwargs):
            calls.append(kwargs)
            return ""

        device(recording).stop_app()
        self.assertEqual(calls, [{"timeout": integration_host.STOP_SECONDS}])
        self.assertLessEqual(integration_host.STOP_SECONDS, 10)


class RunTest(unittest.TestCase):
    def run_printing(self, lines, status=0, fails=()):
        """The exit status of a run of a program that prints lines, and the actions done."""
        done = []

        class Recording:
            def perform(self, action, argument):
                done.append((action, argument))
                if action in fails:
                    raise integration_host.HostError("no")

        program = f"import sys\nfor line in {lines!r}: print(line)\nsys.exit({status})"
        with contextlib.redirect_stdout(io.StringIO()):
            code = integration_host.run([sys.executable, "-c", program], cwd=".", device=Recording())
        return code, done

    def test_does_what_the_test_asks_once_each(self):
        code, done = self.run_printing(
            [
                "00:01 +0: a test",
                "HOST-ACTION 1 allow",
                "HOST-ACTION 2 tap-notification Open the app to see them.",
                # As a reporter repeats it.
                "HOST-ACTION 2 tap-notification Open the app to see them.",
            ]
        )
        self.assertEqual(code, 0)
        self.assertEqual(done, [("allow", ""), ("tap-notification", "Open the app to see them.")])

    def test_a_failed_test_fails(self):
        self.assertEqual(self.run_printing([], status=3)[0], 3)

    def test_a_failed_action_fails_a_test_that_passes(self):
        self.assertEqual(self.run_printing(["HOST-ACTION 1 allow"], fails=["allow"])[0], 1)


LOADING = "00:00 +0: loading /x/integration_test/a_test.dart"
STARTED = "00:05 +0: (setUpAll)"
FAILED_TEST = "01:10 +2 -1: shows the profile [E]"
DDS = "Failed to start Dart Development Service"


class ClassifyTest(unittest.TestCase):
    def test_a_file_that_passed_is_not_an_infrastructure_failure(self):
        self.assertIsNone(integration_host.classify([LOADING, DDS], failed_run=False))

    def test_the_signatures_of_the_infrastructure_are_recognised(self):
        for line in [
            DDS,
            "adb: device offline",
            "Unable to connect to adb daemon on port: 5037",
            "Error connecting to the service protocol: failed to connect",
            "The Dart VM service did not start in time",
        ]:
            reason = integration_host.classify([LOADING, line], failed_run=True)
            self.assertIn(line.strip()[:20], reason, line)

    def test_a_failed_test_is_never_infrastructure_whatever_else_the_output_says(self):
        for failure in [FAILED_TEST, "00:20 +3 -2: Some other test", "══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞══"]:
            lines = [LOADING, STARTED, DDS, "adb: device offline", failure]
            self.assertIsNone(integration_host.classify(lines, True, "host action x failed", True), failure)

    def test_a_file_that_does_not_load_has_no_failed_test_of_its_own(self):
        lines = [LOADING, "00:16 +0 -1: loading /x/a_test.dart [E]", DDS, "00:17 +0 -1: Some tests failed."]
        self.assertIn("Dart Development Service", integration_host.classify(lines, True))

    def test_a_failure_with_no_signature_is_the_tests_own(self):
        self.assertIsNone(integration_host.classify([LOADING, STARTED, "Expected: 1 Actual: 2"], True))
        self.assertIsNone(integration_host.classify([LOADING, STARTED], True, timed_out=False))

    def test_a_hang_before_any_test_began_is_infrastructure_but_a_hang_in_a_test_is_not(self):
        self.assertIn("no test began", integration_host.classify([LOADING, "Installing app..."], True, timed_out=True))
        self.assertIsNone(integration_host.classify([LOADING, STARTED, "00:30 +1: next test"], True, timed_out=True))

    def test_a_host_action_without_an_answer_is_infrastructure(self):
        reason = integration_host.classify([LOADING, STARTED], True, "host action allow failed: waited 30 s")
        self.assertIn("host action allow failed", reason)


class RunFileTest(unittest.TestCase):
    class Recording:
        def __init__(self, error=None):
            self.error = error
            self.stopped = False

        def perform(self, action, argument):
            if self.error:
                raise self.error

        def stop_app(self):
            self.stopped = True

    def run_printing(self, lines, error=None, status=0, timeout=None, hang=False):
        program = f"import sys, time\nfor line in {lines!r}: print(line, flush=True)\n"
        program += "time.sleep(60)\n" if hang else f"sys.exit({status})\n"
        device = self.Recording(error)
        out = io.StringIO()
        started = time.monotonic()
        with contextlib.redirect_stdout(out):
            result = integration_host.run_file([sys.executable, "-c", program], ".", device, timeout)
        return result, out.getvalue(), device, time.monotonic() - started

    def test_a_host_action_that_gets_no_answer_stops_the_test_at_once_and_is_infrastructure(self):
        (status, reason), out, device, seconds = self.run_printing(
            [STARTED, "HOST-ACTION 1 allow"], integration_host.InfraError("waited 30 s for x"), hang=True
        )
        self.assertEqual(status, 1)
        self.assertIn("host action allow failed: waited 30 s for x", reason)
        self.assertLess(seconds, 30)
        self.assertTrue(device.stopped)
        self.assertIn("the test is stopped", out)
        self.assertNotIn("Timed out", out)

    def test_a_host_action_that_cannot_be_done_is_the_tests_own_failure(self):
        (status, reason), _, _, _ = self.run_printing(
            [STARTED, "HOST-ACTION 1 allow"], integration_host.HostError("already allowed")
        )
        self.assertEqual((status, reason), (1, None))

    def test_a_failed_test_with_a_signature_is_not_infrastructure(self):
        (status, reason), _, _, _ = self.run_printing([LOADING, STARTED, DDS, FAILED_TEST], status=1)
        self.assertEqual((status, reason), (1, None))

    def test_a_failed_load_with_a_signature_is_infrastructure(self):
        (status, reason), _, _, _ = self.run_printing([LOADING, DDS], status=1)
        self.assertEqual(status, 1)
        self.assertIn("Dart Development Service", reason)

    def test_a_hang_before_any_test_is_infrastructure(self):
        (status, reason), out, _, _ = self.run_printing([LOADING], timeout=1, hang=True)
        self.assertEqual(status, 1)
        self.assertIn("no test began", reason)
        self.assertIn("Timed out after 1 s", out)

    def test_a_hang_in_a_test_is_not_infrastructure(self):
        (status, reason), _, _, _ = self.run_printing([LOADING, STARTED], timeout=1, hang=True)
        self.assertEqual((status, reason), (1, None))

    def test_a_pass_is_a_pass(self):
        self.assertEqual(self.run_printing([LOADING, STARTED, "00:06 +1: All tests passed!"])[0], (0, None))


class ResetTest(unittest.TestCase):
    def test_removes_the_app_reboots_waits_for_the_boot_and_turns_animations_off(self):
        booted = iter(["", "0", "1"])
        calls = []

        def adb(*args, timeout=None):
            calls.append(args)
            if args[:3] == ("shell", "getprop", "sys.boot_completed"):
                return next(booted)
            return ""

        integration_host.Device(run=adb, sleep=lambda _: None, clock=itertools.count().__next__).reset()
        self.assertEqual(calls[0], ("uninstall", integration_host.PACKAGE))
        self.assertEqual(calls[1], ("reboot",))
        self.assertEqual(sum(c[:3] == ("shell", "getprop", "sys.boot_completed") for c in calls), 3)
        self.assertIn(("shell", "settings", "put", "global", "animator_duration_scale", "0"), calls)

    def test_a_device_that_does_not_come_back_fails(self):
        def adb(*args, timeout=None):
            if args[:2] == ("shell", "getprop"):
                raise integration_host.InfraError("offline")
            return ""

        with self.assertRaisesRegex(integration_host.HostError, "did not boot"):
            integration_host.Device(run=adb, sleep=lambda _: None, clock=itertools.count(step=30).__next__).reset()

    def test_the_failure_to_remove_an_app_that_is_not_there_is_no_matter(self):
        def adb(*args, timeout=None):
            if args[0] == "uninstall":
                raise integration_host.InfraError("Failure [DELETE_FAILED_INTERNAL_ERROR]")
            return "1"

        integration_host.Device(run=adb, sleep=lambda _: None, clock=itertools.count().__next__).reset()


class DescribeTest(unittest.TestCase):
    def test_a_wait_in_vain_says_what_the_device_shows(self):
        adb = FakeAdb("", top="topResumedActivity=ActivityRecord{1 u0 x/.GrantPermissionsActivity t1}")

        def run(*args):
            if args[1] == "uiautomator":
                return "ERROR: could not get idle state."
            return adb(*args)

        with self.assertRaisesRegex(integration_host.InfraError, "waited 30 s.*GrantPermissions.*could not get idle state"):
            device(run).perform("refuse-permission", "")


if __name__ == "__main__":
    unittest.main()
