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


if __name__ == "__main__":
    unittest.main()
