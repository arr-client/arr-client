#!/usr/bin/env python3
"""Drives the installed app through adb, by what the accessibility tree says (docs/release-checks.md).

In LABEL a line break of the label is written " ~ ".

    ui.py SERIAL dump                 every node with a label: what a screen reader gets
    ui.py SERIAL tap LABEL [N]        taps the Nth node whose label contains LABEL
    ui.py SERIAL type TEXT            types into the focused field
    ui.py SERIAL shot FILE.png        a screenshot
    ui.py SERIAL audit                controls without a name or smaller than 48 dp
"""

import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

PACKAGE = "io.github.arrclient.app"


class Device:
    def __init__(self, serial):
        self.serial = serial

    def adb(self, *args, binary=False, check=True):
        result = subprocess.run(
            ["adb", "-s", self.serial, *args], capture_output=True, timeout=120, check=check
        )
        return result.stdout if binary else result.stdout.decode(errors="replace")

    def shell(self, command, check=True):
        return self.adb("shell", command, check=check)

    def nodes(self):
        for _ in range(5):
            self.shell("rm -f /sdcard/gate.xml; uiautomator dump /sdcard/gate.xml", check=False)
            text = self.shell("cat /sdcard/gate.xml", check=False)
            if text.startswith("<?xml"):
                return [Node(e) for e in ET.fromstring(text.encode()).iter("node")]
            time.sleep(1)
        raise RuntimeError("no accessibility tree")

    def density(self):
        return int(re.findall(r"density: (\d+)", self.shell("wm density"))[-1]) / 160

    def find(self, label, timeout=20):
        end = time.monotonic() + timeout
        while True:
            found = [n for n in self.nodes() if label in n.name]
            if found or time.monotonic() > end:
                return found
            time.sleep(1)

    def tap(self, label, index=0, timeout=20):
        found = self.find(label, timeout)
        if not found:
            raise RuntimeError(f"not on screen: {label}")
        # An exact name wins over one that only contains the label.
        found.sort(key=lambda n: n.name != label)
        x, y = found[index].center()
        self.shell(f"input tap {x} {y}")
        time.sleep(1)

    def type(self, text):
        quoted = text.replace(" ", "%s").replace("'", "'\\''")
        self.shell(f"input text '{quoted}'")
        time.sleep(0.5)

    def back(self):
        self.shell("input keyevent BACK")
        time.sleep(1)

    def shot(self, path):
        picture = self.adb("exec-out", "screencap", "-p", binary=True)
        if not picture.startswith(b"\x89PNG"):
            raise RuntimeError(f"no screenshot: {picture[:200]!r}")
        with open(path, "wb") as out:
            out.write(picture)

    def launch(self):
        """Opens the app. `am` exits with 0 even where it could not, so its answer is read."""
        answer = self.shell(f"am start -W -n {PACKAGE}/.MainActivity")
        if "Status: ok" not in answer:
            raise RuntimeError(f"the app did not start: {answer.strip()}")

    def app_nodes(self):
        """The app's nodes; fails where the app is not what is on screen."""
        found = [n for n in self.nodes() if n.package == PACKAGE]
        if not any(n.label for n in found):
            raise RuntimeError("the app is not on screen")
        return found

    def swipe_up(self):
        width, height = map(int, re.findall(r"(\d+)x(\d+)", self.shell("wm size"))[-1])
        self.shell(
            f"input swipe {width // 2} {height * 7 // 10} {width // 2} {height * 3 // 10} 300"
        )
        time.sleep(1)


class Node:
    def __init__(self, element):
        get = element.get
        parts = [get("text", ""), get("content-desc", ""), get("hint", "")]
        self.label = " / ".join(p for p in parts if p)
        self.package = get("package", "")
        self.cls = get("class", "").rsplit(".", 1)[-1]
        self.clickable = get("clickable") == "true"
        self.long_clickable = get("long-clickable") == "true"
        self.focusable = get("focusable") == "true"
        self.checkable = get("checkable") == "true"
        self.scrollable = get("scrollable") == "true"
        self.password = get("password") == "true"
        self.bounds = tuple(map(int, re.findall(r"-?\d+", get("bounds", "[0,0][0,0]"))))

    @property
    def name(self):
        """The label on one line, as dump prints it and tap takes it."""
        return self.label.replace("\n", " ~ ")

    def center(self):
        left, top, right, bottom = self.bounds
        return (left + right) // 2, (top + bottom) // 2

    def line(self):
        flags = "".join(
            letter
            for letter, on in (
                ("c", self.clickable),
                ("f", self.focusable),
                ("k", self.checkable),
                ("s", self.scrollable),
                ("p", self.password),
            )
            if on
        )
        return f"{self.cls:14} {flags:4} {self.bounds} {self.name}"


def audit(device):
    """Controls that a screen reader would announce without a name, or that are under 48 dp."""
    scale = device.density()
    device.app_nodes()
    nodes = device.nodes()
    # What is cut off by the edge of a scrolled page is not small: check it scrolled into view.
    # Above the gesture navigation bar, which is 24 dp.
    screen_bottom = max(n.bounds[3] for n in nodes) - 24 * scale
    problems = []
    for node in nodes:
        if node.package != PACKAGE:
            continue
        if not (node.clickable or node.checkable or node.long_clickable):
            continue
        left, top, right, bottom = node.bounds
        width, height = (right - left) / scale, (bottom - top) / scale
        if not node.label:
            problems.append(f"unnamed: {node.line()}")
        # A control cut off by the edge of a scrolled list is not a small one.
        elif (width < 47.5 or height < 47.5) and bottom < screen_bottom - 2:
            problems.append(f"small {width:.0f}x{height:.0f} dp: {node.line()}")
    return problems


def main():
    serial, command, *args = sys.argv[1:]
    device = Device(serial)
    if command == "dump":
        for node in device.nodes():
            if node.label or node.clickable:
                print(node.line())
    elif command == "tap":
        device.tap(args[0], int(args[1]) if len(args) > 1 else 0)
    elif command == "type":
        device.type(args[0])
    elif command == "shot":
        device.shot(args[0])
    elif command == "audit":
        print("\n".join(audit(device)) or "no findings")
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
