"""Runs one integration test and does for it what it cannot do from inside the app.

Usage: integration_host.py FILE [FLUTTER TEST OPTIONS], with FILE relative to apps/arr_client.

A test asks by printing `HOST-ACTION NUMBER ACTION [ARGUMENT]` (integration_test/support/host.dart).
The system's own screens and the notification shade are then driven with adb, which takes the device
that ANDROID_SERIAL names, or the only one. An action that cannot be done fails the run.
"""
import os
import pathlib
import re
import signal
import subprocess
import sys
import threading
import time
import xml.etree.ElementTree

APP = pathlib.Path(__file__).resolve().parents[2] / "apps/arr_client"
PACKAGE = "io.github.arrclient.app"
LABEL = "arr-client"
PERMISSION = "android.permission.POST_NOTIFICATIONS"
REQUEST = re.compile(r"HOST-ACTION (\d+) (\S+)(?: (.*\S))?\s*$")
WAIT_SECONDS = 30
STOP_SECONDS = 10


class HostError(Exception):
    pass


def adb(*args, timeout=60):
    done = subprocess.run(["adb", *args], capture_output=True, text=True, errors="replace", timeout=timeout)
    if done.returncode:
        raise HostError(f"adb {' '.join(args)}: {done.stderr.strip()}")
    return done.stdout


