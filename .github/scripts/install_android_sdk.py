"""Installs Android SDK packages with sdkmanager, retrying a download that comes out corrupt.

Usage: install_android_sdk.py [--flutter-ndk] [PACKAGE...]. With --flutter-ndk, also installs the NDK
that Flutter's Gradle plugin asks for (flutter.ndkVersion), found from the flutter on the PATH. Gradle
would otherwise download it while it configures the build, and a corrupt download ("Error reading Zip
content") fails the build with no retry. Packages that are installed already are left alone, so the
emulator action that installs the same ones afterwards finds them there. Each package gets three
attempts; between them what the attempt left behind is removed. The SDK is ANDROID_HOME.
"""
import os
import pathlib
import re
import shutil
import subprocess
import sys
import time

ATTEMPTS = 3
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


def clean(sdk, package):
    shutil.rmtree(package_dir(sdk, package), ignore_errors=True)
    shutil.rmtree(pathlib.Path(sdk, ".temp"), ignore_errors=True)


def install(sdk, package, run=subprocess.run, sleep=time.sleep):
    """True once sdkmanager has installed the package."""
    for attempt in range(1, ATTEMPTS + 1):
        if run(["sdkmanager", "--install", package, "--channel=0"]).returncode == 0:
            return True
        print(f"Attempt {attempt} of {ATTEMPTS} to install {package} failed.", flush=True)
        clean(sdk, package)
        if attempt < ATTEMPTS:
            sleep(PAUSE)
    return False


def main(args, env=os.environ, run=subprocess.run, sleep=time.sleep):
    packages = [a for a in args if a != "--flutter-ndk"]
    if "--flutter-ndk" in args:
        packages.append("ndk;" + flutter_ndk_version(shutil.which("flutter")))
    sdk = env.get("ANDROID_HOME") or env.get("ANDROID_SDK_ROOT")
    if not sdk:
        print("ANDROID_HOME is not set.")
        return 1
    for package in packages:
        if not install(sdk, package, run, sleep):
            print(f"Could not install {package} in {ATTEMPTS} attempts: the download kept failing. Run the job again.")
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
