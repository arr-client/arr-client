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
STARTUP_SECONDS = 90
INSTALLED = re.compile(r"^Installing \S+\.apk")
LAUNCHER = re.compile(r"launcher", re.IGNORECASE)
BOOT_SECONDS = 120
DOWN_SECONDS = 30
RESET_SECONDS = 2 * STOP_SECONDS + (DOWN_SECONDS + STOP_SECONDS) + (BOOT_SECONDS + STOP_SECONDS) + 5 * STOP_SECONDS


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
TEST_PROGRESS = re.compile(r"^\s*\d\d:\d\d \+\d+(?: [~-]\d+)*: (?!loading )")
TEST_FAILURE = re.compile(r"^\s*\d\d:\d\d \+\d+(?: ~\d+)? -\d+: (?!loading |Some tests failed)|EXCEPTION CAUGHT BY")


class HostError(Exception):
    pass


class InfraError(HostError):
    pass


class WaitError(HostError):
    pass


class AppHang(WaitError):
    pass


class Reason(str):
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


SYSTEM_PACKAGES = (
    "android",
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
        end = self.clock() + WAIT_SECONDS
        while True:
            result = found()
            if result is not None and result is not False:
                return result
            if self.clock() > end:
                message = f"waited {WAIT_SECONDS} s for {what}; {self.describe()}"
                raise (WaitError if self.readable else InfraError)(message)
            self.sleep(0.5)

    def describe(self):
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
        text = dialog.strip()[:150]
        count = self.hangs[text] = self.hangs.get(text, 0) + 1
        if count == 1:
            names = sorted(set(re.findall(r"\b[a-z][a-z0-9_]*(?:\.[a-z0-9_]+)+\b", text)))
            named = "; package or process: " + ", ".join(names) if names else ""
            print(f"The system says another app is not responding: {text!r}{named}. Tapping Wait.", flush=True)
        elif count & (count - 1) == 0:
            print(f"The same dialog again, {count} times in all: {text!r}. Tapping Wait.", flush=True)

    def nodes(self):
        text = self.adb("exec-out", "uiautomator", "dump", "/dev/tty")
        start, end = text.find("<?xml"), text.rfind("</hierarchy>")
        if start < 0 or end < 0:
            self.readable = False
            says = f"the dump says {text.strip()[:100]!r}" if text.strip() else "the dump is empty"
            self.screen = f"unreadable, {says}"
            return []
        self.readable = True
        nodes = list(xml.etree.ElementTree.fromstring(text[start : end + len("</hierarchy>")]).iter("node"))
        for node in nodes:
            if node.get("resource-id") == "android:id/aerr_wait":
                dialog = " ".join(n.get("text", "") for n in nodes if n.get("package") == "android")
                if LABEL in dialog or PACKAGE in dialog:
                    raise AppHang(f"the system says {LABEL} is not responding: {dialog[:150]!r}")
                self.report_hang(dialog)
                self.tap(node)
                self.answered = True
                self.sleep(1)
                return []
        packages = sorted({node.get("package", "?") for node in nodes})
        texts = [node.get("text") for node in nodes if node.get("text") and node.get("package") in SYSTEM_PACKAGES][:15]
        self.screen = f"{len(nodes)} nodes of {', '.join(packages) or 'none'}; system texts {texts}"
        return nodes

    def tap(self, node):
        left, top, right, bottom = map(int, re.findall(r"-?\d+", node.get("bounds")))
        self.adb("shell", "input", "tap", str((left + right) // 2), str((top + bottom) // 2))

    def bring_app_to_front(self):
        self.adb("shell", "monkey", "-p", PACKAGE, "-c", "android.intent.category.LAUNCHER", "1", timeout=STOP_SECONDS)

    def back_to_the_app(self):
        brought = False

        def returned():
            nonlocal brought
            top = self.top_activity()
            if PACKAGE + "/" in top:
                return True
            if LAUNCHER.search(top):
                if not brought:
                    brought = True
                    print(f"The home screen is on top, not the app: bringing the app forward ({top.strip()[:100]}).", flush=True)
                    print("::warning::The way back from the system settings ended on the home screen; the app was brought forward.", flush=True)
                self.bring_app_to_front()
                self.sleep(1)
                return False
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
        self.adb("shell", "pm", "reset-permissions", timeout=STOP_SECONDS)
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
            raise type(error)(f"{error}; on screen: {seen}") from error
        self.wait_for("the shade to close", lambda: shown() is None)

    ACTIONS = {
        "refuse-permission": refuse_permission,
        "allow-in-system-settings": allow_in_system_settings,
        "allow": allow,
        "tap-notification": tap_notification,
    }

    def stop_app(self):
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
        for command, wait in (
            (("uninstall", PACKAGE), STOP_SECONDS),
            (("reboot",), STOP_SECONDS),
        ):
            try:
                self.adb(*command, timeout=wait)
            except (HostError, subprocess.TimeoutExpired):
                pass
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
        for setting in ("window_animation_scale", "transition_animation_scale", "animator_duration_scale"):
            self.adb("shell", "settings", "put", "global", setting, "0", timeout=STOP_SECONDS)
        self.adb("shell", "input", "keyevent", "KEYCODE_WAKEUP", timeout=STOP_SECONDS)
        self.adb("shell", "wm", "dismiss-keyguard", timeout=STOP_SECONDS)

    def perform(self, action, argument):
        if action not in self.ACTIONS:
            raise HostError(f"there is no action {action}")
        self.ACTIONS[action](self, argument)


def test_command(*args):
    serial = os.environ.get("ANDROID_SERIAL")
    return ["flutter", "test", "--reporter", "expanded", *(["-d", serial] if serial else []), *args]


def classify(lines, failed_run, infra_action=None, timed_out=False, start_hung=False):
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
    startup = STARTUP_SECONDS if startup is None else startup
    device = device or Device()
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
                if not request or request.group(1, 2, 3) in done:
                    continue
                done.add(request.group(1, 2, 3))
                try:
                    device.perform(request.group(2), request.group(3) or "")
                except (HostError, subprocess.TimeoutExpired) as error:
                    failed = True
                    print(f"Host action {request.group(2)} failed: {error}", flush=True)
                    if isinstance(error, (InfraError, WaitError, subprocess.TimeoutExpired)):
                        kind = "ui" if isinstance(error, WaitError) else "infrastructure"
                        infra_action = Reason(f"host action {request.group(2)} failed: {error}", kind)
                        print(f"The action got no answer ({kind}): the test is stopped.", flush=True)
                        kill(aborted)
                        break
        except BaseException:
            kill()
            raise
        finally:
            if timer:
                timer.cancel()
            if start_timer:
                start_timer.cancel()
        if aborted.is_set():
            process.wait()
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
    return run_file(command, cwd, device, timeout)[0]


if __name__ == "__main__":
    sys.exit(run(test_command(*sys.argv[1:]), cwd=APP))