class Device:
    def __init__(self, run=adb, sleep=time.sleep, clock=time.monotonic):
        self.adb = run
        self.sleep = sleep
        self.clock = clock

    def wait_for(self, what, found):
        """What found() gives, as soon as it is neither None nor False."""
        end = self.clock() + WAIT_SECONDS
        while True:
            result = found()
            # Not `if result`: an element without children, as a button is, counts as false.
            if result is not None and result is not False:
                return result
            if self.clock() > end:
                raise HostError(f"waited {WAIT_SECONDS} s for {what}")
            self.sleep(0.5)

    def top_activity(self):
        for line in self.adb("shell", "dumpsys", "activity", "activities").splitlines():
            if "topResumedActivity=" in line or "mResumedActivity:" in line:
                return line
        return ""

    def nodes(self):
        """The elements on screen; none while the system cannot say."""
        text = self.adb("exec-out", "uiautomator", "dump", "/dev/tty")
        start, end = text.find("<?xml"), text.rfind("</hierarchy>")
        if start < 0 or end < 0:
            return []
        return list(xml.etree.ElementTree.fromstring(text[start : end + len("</hierarchy>")]).iter("node"))

    def tap(self, node):
        left, top, right, bottom = map(int, re.findall(r"-?\d+", node.get("bounds")))
        self.adb("shell", "input", "tap", str((left + right) // 2), str((top + bottom) // 2))

    def back_to_the_app(self):
        def returned():
            if PACKAGE + "/" in self.top_activity():
                return True
            self.adb("shell", "input", "keyevent", "BACK")
            self.sleep(1)
            return False

        self.wait_for("the app to be on top again", returned)

    def refuse_permission(self, _):
        self.wait_for("the permission question", lambda: "GrantPermissions" in self.top_activity())

        def deny():
            for node in self.nodes():
                if node.get("resource-id", "").endswith(":id/permission_deny_button"):
                    return node
            return None

        self.tap(self.wait_for("the button that refuses", deny))
        self.wait_for("the question to close", lambda: "GrantPermissions" not in self.top_activity())

    def system_settings(self):
        """The switch for all of the app's notifications, on the app's page of the system settings."""
        self.wait_for("the system settings", lambda: "com.android.settings/" in self.top_activity())

        def switch():
            nodes = self.nodes()
            if not any(LABEL in node.get("text", "") for node in nodes):
                return None
            return next((node for node in nodes if node.get("checkable") == "true"), None)

        return self.wait_for(f"the notification settings of {LABEL}", switch)

    def allow_in_system_settings(self, _):
        switch = self.system_settings()
        if switch.get("checked") == "true":
            raise HostError("the app's notifications are already allowed")
        self.tap(switch)
        self.wait_for("the switch to turn on", lambda: self.system_settings().get("checked") == "true" or None)
        self.back_to_the_app()

    def allow(self, _):
        self.adb("shell", "pm", "grant", PACKAGE, PERMISSION)

    def tap_notification(self, text):
        self.adb("shell", "cmd", "statusbar", "expand-notifications")

        def shown():
            return next((node for node in self.nodes() if node.get("text") == text), None)

        try:
            self.tap(self.wait_for(f"a notification that shows {text!r}", shown))
        except HostError as error:
            seen = [node.get("text") for node in self.nodes() if node.get("text")]
            self.adb("shell", "cmd", "statusbar", "collapse")
            raise HostError(f"{error}; on screen: {seen}") from error
        self.wait_for("the shade to close", lambda: shown() is None)

    ACTIONS = {
        "refuse-permission": refuse_permission,
        "allow-in-system-settings": allow_in_system_settings,
        "allow": allow,
        "tap-notification": tap_notification,
    }

    def stop_app(self):
        """Stops the app, so that the next test starts it afresh; a failure to is no matter."""
        # A short limit: this runs when a test hung, after the shard's deadline, and a hung adb must
        # not take a minute more of the margin that the deadline leaves before the job's limit.
        try:
            self.adb("shell", "am", "force-stop", PACKAGE, timeout=STOP_SECONDS)
        except (HostError, subprocess.TimeoutExpired):
            pass

    def perform(self, action, argument):
        if action not in self.ACTIONS:
            raise HostError(f"there is no action {action}")
        self.ACTIONS[action](self, argument)


def test_command(*args):
    """`flutter test` with args, on the device that ANDROID_SERIAL names, if it does."""
    serial = os.environ.get("ANDROID_SERIAL")
    # A reporter that passes on a test's output as it comes. The one chosen on GitHub's runners
    # holds it until the test has ended, which the test waits out for what it asked.
    return ["flutter", "test", "--reporter", "expanded", *(["-d", serial] if serial else []), *args]


def run(command, cwd, device=None, timeout=None):
    """The exit status of the test that command runs, or 1 if an action failed or it ran longer than
    timeout seconds. Then the command and all it started are killed, and the app is stopped."""
    device = device or Device()
    failed = False
    timed_out = threading.Event()
    done = set()
    # Its own process group, so that the flutter tool, the Dart processes and what they started can
    # be killed together and none is left on the runner.
    with subprocess.Popen(
        command,
        cwd=cwd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        text=True,
        errors="replace",
        start_new_session=True,
    ) as process:

        def kill():
            timed_out.set()
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass

        timer = threading.Timer(timeout, kill) if timeout else None
        if timer:
            timer.daemon = True
            timer.start()
        try:
            for line in process.stdout:
                print(line, end="", flush=True)
                request = REQUEST.search(line)
                # A reporter may repeat a test's output, as when it sums up a failure.
                if not request or request.group(1, 2, 3) in done:
                    continue
                done.add(request.group(1, 2, 3))
                try:
                    device.perform(request.group(2), request.group(3) or "")
                except (HostError, subprocess.TimeoutExpired) as error:
                    failed = True
                    print(f"Host action {request.group(2)} failed: {error}", flush=True)
        except BaseException:
            kill()  # Not even an interrupt leaves the test running.
            raise
        finally:
            if timer:
                timer.cancel()
    # A test that ends just as the timer fires is reported as timed out, though it may have passed.
    if timed_out.is_set():
        print(f"Timed out after {timeout:g} s: {' '.join(command[-1:])} was killed.", flush=True)
        stop = getattr(device, "stop_app", None)
        if stop:
            stop()
        return 1
    return process.returncode or int(failed)


if __name__ == "__main__":
    sys.exit(run(test_command(*sys.argv[1:]), cwd=APP))
