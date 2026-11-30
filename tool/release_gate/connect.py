#!/usr/bin/env python3
"""The connection check of docs/release-checks.md, on a freshly cleared app.

    connect.py SERIAL KEYS.json [--radarr-port N] [--https-port N] [--qbittorrent-port N]

Clears the app's data, then adds Radarr over HTTP, Sonarr over HTTPS with the dev stack's
self-signed certificate (accepting it), and qBittorrent with a user name and password, through the
screens. KEYS.json is what seed.py wrote. Exits with 1 at the first step whose expected text does
not appear.
"""

import argparse
import json
import pathlib
import time

from ui import PACKAGE, Device


def expect(device, label, timeout=40):
    if not device.find(label, timeout):
        shown = [n.name for n in device.nodes() if n.label]
        raise SystemExit(f"FAIL: no '{label}'. On screen: {shown}")
    print("ok:", label, flush=True)


def enter(device, field, text):
    device.tap(field)
    device.type(text)
    # Closes the keyboard, which would cover what is tapped next.
    device.back()


def finish(device, product):
    expect(device, f"Connected to {product}")
    # The button, where the title of the page does not say the same.
    device.tap("Add service")
    time.sleep(3)
    if any(n.cls == "EditText" for n in device.app_nodes()):
        raise SystemExit(f"FAIL: the form is still open, {product} was not saved")


def form(device, kind):
    device.tap("More ~")
    if not device.find("Manage profiles", 3):
        device.tap("Services")
    device.tap("Add service")
    device.tap(kind)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("serial")
    parser.add_argument("keys")
    parser.add_argument("--radarr-port", type=int, default=7878)
    parser.add_argument("--https-port", type=int, default=8443)
    parser.add_argument("--qbittorrent-port", type=int, default=8080)
    args = parser.parse_args()
    keys = json.loads(pathlib.Path(args.keys).read_text())
    device = Device(args.serial)

    if "Success" not in device.shell(f"pm clear {PACKAGE}"):
        raise SystemExit("FAIL: the app's data could not be cleared")
    device.launch()

    device.tap("Add service", timeout=40)
    device.tap("Radarr ~ Movies")
    enter(device, "Address", f"http://10.0.2.2:{args.radarr_port}")
    enter(device, "API key", keys["radarr"])
    device.tap("Test connection")
    # From Android 17 the system asks about the local network, after the app explains.
    if device.find("Allow local network access", 5):
        print("ok: local network explanation", flush=True)
        device.tap("Continue")
        device.tap("Allow")
    finish(device, "Radarr")

    form(device, "Sonarr ~ Series")
    enter(device, "Address", f"https://10.0.2.2:{args.https_port}/sonarr")
    enter(device, "API key", keys["sonarr"])
    device.tap("Test connection")
    expect(device, "Certificate not trusted")
    device.tap("Review certificate")
    expect(device, "SHA-256 fingerprint")
    print([n.name for n in device.nodes() if n.name.count(":") > 20], flush=True)
    for _ in range(2):
        device.swipe_up()
    device.tap("The fingerprint matches")
    device.tap("Trust this certificate")
    finish(device, "Sonarr")

    form(device, "qBittorrent ~ Download progress")
    device.tap("User name and password")
    enter(device, "Address", f"http://10.0.2.2:{args.qbittorrent_port}")
    enter(device, "User name", "admin")
    enter(device, "Password", keys["qbittorrent"])
    device.tap("Test connection")
    finish(device, "qBittorrent")
    print("connection check passed")


if __name__ == "__main__":
    main()
