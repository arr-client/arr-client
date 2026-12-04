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

    def __call__(self, *args, **_):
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

    def test_a_failure_while_waiting_for_a_notification_keeps_its_kind(self):
        for kind in (integration_host.InfraError, integration_host.WaitError):
            adb = FakeAdb(SHADE)

            def run(*args):
                if args[1] == "uiautomator":
                    raise kind("the screen is gone")
                return adb(*args)

            with self.assertRaises(kind) as caught:
                device(run).perform("tap-notification", "A.Film")
            self.assertIn("the screen is gone", str(caught.exception))

    def test_a_missing_notification_is_a_wait_error_with_what_is_on_screen(self):
        with self.assertRaises(integration_host.WaitError) as caught:
            device(FakeAdb(SHADE)).perform("tap-notification", "B.Film")
        self.assertIn("on screen", str(caught.exception))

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

    def question(self, button):
        adb = FakeAdb(
            f'<node resource-id="x:id/{button}" bounds="[0,0][10,10]"/>',
            top="topResumedActivity=ActivityRecord{1 u0 x/.GrantPermissionsActivity t1}",
        )

        def run(*args):
            if args[1:3] == ("input", "tap"):
                adb.top = APP_ON_TOP
            return adb(*args)

        return adb, run

    def test_refuses_the_question_that_a_refusal_before_has_changed(self):
        adb, run = self.question("permission_deny_and_dont_ask_again_button")
        device(run).perform("refuse-permission", "")
        self.assertIn(("shell", "input", "tap", "5", "5"), adb.calls)

    def test_a_question_that_is_not_on_top_at_first_is_waited_for(self):
        adb, run = self.question("permission_deny_button")
        tops = iter([APP_ON_TOP, APP_ON_TOP, adb.top])

        def late(*args):
            if args[1:3] == ("dumpsys", "activity"):
                adb.top = next(tops, adb.top)
            return run(*args)

        device(late).perform("refuse-permission", "")
        self.assertIn(("shell", "input", "tap", "5", "5"), adb.calls)

    def test_a_system_dialog_that_says_an_app_does_not_respond_is_answered_with_wait(self):
        adb, run = self.question("permission_deny_button")
        covered = '<node resource-id="android:id/aerr_wait" package="android" bounds="[20,20][40,40]"/>'
        adb.screen = covered

        def answered(*args, **_):
            if args[1:3] == ("input", "tap") and args[3:] == ("30", "30"):
                adb.screen = '<node resource-id="x:id/permission_deny_button" bounds="[0,0][10,10]"/>'
                adb.calls.append(args)
                return ""
            return run(*args)

        device(answered).perform("refuse-permission", "")
        self.assertIn(("shell", "input", "tap", "30", "30"), adb.calls)

    def test_resets_the_permissions_of_the_device(self):
        adb = FakeAdb()
        with contextlib.redirect_stdout(io.StringIO()):
            device(adb).reset_permissions()
        self.assertEqual(adb.calls[0], ("shell", "pm", "reset-permissions"))

    def reset_saying(self, package_dump):
        def run(*args, **_):
            return package_dump if args[1:3] == ("dumpsys", "package") else ""

        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            device(run).reset_permissions()
        return out.getvalue()

    def test_a_reset_that_left_the_permission_granted_says_so_and_does_not_fail(self):
        said = self.reset_saying(f"    {integration_host.PERMISSION}: granted=true, flags=[ ]")
        self.assertIn("still granted", said)

    def test_a_reset_that_took_the_grant_away_says_so(self):
        said = self.reset_saying(f"    {integration_host.PERMISSION}: granted=false, flags=[ ]")
        self.assertIn("not granted", said)

    def test_a_reset_before_the_app_is_installed_says_so(self):
        self.assertIn("not installed yet", self.reset_saying("Unable to find package"))

    def test_a_reset_whose_state_cannot_be_read_says_so(self):
        def run(*args, **_):
            if args[1:3] == ("dumpsys", "package"):
                raise integration_host.InfraError("no answer")
            return ""

        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            device(run).reset_permissions()
        self.assertIn("could not be read", out.getvalue())

    def test_the_apps_own_not_responding_dialog_fails_at_once(self):
        label = integration_host.LABEL
        adb = FakeAdb(
            f'<node package="android" text="{label} isn\'t responding" bounds="[0,0][5,5]"/>'
            '<node resource-id="android:id/aerr_wait" package="android" bounds="[20,20][40,40]"/>'
        )
        with self.assertRaisesRegex(integration_host.AppHang, "not responding"):
            device(adb).nodes()
        self.assertNotIn(("shell", "input", "tap", "30", "30"), adb.calls)

    def test_the_way_back_to_the_app_answers_a_dialog_that_would_take_the_back_key(self):
        adb = FakeAdb(
            '<node resource-id="android:id/aerr_wait" package="android" bounds="[20,20][40,40]"/>',
            top="topResumedActivity=ActivityRecord{1 u0 com.android.settings/.S t1}",
        )

        def run(*args, **_):
            if args[1:3] == ("input", "tap"):
                adb.screen = ""
            if args[1:3] == ("input", "keyevent"):
                adb.top = APP_ON_TOP
            return adb(*args)

        with contextlib.redirect_stdout(io.StringIO()):
            device(run).back_to_the_app()
        calls = [c for c in adb.calls if c[1:3] in (("input", "tap"), ("input", "keyevent"))]
        self.assertEqual([c[1:3] for c in calls], [("input", "tap"), ("input", "keyevent")])

    def test_the_way_back_brings_the_app_forward_when_the_home_screen_is_on_top(self):
        adb = FakeAdb("", top="topResumedActivity=ActivityRecord{1 u0 com.android.launcher3/.uioverrides.QuickstepLauncher t7}")

        def run(*args, **_):
            if args[1] == "monkey":
                adb.top = APP_ON_TOP
            return adb(*args)

        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            device(run).back_to_the_app()
        self.assertIn(("shell", "monkey", "-p", integration_host.PACKAGE, "-c", "android.intent.category.LAUNCHER", "1"), adb.calls)
        self.assertNotIn(("shell", "input", "keyevent", "BACK"), adb.calls)
        self.assertIn("::warning::", out.getvalue())

    def test_the_way_back_still_fails_when_the_app_does_not_come_forward(self):
        adb = FakeAdb("", top="topResumedActivity=ActivityRecord{1 u0 com.android.launcher3/.L t7}")
        with contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaises(integration_host.WaitError):
                device(adb).back_to_the_app()

    def test_a_notification_is_tapped_only_where_two_readings_in_a_row_put_it(self):
        moved = '<node text="Imported" bounds="[0,0][100,20]"/><node text="A.Film" bounds="[10,%d][90,%d]"/>'
        positions = iter([(40, 60), (80, 100), (80, 100)])
        adb = FakeAdb(moved % next(positions))

        def run(*args, **_):
            if args[1] == "uiautomator" and adb.screen:
                out = adb(*args)
                try:
                    adb.screen = moved % next(positions)
                except StopIteration:
                    pass
                return out
            return adb(*args)

        device(run).perform("tap-notification", "A.Film")
        taps = [c for c in adb.calls if c[1:3] == ("input", "tap")]
        self.assertEqual(taps, [("shell", "input", "tap", "50", "90")])

    def test_a_not_responding_dialog_of_another_app_is_said_once_with_its_text_and_package(self):
        dev = device(FakeAdb())
        out = io.StringIO()
        for _ in range(3):
            dev.adb = FakeAdb(
                '<node package="android" text="Process com.maps.app has stopped responding" bounds="[0,0][5,5]"/>'
                '<node package="com.other.app" text="Secret" bounds="[0,0][5,5]"/>'
                '<node resource-id="android:id/aerr_wait" package="android" bounds="[20,20][40,40]"/>'
            )
            with contextlib.redirect_stdout(out):
                dev.nodes()
        lines = out.getvalue().splitlines()
        self.assertEqual(len(lines), 2)  # the first, and the second time
        self.assertIn("Process com.maps.app has stopped responding", lines[0])
        self.assertIn("package or process: com.maps.app", lines[0])
        self.assertNotIn("Secret", out.getvalue())
        self.assertIn("2 times in all", lines[1])

    def test_a_different_dialog_is_said_again(self):
        dev = device(FakeAdb())
        out = io.StringIO()
        for name in ("Maps", "Clock"):
            dev.adb = FakeAdb(
                f'<node package="android" text="{name} isn\'t responding" bounds="[0,0][5,5]"/>'
                '<node resource-id="android:id/aerr_wait" package="android" bounds="[20,20][40,40]"/>'
            )
            with contextlib.redirect_stdout(out):
                dev.nodes()
        self.assertIn("Maps", out.getvalue())
        self.assertIn("Clock", out.getvalue())

    def test_another_apps_not_responding_dialog_is_answered_with_wait(self):
        adb = FakeAdb(
            '<node package="android" text="Maps isn\'t responding" bounds="[0,0][5,5]"/>'
            '<node resource-id="android:id/aerr_wait" package="android" bounds="[20,20][40,40]"/>'
        )
        with contextlib.redirect_stdout(io.StringIO()):
            device(adb).nodes()
        self.assertIn(("shell", "input", "tap", "30", "30"), adb.calls)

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

    def test_the_permissions_are_reset_before_the_test_starts(self):
        order = []

        class Resetting:
            def reset_permissions(self):
                order.append("reset")

            def perform(self, action, argument):
                order.append(action)

        program = "print('HOST-ACTION 1 allow', flush=True)"
        with contextlib.redirect_stdout(io.StringIO()):
            integration_host.run([sys.executable, "-c", program], cwd=".", device=Resetting())
        self.assertEqual(order, ["reset", "allow"])

    def test_a_permission_reset_that_fails_does_not_fail_the_test(self):
        class Failing:
            def reset_permissions(self):
                raise integration_host.InfraError("adb is gone")

        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = integration_host.run([sys.executable, "-c", "pass"], cwd=".", device=Failing())
        self.assertEqual(code, 0)
        self.assertIn("could not be reset", out.getvalue())

    def test_a_failed_action_fails_a_test_that_passes(self):
        self.assertEqual(self.run_printing(["HOST-ACTION 1 allow"], fails=["allow"])[0], 1)


