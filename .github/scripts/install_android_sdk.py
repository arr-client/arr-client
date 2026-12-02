"""Installs Android SDK packages with sdkmanager, retrying a download that comes out corrupt.

Usage: install_android_sdk.py [--flutter-ndk] [PACKAGE...]. With --flutter-ndk, also installs the NDK
that Flutter's Gradle plugin asks for (flutter.ndkVersion), found from the flutter on the PATH. Gradle
would otherwise download it while it configures the build, and a corrupt download ("Error reading Zip
content") fails the build with no retry.

A package is installed when its directory holds package.xml, which sdkmanager writes last; one that
is installed already is not touched, so the emulator action that installs the same packages
afterwards finds them there. Each other package gets three attempts of five minutes at most (a hung
download is killed), and all the packages together ten minutes: no attempt starts or runs past that,
so the script ends with its own message and a step timeout above ten minutes never cuts it short.
Between attempts, a directory that has no package.xml is a partial download and is removed, along
with sdkmanager's .temp; a complete package is never removed. The SDK is ANDROID_HOME.
"""
import os
import pathlib
import re
import shutil
import signal
import subprocess
import sys
import time

ATTEMPTS = 3
ATTEMPT_TIMEOUT = 300
TOTAL_BUDGET = 600
PAUSE = 10


def flutter_ndk_version(flutter_bin):
    """The NDK version in the Flutter SDK that owns the flutter executable."""
    root = pathlib.Path(flutter_bin).resolve().parent.parent
    source = root / "packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt"
    match = re.search(r'val ndkVersion: String = "([\d.]+)"', source.read_text())
    if not match:
        raise ValueError(f"no ndkVersion in {source}")
    return match.group(1)


def package_dir(sdk, package):
    """Where sdkmanager puts a package: "ndk;1.2" in ndk/1.2, "system-images;a;b;c" in system-images/a/b/c."""
    return pathlib.Path(sdk, *package.split(";"))


def installed(sdk, package):
    return (package_dir(sdk, package) / "package.xml").is_file()


def clean(sdk, package):
    """Removes what a failed attempt may have left, but never a complete package."""
    if not installed(sdk, package):
        shutil.rmtree(package_dir(sdk, package), ignore_errors=True)
    shutil.rmtree(pathlib.Path(sdk, ".temp"), ignore_errors=True)


def run_command(command, timeout=ATTEMPT_TIMEOUT):
    """The exit status of the command, or None if it was killed after timeout seconds, with what it started."""
    try:
        process = subprocess.Popen(command, start_new_session=True)
    except OSError as error:
        print(f"Cannot run {command[0]}: {error}")
        return 127
    try:
        return process.wait(timeout)
    except subprocess.TimeoutExpired:
        os.killpg(process.pid, signal.SIGKILL)
        process.wait()
        return None


def install(sdk, package, run=run_command, sleep=time.sleep, deadline=float("inf"), clock=time.monotonic):
    """True once the package is installed. No attempt runs past the deadline, a time of the clock."""
    if installed(sdk, package):
        print(f"{package} is installed already.", flush=True)
        return True
    sdkmanager = str(pathlib.Path(sdk, "cmdline-tools/latest/bin/sdkmanager"))
    for attempt in range(1, ATTEMPTS + 1):
        limit = min(ATTEMPT_TIMEOUT, deadline - clock())
        if limit < 1:
            print(f"The {TOTAL_BUDGET} s for all the packages are used up.", flush=True)
            return False
        status = run([sdkmanager, "--install", package, "--channel=0"], limit)
        if status == 0:
            return True
        reason = f"took more than {limit:.0f} s" if status is None else f"exited {status}"
        print(f"Attempt {attempt} of {ATTEMPTS} to install {package} {reason}.", flush=True)
        clean(sdk, package)
        if attempt < ATTEMPTS:
            sleep(min(PAUSE, max(0, deadline - clock())))
    return False


def main(args, env=os.environ, run=run_command, sleep=time.sleep, clock=time.monotonic):
    packages = [a for a in args if a != "--flutter-ndk"]
    if "--flutter-ndk" in args:
        packages.append("ndk;" + flutter_ndk_version(shutil.which("flutter")))
    sdk = env.get("ANDROID_HOME") or env.get("ANDROID_SDK_ROOT")
    if not sdk:
        print("ANDROID_HOME is not set.")
        return 1
    deadline = clock() + TOTAL_BUDGET
    for package in packages:
        if not install(sdk, package, run, sleep, deadline, clock):
            print(f"Could not install {package} in {ATTEMPTS} attempts or {TOTAL_BUDGET} s: the download kept failing. Run the job again.")
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
