#!/usr/bin/env python3
"""Walks the screens of user stories 1 to 4 for the accessibility pass (docs/release-checks.md).

    walk.py SERIAL OUT_DIR [FLOW...]
    walk.py --talkback SERIAL OUT_DIR [FLOW...]

The app must hold Radarr (with the movie "Big Buck Bunny" in its queue), Sonarr (with "Pioneer
One") and qBittorrent, as the connection check leaves it. Nothing is changed on the device or the
servers: forms and dialogs are left without confirming.

Every screen is saved to OUT_DIR as a screenshot per scroll position, with what the accessibility
tree says in a .txt beside it. Set the text size before running it:

    adb -s SERIAL shell settings put system font_scale 2.0

Exits with 1 if a flow could not be walked to its end. Findings do not change that: read them.

Read the screenshots: a release build draws no overflow stripes and logs no overflow. A "small"
finding is false where the control is cut off by the edge of a scrolled page or dialog.

With --talkback, TalkBack is turned on at each screen and swiped through it (see talkback.py), and
what it says is saved instead. It must have been started once on the device before, so that its
first-run questions are answered. Use text size 1.0 for this.
"""

import pathlib
import sys
import time
import traceback

import talkback
from ui import PACKAGE, Device, audit


class Walk:
    def __init__(self, serial, out, speech=False):
        self.speech = speech
        self.device = Device(serial)
        self.out = pathlib.Path(out)
        self.out.mkdir(parents=True, exist_ok=True)
        self.findings = {}

    def launch(self):
        self.device.shell(f"am force-stop {PACKAGE}")
        self.device.launch()
        time.sleep(3)

    def tap(self, label, index=0):
        """Taps, scrolling down to reach it."""
        for _ in range(8):
            if self.device.find(label, timeout=3):
                self.device.tap(label, index)
                time.sleep(1)
                return
            self.device.swipe_up()
        raise RuntimeError(f"not reached: {label}")

    def listen(self, name):
        talkback.enable(self.device)
        print("--", name, flush=True)
        try:
            lines = talkback.read(self.device, 60)
            (self.out / f"{name}.speech.txt").write_text("\n".join(lines) + "\n")
        finally:
            # Left on, it would be in the way of the taps that follow.
            talkback.disable(self.device)
        time.sleep(1)

    def screen(self, name, scrolls=4):
        time.sleep(2)
        # Whatever else is on screen would be saved as this screen of the app.
        self.device.app_nodes()
        if self.speech:
            self.listen(name)
            return
        lines = []
        problems = []
        seen = None
        for position in range(scrolls + 1):
            nodes = [n.line() for n in self.device.nodes() if n.label or n.clickable]
            if nodes == seen:
                break
            seen = nodes
            self.device.shot(self.out / f"{name}-{position}.png")
            lines += [f"-- position {position}", *nodes]
            problems += [p for p in audit(self.device) if p not in problems]
            if position < scrolls:
                self.device.swipe_up()
        (self.out / f"{name}.txt").write_text("\n".join(lines) + "\n")
        self.findings[name] = problems
        print(name, "ok" if not problems else problems, flush=True)

    # The flows, by story.

    def home(self):
        self.launch()
        self.screen("home")

    def add_service(self):
        self.launch()
        self.tap("More ~")
        self.tap("Services")
        self.screen("services")
        self.tap("Add service")
        self.screen("service-picker", 1)
        self.launch()
        self.tap("More ~")
        self.tap("Services")
        self.tap("Add service")
        self.tap("Sonarr ~ Series")
        self.screen("add-form", 2)
        self.device.swipe_up()
        self.launch()
        self.tap("More ~")
        self.tap("Services")
        self.tap("Add service")
        self.tap("Sonarr ~ Series")
        self.tap("Address")
        self.device.type("https://10.0.2.2:28443/sonarr")
        self.tap("API key")
        self.device.type("not-a-key")
        self.device.back()
        self.tap("Test connection")
        time.sleep(4)
        self.screen("add-form-untrusted", 2)
        self.tap("Review certificate")
        self.screen("certificate-review")

    def browse(self):
        self.launch()
        self.tap("Library ~")
        self.screen("library-movies", 2)
        self.launch()
        self.tap("Library ~")
        self.tap("Sort")
        self.screen("library-sort", 2)
        self.launch()
        self.tap("Library ~")
        self.tap("Filters")
        self.screen("library-filters", 3)
        self.launch()
        self.tap("Library ~")
        self.tap("Big Buck Bunny")
        self.screen("movie", 8)
        self.launch()
        self.tap("Library ~")
        self.tap("Series ~")
        self.tap("Pioneer One")
        self.screen("series", 8)

    def search_add(self):
        self.launch()
        self.tap("Search")
        self.device.type("Cosmos Laundromat")
        self.device.shell("input keyevent ENTER")
        time.sleep(10)
        self.screen("search-results", 2)
        self.launch()
        self.tap("Search")
        self.device.type("Cosmos Laundromat")
        self.device.shell("input keyevent ENTER")
        time.sleep(10)
        self.tap("Cosmos Laundromat ~")
        self.screen("add-title", 4)
        self.tap("Add", -1)
        self.screen("add-sheet", 4)

    def activity(self):
        self.launch()
        self.tap("Activity ~")
        time.sleep(3)
        self.screen("queue", 2)
        self.launch()
        self.tap("Activity ~")
        self.tap("Big.Buck")
        self.screen("queue-entry", 3)
        self.tap("Remove from queue")
        self.screen("queue-remove", 2)
        self.launch()
        self.tap("Activity ~")
        self.tap("History ~")
        time.sleep(3)
        self.screen("history", 2)
        self.launch()
        self.tap("Activity ~")
        self.tap("History ~")
        self.tap("Mark as failed:")
        self.screen("history-mark-failed", 2)
        self.launch()
        self.tap("More ~")
        self.tap("Blocklist")
        self.screen("blocklist", 2)

    def settings(self):
        self.launch()
        self.tap("More ~")
        self.screen("more", 1)
        self.tap("Settings")
        self.screen("settings", 3)
        self.launch()
        self.tap("More ~")
        self.tap("Settings")
        self.tap("Diagnostic log")
        self.screen("diagnostic-log", 1)


def main():
    args = sys.argv[1:]
    speech = args[:1] == ["--talkback"]
    args = args[speech:]
    if len(args) < 2:
        raise SystemExit(__doc__)
    walk = Walk(args[0], args[1], speech)
    flows = args[2:] or ["home", "add_service", "browse", "search_add", "activity", "settings"]
    failed = []
    for flow in flows:
        try:
            getattr(walk, flow)()
        except Exception:
            failed.append(flow)
            traceback.print_exc()
            try:
                walk.device.shot(walk.out / f"failed-{flow}.png")
            except Exception as error:
                print("no picture of the failure:", error)
    print("failed flows:", failed or "none")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