LOADING = "00:00 +0: loading /x/integration_test/a_test.dart"
STARTED = "00:05 +0: (setUpAll)"
INSTALLING = "Installing build/app/outputs/flutter-apk/app-debug.apk...          605ms"
FAILED_TEST = "01:10 +2 -1: shows the profile [E]"
DDS = "Failed to start Dart Development Service"


class ClassifyTest(unittest.TestCase):
    def test_a_file_that_passed_is_not_an_infrastructure_failure(self):
        self.assertIsNone(integration_host.classify([LOADING, DDS], failed_run=False))

    def test_the_signatures_of_the_infrastructure_are_recognised(self):
        for line in [
            DDS,
            "adb: device offline",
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

    def run_printing(self, lines, error=None, status=0, timeout=None, hang=False, startup=None):
        program = f"import sys, time\nfor line in {lines!r}: print(line, flush=True)\n"
        program += "time.sleep(60)\n" if hang else f"sys.exit({status})\n"
        device = self.Recording(error)
        out = io.StringIO()
        started = time.monotonic()
        with contextlib.redirect_stdout(out):
            result = integration_host.run_file([sys.executable, "-c", program], ".", device, timeout, startup)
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

    def test_a_screen_that_did_not_show_stops_the_test_at_once_but_is_not_called_infrastructure(self):
        (status, reason), out, device, seconds = self.run_printing(
            [STARTED, "HOST-ACTION 1 allow"], integration_host.WaitError("waited 30 s for the button"), hang=True
        )
        self.assertEqual(status, 1)
        self.assertEqual(integration_host.kind_of(reason), "ui")
        self.assertIn("waited 30 s for the button", reason)
        self.assertLess(seconds, 30)
        self.assertTrue(device.stopped)
        self.assertEqual(integration_host.kind_of(None), "infrastructure")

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

    def test_an_app_that_shows_no_test_soon_after_the_install_is_stopped_long_before_the_timeout(self):
        (status, reason), out, device, seconds = self.run_printing(
            [LOADING, INSTALLING], timeout=60, hang=True, startup=1
        )
        self.assertEqual(status, 1)
        self.assertEqual(integration_host.kind_of(reason), "infrastructure")
        self.assertIn("no test began within", reason)
        self.assertIn("No test began within 1 s of the install", out)
        self.assertNotIn("Timed out", out)
        self.assertLess(seconds, 30)
        self.assertTrue(device.stopped)

    def test_the_startup_limit_counts_from_the_install_not_from_the_build_before_it(self):
        (status, reason), out, _, _ = self.run_printing(
            [LOADING, "Running Gradle task 'assembleDebug'...", INSTALLING, STARTED, "00:06 +1: All tests passed!"],
            startup=1,
        )
        self.assertEqual((status, reason), (0, None))
        self.assertNotIn("No test began", out)

    def test_a_test_that_began_in_time_is_not_a_startup_hang_when_it_runs_long(self):
        (status, reason), out, _, _ = self.run_printing([LOADING, INSTALLING, STARTED], timeout=3, startup=1, hang=True)
        self.assertEqual((status, reason), (1, None))
        self.assertIn("Timed out after 3 s", out)
        self.assertNotIn("No test began", out)

    def test_a_hang_in_a_test_is_not_infrastructure(self):
        (status, reason), _, _, _ = self.run_printing([LOADING, STARTED], timeout=1, hang=True)
        self.assertEqual((status, reason), (1, None))

    def test_a_pass_is_a_pass(self):
        self.assertEqual(self.run_printing([LOADING, STARTED, "00:06 +1: All tests passed!"])[0], (0, None))


def booting(states, calls=None):
    """An adb that answers sys.boot_completed from states (an Exception fails the call) and anything else
    with nothing."""
    states = iter(states)

    def adb(*args, timeout=None):
        if calls is not None:
            calls.append(args)
        if args[:3] == ("shell", "getprop", "sys.boot_completed"):
            state = next(states)
            if isinstance(state, Exception):
                raise state
            return state
        return ""

    return adb


def reset(adb, step=1):
    integration_host.Device(run=adb, sleep=lambda _: None, clock=itertools.count(step=step).__next__).reset()


class ResetTest(unittest.TestCase):
    def test_removes_the_app_reboots_waits_for_the_boot_and_turns_animations_off(self):
        calls = []
        reset(booting(["", "0", "1"], calls))
        self.assertEqual(calls[0], ("uninstall", integration_host.PACKAGE))
        self.assertEqual(calls[1], ("reboot",))
        self.assertEqual(sum(c[:3] == ("shell", "getprop", "sys.boot_completed") for c in calls), 3)
        self.assertIn(("shell", "settings", "put", "global", "animator_duration_scale", "0"), calls)

    def test_the_boot_that_is_still_the_old_one_does_not_count(self):
        # boot_completed stays 1 for a moment after the reboot command: only the 1 after the
        # device was down is the new boot.
        calls = []
        offline = integration_host.InfraError("device offline")
        reset(booting(["1", "1", offline, "0", "1"], calls))
        polls = [c for c in calls if c[:3] == ("shell", "getprop", "sys.boot_completed")]
        self.assertEqual(len(polls), 5)
        self.assertIn(("shell", "wm", "dismiss-keyguard"), calls)
        # Nothing was set on the device before the new boot completed.
        self.assertGreater(calls.index(("shell", "wm", "dismiss-keyguard")), calls.index(polls[-1]))

    def test_a_device_that_never_goes_down_did_not_reboot(self):
        with self.assertRaisesRegex(integration_host.HostError, "did not restart"):
            reset(booting(["1"] * 100), step=10)

    def test_a_device_that_does_not_come_back_fails(self):
        with self.assertRaisesRegex(integration_host.HostError, "did not boot"):
            reset(booting([integration_host.InfraError("offline")] * 100), step=30)

    def test_the_failure_to_remove_an_app_that_is_not_there_is_no_matter(self):
        inner = booting(["0", "1"])

        def adb(*args, timeout=None):
            if args[0] == "uninstall":
                raise integration_host.InfraError("Failure [DELETE_FAILED_INTERNAL_ERROR]")
            return inner(*args, timeout=timeout)

        reset(adb)


GRANT = "topResumedActivity=ActivityRecord{1 u0 x/.GrantPermissionsActivity t1}"


class DescribeTest(unittest.TestCase):
    def wait_in_vain(self, screen, top=GRANT):
        adb = FakeAdb(screen, top=top)
        with self.assertRaises(integration_host.HostError) as caught:
            device(adb).perform("refuse-permission", "")
        return caught.exception

    def test_a_screen_without_the_button_is_a_failure_of_the_app_or_the_test_not_of_the_infrastructure(self):
        error = self.wait_in_vain('<node package="com.android.settings" text="Notifications" bounds="[0,0][1,1]"/>')
        self.assertIsInstance(error, integration_host.WaitError)
        self.assertNotIsInstance(error, integration_host.InfraError)

    def test_a_screen_that_cannot_be_read_is_infrastructure(self):
        adb = FakeAdb("", top=GRANT)

        def run(*args):
            if args[1] == "uiautomator":
                return "ERROR: could not get idle state."
            return adb(*args)

        with self.assertRaisesRegex(integration_host.InfraError, "GrantPermissions.*unreadable.*could not get idle state"):
            device(run).perform("refuse-permission", "")

    def test_the_message_says_where_the_device_is_and_shows_the_text_of_the_system_only(self):
        error = self.wait_in_vain(
            '<node package="com.android.settings" text="Allow notifications" bounds="[0,0][1,1]"/>'
            '<node package="com.google.android.permissioncontroller" text="Allow arr-client to send" bounds="[0,0][1,1]"/>'
            '<node package="io.github.arrclient.app" text="Radarr at secret.example.org" bounds="[0,0][1,1]"/>'
        )
        message = str(error)
        self.assertIn("GrantPermissionsActivity", message)
        self.assertIn("3 nodes", message)
        self.assertIn("io.github.arrclient.app", message)
        self.assertIn("Allow notifications", message)
        self.assertIn("Allow arr-client to send", message)
        self.assertNotIn("secret.example.org", message)

    def test_a_dialog_of_the_system_itself_shows_its_text(self):
        error = self.wait_in_vain('<node package="android" text="Settings isn\'t responding" bounds="[0,0][1,1]"/>')
        self.assertIn("1 nodes of android", str(error))
        self.assertIn("isn't responding", str(error))

    def test_an_empty_dump_is_infrastructure(self):
        adb = FakeAdb("", top=GRANT)

        def run(*args):
            return "" if args[1] == "uiautomator" else adb(*args)

        with self.assertRaisesRegex(integration_host.InfraError, "the dump is empty"):
            device(run).perform("refuse-permission", "")


if __name__ == "__main__":
    unittest.main()
