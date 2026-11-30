#!/usr/bin/env python3
"""Swipes through a screen with TalkBack and prints what it says (docs/release-checks.md).

    talkback.py SERIAL on                turns TalkBack on, with verbose logging (root adb)
    talkback.py SERIAL read [MAX]        swipes to the next item up to MAX times, from where it is
    talkback.py SERIAL off

Open the screen first, for example with `ui.py SERIAL tap LABEL`, which still works with TalkBack
on. The gestures are real touches (`sendevent` on the emulator's touchscreen), so they go through
TalkBack as a finger's do; `input swipe` does not. What is printed is what TalkBack hands to the
speech engine, taken from its log. Do not use `ui.py dump` or `audit` while reading: uiautomator
suspends accessibility services.
"""

import re
import sys
import time

from ui import Device

SERVICE = "com.google.android.marvin.talkback/com.google.android.marvin.talkback.TalkBackService"
PREFERENCES = (
    "/data/user_de/0/com.google.android.marvin.talkback/shared_prefs/"
    "com.google.android.marvin.talkback_preferences.xml"
)
TOUCHSCREEN = "/dev/input/event2"  # virtio_input_multi_touch_1: the first display


def gesture(device, points):
    """One finger through `points`, each a fraction of the screen's width and height."""
    events = ["3 47 0", "3 57 1", "1 330 1"]
    for x, y in points:
        events += [f"3 53 {int(x * 32767)}", f"3 54 {int(y * 32767)}", "3 58 512", "0 0 0"]
    events += ["3 57 4294967295", "1 330 0", "0 0 0"]
    device.shell(" && ".join(f"sendevent {TOUCHSCREEN} {event}" for event in events))


def swipe_right(device):
    gesture(device, [(0.2 + 0.1 * step, 0.5) for step in range(7)])


def spoken(device):
    """What TalkBack composed for the items that took its focus since the log was cleared."""
    log = device.shell("logcat -d -v raw")
    said = re.findall(r"TYPE_VIEW_ACCESSIBILITY_FOCUSED:\s+ttsOutput=(.*?)\s+queueMode=", log, re.DOTALL)
    return [text.strip() for text in said if text.strip()]


def read(device, count):
    """One line per swipe, until the screen's items come round again."""
    lines = []
    first = ""
    silent = 0
    stopped = False
    for step in range(count):
        device.shell("logcat -c")
        swipe_right(device)
        said = []
        end = time.monotonic() + 3
        while not said and time.monotonic() < end:
            time.sleep(0.5)
            said = spoken(device)
        text = " | ".join(s.replace("\n", " ~ ") for s in said)
        # Going round, TalkBack stops for one swipe and then starts again from the top. A title may
        # well come twice on a screen, so only a repeat after such a stop ends the reading.
        silent = 0 if text else silent + 1
        stopped = stopped or not text
        if silent == 3 or (stopped and text and text == first):
            break
        first = first or text
        lines.append(f"{step + 1:3}  {text}")
        print(lines[-1], flush=True)
    if not any(line.split(maxsplit=1)[1:] for line in lines):
        raise RuntimeError("TalkBack said nothing: is it on, with its log (`on`)?")
    return lines


def disable(device):
    device.shell('settings put secure enabled_accessibility_services ""')
    device.shell("settings put secure accessibility_enabled 0")


def enable(device):
    if device.shell("id -u").strip() != "0":
        raise SystemExit("adb is not root (`adb root`): TalkBack's log cannot be turned on")
    device.shell('settings put secure enabled_accessibility_services ""')
    device.shell("am force-stop com.google.android.marvin.talkback")
    # TalkBack writes its preferences at its first start; before that there is nothing to edit.
    logging = "map" in device.shell(f"cat {PREFERENCES}", check=False)
    if logging:
        if "pref_log_level" not in device.shell(f"cat {PREFERENCES}"):
            entry = '    <string name="pref_log_level">2</string>'
            device.shell(f"sed -i 's#</map>#{entry}\\n</map>#' {PREFERENCES}")
    device.shell(f"settings put secure enabled_accessibility_services {SERVICE}")
    device.shell("settings put secure accessibility_enabled 1")
    time.sleep(5)
    if "label=TalkBack" not in device.shell("dumpsys accessibility"):
        raise SystemExit("TalkBack did not start")
    if not logging:
        raise SystemExit("TalkBack is on for the first time, without its log: run `on` again")


def main():
    serial, command, *args = sys.argv[1:]
    device = Device(serial)
    if command == "on":
        enable(device)
    elif command == "read":
        read(device, int(args[0]) if args else 40)
    elif command == "off":
        disable(device)
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
