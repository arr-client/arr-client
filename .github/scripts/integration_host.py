"""Runs one integration test and does for it what it cannot do from inside the app.

Usage: integration_host.py FILE [FLUTTER TEST OPTIONS], with FILE relative to apps/arr_client.

A test asks by printing `HOST-ACTION NUMBER ACTION [ARGUMENT]` (integration_test/support/host.dart).
The system's own screens and the notification shade are then driven with adb, which takes the device
that ANDROID_SERIAL names, or the only one. An action that cannot be done fails the run. When the device does not answer in time, the run is
stopped at once, not left to hang, and is reported as an infrastructure failure (see classify), so
that integration_shard.py may reset the device and run the file again.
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
DENY_BUTTONS = (":id/permission_deny_button", ":id/permission_deny_and_dont_ask_again_button")
REQUEST = re.compile(r"HOST-ACTION (\d+) (\S+)(?: (.*\S))?\s*$")
WAIT_SECONDS = 30
STOP_SECONDS = 10
# After flutter has installed the app, a test begins within seconds (3 to 5 s in CI). A run that has
# printed no test progress this long after the install did not start the app, or never connected to
# it: it is stopped, as a failure of the infrastructure, instead of waiting for the file's whole timeout
# (several minutes, for a hang that a reset of the device ends).
STARTUP_SECONDS = 90
INSTALLED = re.compile(r"^Installing \S+\.apk")
LAUNCHER = re.compile(r"launcher", re.IGNORECASE)
BOOT_SECONDS = 120
DOWN_SECONDS = 30
# The longest a reset can take: the uninstall and the reboot, the waits for the old boot to end and
# the new one to complete (each with a last poll that may take STOP_SECONDS), and five settings.
RESET_SECONDS = 2 * STOP_SECONDS + (DOWN_SECONDS + STOP_SECONDS) + (BOOT_SECONDS + STOP_SECONDS) + 5 * STOP_SECONDS


# What a file that did not pass says when the emulator or the tools around it failed, not the app.
INFRA_SIGNATURES = [
    re.compile(pattern, re.IGNORECASE)
    for pattern in (
        r"Failed to start Dart Development Service",
        r"adb: device offline",
        r"adb: (?:error: )?(?:no devices|device .* not found)",
        r"Error connecting to the service protocol",
        r"(?:Dart VM|VM) [Ss]ervice.*(?:timed out|did not|never|unable to connect|failed to connect)",
    )
]
# A test that fails prints `NN:NN +P -F: name`; a file that does not load, `-F: loading FILE [E]`. Only
# the first is the app's or the test's own failure. An exception in the test framework is too.
TEST_PROGRESS = re.compile(r"^\s*\d\d:\d\d \+\d+(?: [~-]\d+)*: (?!loading )")
TEST_FAILURE = re.compile(r"^\s*\d\d:\d\d \+\d+(?: ~\d+)? -\d+: (?!loading |Some tests failed)|EXCEPTION CAUGHT BY")


class HostError(Exception):
    pass


class InfraError(HostError):
    """The device or adb gave no usable answer (adb failed or hung, the screen cannot be read): not
    what the test asked of the app."""


class WaitError(HostError):
    """A screen that the app should have shown did not appear: the app or the test is not in the state
    that the action assumed. That can be a bug, so it is not infrastructure."""


class AppHang(WaitError):
    """The system says the app itself does not respond: a hang of the app, a real bug."""


class Reason(str):
    """Why a file failed, and of what kind: "infrastructure", or "ui" for a wait in vain on a screen
    that the app should show, which is reported as a possible bug in the app or the test."""

    kind = "infrastructure"

    def __new__(cls, text, kind="infrastructure"):
        reason = super().__new__(cls, text)
        reason.kind = kind
        return reason


def kind_of(reason):
    return getattr(reason, "kind", "infrastructure")


def adb(*args, timeout=60):
    try:
        done = subprocess.run(["adb", *args], capture_output=True, text=True, errors="replace", timeout=timeout)
    except subprocess.TimeoutExpired as error:
        raise InfraError(f"adb {' '.join(args)}: no answer in {timeout} s") from error
    if done.returncode:
        raise InfraError(f"adb {' '.join(args)}: {done.stderr.strip()}")
    return done.stdout


# The screens of the system, whose text is safe in a public log; the app's own text never is.
SYSTEM_PACKAGES = (
    "android",  # The system's own dialogs, as one that says an app does not respond.
    "com.android.settings",
    "com.google.android.permissioncontroller",
    "com.android.permissioncontroller",
    "com.android.systemui",
)


class Device:
    def __init__(self, run=adb, sleep=time.sleep, clock=time.monotonic):
        self.adb = run
        self.sleep = sleep
        self.clock = clock
        self.screen = "no screen was dumped"
        self.readable = True
        self.answered = False
        self.hangs = {}

    def wait_for(self, what, found):
        """What found() gives, as soon as it is neither None nor False."""
        end = self.clock() + WAIT_SECONDS
        while True:
            result = found()
            # Not `if result`: an element without children, as a button is, counts as false.
            if result is not None and result is not False:
                return result
            if self.clock() > end:
                message = f"waited {WAIT_SECONDS} s for {what}; {self.describe()}"
                # A screen that cannot be read says nothing of the app.
                raise (WaitError if self.readable else InfraError)(message)
            self.sleep(0.5)

    def describe(self):
        """What the device shows, for the message of an action that waited in vain."""
        try:
            top = self.top_activity().strip() or "none"
        except (HostError, subprocess.TimeoutExpired) as error:
            top = f"unknown ({error})"
        return f"top activity: {top}; screen: {self.screen}"

    def top_activity(self):
        for line in self.adb("shell", "dumpsys", "activity", "activities").splitlines():
            if "topResumedActivity=" in line or "mResumedActivity:" in line:
                return line
        return ""

    def report_hang(self, dialog):
        """Says which app the system's dialog is about, once for each distinct dialog; a repeat is
        only counted (and said at the 2nd, 4th, 8th... time), so that the log is not full of it."""
        text = dialog.strip()[:150]
        count = self.hangs[text] = self.hangs.get(text, 0) + 1
        if count == 1:
            names = sorted(set(re.findall(r"\b[a-z][a-z0-9_]*(?:\.[a-z0-9_]+)+\b", text)))
            named = "; package or process: " + ", ".join(names) if names else ""
            print(f"The system says another app is not responding: {text!r}{named}. Tapping Wait.", flush=True)
        elif count & (count - 1) == 0:
            print(f"The same dialog again, {count} times in all: {text!r}. Tapping Wait.", flush=True)

    def nodes(self):
        """The elements on screen; none while the system cannot say."""
        text = self.adb("exec-out", "uiautomator", "dump", "/dev/tty")
        start, end = text.find("<?xml"), text.rfind("</hierarchy>")
        if start < 0 or end < 0:
            self.readable = False
            says = f"the dump says {text.strip()[:100]!r}" if text.strip() else "the dump is empty"
            self.screen = f"unreadable, {says}"
            return []
        self.readable = True
        nodes = list(xml.etree.ElementTree.fromstring(text[start : end + len("</hierarchy>")]).iter("node"))
        # The system's "isn't responding" dialog covers the screen that an action waits for, and ends
        # only when it is answered. The app is slow on a busy emulator, not wrong: let it go on.
        for node in nodes:
            if node.get("resource-id") == "android:id/aerr_wait":
                dialog = " ".join(n.get("text", "") for n in nodes if n.get("package") == "android")
                # The app's own hang is a bug to report, not to wait out.
                if LABEL in dialog or PACKAGE in dialog:
                    raise AppHang(f"the system says {LABEL} is not responding: {dialog[:150]!r}")
                self.report_hang(dialog)
                self.tap(node)
                self.answered = True
                self.sleep(1)
                return []
        packages = sorted({node.get("package", "?") for node in nodes})
        # The text only of the system's own screens: the app's is its users' data.
        texts = [node.get("text") for node in nodes if node.get("text") and node.get("package") in SYSTEM_PACKAGES][:15]
        self.screen = f"{len(nodes)} nodes of {', '.join(packages) or 'none'}; system texts {texts}"
        return nodes

    def tap(self, node):
        left, top, right, bottom = map(int, re.findall(r"-?\d+", node.get("bounds")))
        self.adb("shell", "input", "tap", str((left + right) // 2), str((top + bottom) // 2))

    def bring_app_to_front(self):
        """Starts the app's launcher intent, which brings its task forward as the launcher does."""
        self.adb("shell", "monkey", "-p", PACKAGE, "-c", "android.intent.category.LAUNCHER", "1", timeout=STOP_SECONDS)

    def back_to_the_app(self):
        brought = False

        def returned():
            nonlocal brought
            top = self.top_activity()
            if PACKAGE + "/" in top:
                return True
            # The home screen on top: the app's task is behind it (the system brings the home screen
            # forward when the launcher restarts, which a busy emulator makes it do), and BACK does
            # nothing more there. The app is running still; show it, as the user would by its icon.
            if LAUNCHER.search(top):
                if not brought:
                    brought = True
                    print(f"The home screen is on top, not the app: bringing the app forward ({top.strip()[:100]}).", flush=True)
                    print("::warning::The way back from the system settings ended on the home screen; the app was brought forward.", flush=True)
                self.bring_app_to_front()
                self.sleep(1)
                return False
            # A dialog of the system that says another app does not respond takes the BACK key, so
            # that it never reaches the settings: answer it first (nodes does). An unreadable screen
            # is no matter here, but the app's own hang is.
            try:
                self.answered = False
                self.nodes()
                if self.answered:
                    return False
            except AppHang:
                raise
            except HostError:
                pass
            self.adb("shell", "input", "keyevent", "BACK")
            self.sleep(1)
            return False

        self.wait_for("the app to be on top again", returned)

    def refuse_permission(self, _):
        """Answers "Don't allow". Once the user has refused, the question offers "Deny & don't ask
        again" in its place, under another id: either refuses. The question and its button are waited
        for together, for the question is not always the activity on top when it is first looked at."""

        def deny():
            if "GrantPermissions" not in self.top_activity():
                return None
            for node in self.nodes():
                if node.get("resource-id", "").endswith(DENY_BUTTONS):
                    return node
            return None

        self.tap(self.wait_for("the permission question and the button that refuses", deny))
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

    def reset_permissions(self):
        """Puts the runtime permissions of every app, the app's among them, back to what a first
        install has: not granted, and not asked for. What an earlier run or file on this device left
        (a refusal, which changes what the system's question looks like, or a grant) is gone."""
        self.adb("shell", "pm", "reset-permissions", timeout=STOP_SECONDS)
        # Look at the effect, so that a reset that did nothing is seen in the log. It is no failure:
        # the app may not be installed yet, which is the first-ask state too.
        try:
            package = self.adb("shell", "dumpsys", "package", PACKAGE, timeout=STOP_SECONDS)
        except (HostError, subprocess.TimeoutExpired) as error:
            print(f"Permissions reset; their state could not be read: {error}", flush=True)
            return
        compact = package.replace(" ", "")
        if f"{PERMISSION}:granted=true" in compact:
            print(f"Note: after the reset {PERMISSION} is still granted: the first test will not start "
                  "from the first-ask state.", flush=True)
        elif f"{PERMISSION}:granted=false" in compact:
            print("Permissions reset: the notification permission is not granted.", flush=True)
        else:
            print(f"Permissions reset; {PACKAGE} does not list {PERMISSION} (not installed yet).", flush=True)

    def tap_notification(self, text):
        self.adb("shell", "cmd", "statusbar", "expand-notifications")

        def shown():
            return next((node for node in self.nodes() if node.get("text") == text), None)

        # The shade slides open, and the system moves the notifications about as it regroups them
        # (the test has just taken the others away): a tap at where the notification was a moment
        # ago lands on another one, or on a group that opens the app without its payload. Tap it only
        # when two readings in a row put it in the same place.
        last = None

        def steady():
            nonlocal last
            node = shown()
            bounds = node.get("bounds") if node is not None else None
            before, last = last, bounds
            return node if bounds is not None and bounds == before else None

        try:
            self.tap(self.wait_for(f"a notification that shows {text!r}, in one place", steady))
        except HostError as error:
            seen = [node.get("text") for node in self.nodes() if node.get("text")]
            self.adb("shell", "cmd", "statusbar", "collapse")
            # The same class, so that the kind of failure (infrastructure, or a screen that did not show)
            # is kept for the stop and the classification.
            raise type(error)(f"{error}; on screen: {seen}") from error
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

    def booted(self):
        try:
            return self.adb("shell", "getprop", "sys.boot_completed", timeout=STOP_SECONDS).strip() == "1"
        except (HostError, subprocess.TimeoutExpired):
            return False

    def reset(self):
        """Gives the next file a device that works: the app removed, so that it asks for its
        permission afresh, and the system restarted, which ends a stuck screen or graphics state.
        Raises HostError if the device does not come back."""
        for command, wait in (
            (("uninstall", PACKAGE), STOP_SECONDS),
            (("reboot",), STOP_SECONDS),
        ):
            try:
                self.adb(*command, timeout=wait)
            except (HostError, subprocess.TimeoutExpired):
                pass  # An app that is not installed fails to uninstall; a reboot may cut adb short.
        # The device is still up for a moment after the command, with boot_completed still 1: wait
        # until it is down (adb fails or the property is not 1) before waiting for it to be up.
        end = self.clock() + DOWN_SECONDS
        while self.booted():
            if self.clock() > end:
                raise HostError(f"the device did not restart in {DOWN_SECONDS} s")
            self.sleep(1)
        end = self.clock() + BOOT_SECONDS
        while True:
            if self.booted():
                break
            if self.clock() > end:
                raise HostError(f"the device did not boot again in {BOOT_SECONDS} s")
            self.sleep(2)
        # What a fresh boot of the action leaves: no animations, and the screen awake and unlocked.
        for setting in ("window_animation_scale", "transition_animation_scale", "animator_duration_scale"):
            self.adb("shell", "settings", "put", "global", setting, "0", timeout=STOP_SECONDS)
        self.adb("shell", "input", "keyevent", "KEYCODE_WAKEUP", timeout=STOP_SECONDS)
        self.adb("shell", "wm", "dismiss-keyguard", timeout=STOP_SECONDS)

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


