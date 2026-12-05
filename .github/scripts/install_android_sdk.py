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
    root = pathlib.Path(flutter_bin).resolve().parent.parent
    source = root / "packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt"
    match = re.search(r'val ndkVersion: String = "([\d.]+)"', source.read_text())
    if not match:
        raise ValueError(f"no ndkVersion in {source}")
    return match.group(1)


def package_dir(sdk, package):
    return pathlib.Path(sdk, *package.split(";"))


def installed(sdk, package):
    return (package_dir(sdk, package) / "package.xml").is_file()


def clean(sdk, package):
    if not installed(sdk, package):
        shutil.rmtree(package_dir(sdk, package), ignore_errors=True)
    shutil.rmtree(pathlib.Path(sdk, ".temp"), ignore_errors=True)


def run_command(command, timeout=ATTEMPT_TIMEOUT):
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