def classify(lines, failed_run, infra_action=None, timed_out=False, start_hung=False):
    """Why a file that did not pass failed for the infrastructure, or None if it did for itself.

    lines is the output of the run. A test that reported its own failure (or an exception of the
    test framework) is never infrastructure, whatever else the output says. Otherwise the reason is:
    the host failure (a Reason: of the infrastructure if adb or the screen dump failed, of kind "ui"
    for a screen that the app should have shown and did not), a signature of INFRA_SIGNATURES in the
    output (the output of flutter test only: the emulator's own noise at boot is not in it), or a
    hang before any test began (nothing but the loading of the file in minutes: the app or the Dart
    service never connected)."""
    if not failed_run:
        return None
    if any(TEST_FAILURE.search(line) for line in lines):
        return None
    if infra_action:
        return infra_action
    for line in lines:
        for signature in INFRA_SIGNATURES:
            if signature.search(line):
                return Reason(f"the output says: {line.strip()[:150]}")
    if (timed_out or start_hung) and not any(TEST_PROGRESS.search(line) for line in lines):
        if start_hung:
            return Reason(f"no test began within {STARTUP_SECONDS} s of the install")
        return Reason("no test began before the timeout")
    return None


def run_file(command, cwd, device=None, timeout=None, startup=None):
    """(status, reason): the status that run gives, and why the run failed for the infrastructure
    (see classify) or None. A run that has shown no test STARTUP_SECONDS (or startup) after the
    install of the app is stopped, for it did not start."""
    startup = STARTUP_SECONDS if startup is None else startup
    device = device or Device()
    # A known permission state at the start of every file, and so again on a retry. Before the test
    # starts the app, so that no process of it is ended by the change.
    reset_permissions = getattr(device, "reset_permissions", None)
    if reset_permissions:
        try:
            reset_permissions()
        except (HostError, subprocess.TimeoutExpired) as error:
            print(f"The permissions could not be reset before the test: {error}", flush=True)
    failed = False
    infra_action = None
    timed_out = threading.Event()
    aborted = threading.Event()
    start_hung = threading.Event()
    start_timer = None
    done = set()
    lines = []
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

        def kill(event=timed_out):
            event.set()
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass

        def watch_start():
            nonlocal start_timer
            start_timer = threading.Timer(startup, kill, (start_hung,))
            start_timer.daemon = True
            start_timer.start()

        timer = threading.Timer(timeout, kill) if timeout else None
        if timer:
            timer.daemon = True
            timer.start()
        try:
            for line in process.stdout:
                print(line, end="", flush=True)
                lines.append(line)
                if start_timer is None and INSTALLED.search(line):
                    watch_start()
                elif start_timer is not None and TEST_PROGRESS.search(line):
                    start_timer.cancel()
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
                    if isinstance(error, (InfraError, WaitError, subprocess.TimeoutExpired)):
                        # The test waits for what the action was to do, and hangs until its timeout.
                        kind = "ui" if isinstance(error, WaitError) else "infrastructure"
                        infra_action = Reason(f"host action {request.group(2)} failed: {error}", kind)
                        print(f"The action got no answer ({kind}): the test is stopped.", flush=True)
                        kill(aborted)
                        break
        except BaseException:
            kill()  # Not even an interrupt leaves the test running.
            raise
        finally:
            if timer:
                timer.cancel()
            if start_timer:
                start_timer.cancel()
        if aborted.is_set():
            process.wait()
    # A test that ends just as the timer fires is reported as timed out, though it may have passed.
    if timed_out.is_set():
        print(f"Timed out after {timeout:g} s: {' '.join(command[-1:])} was killed.", flush=True)
    if start_hung.is_set() and not timed_out.is_set():
        print(f"No test began within {startup:g} s of the install: {' '.join(command[-1:])} was killed.", flush=True)
    if timed_out.is_set() or aborted.is_set() or start_hung.is_set():
        stop = getattr(device, "stop_app", None)
        if stop:
            stop()
        status = 1
    else:
        status = process.returncode or int(failed)
    return status, classify(lines, bool(status), infra_action, timed_out.is_set(), start_hung.is_set())


def run(command, cwd, device=None, timeout=None):
    """The exit status of the test that command runs, or 1 if an action failed or it ran longer than
    timeout seconds. Then the command and all it started are killed, and the app is stopped."""
    return run_file(command, cwd, device, timeout)[0]


if __name__ == "__main__":
    sys.exit(run(test_command(*sys.argv[1:]), cwd=APP))
