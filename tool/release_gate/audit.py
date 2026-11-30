#!/usr/bin/env python3
"""The secret and traffic audit of docs/release-checks.md (SC-006, SC-007).

    audit.py traffic APP.pcap KEYS.json [--since UNIX_TIME]
    audit.py device SERIAL KEYS.json OUT_DIR

`traffic` reads a capture of the app's own outgoing packets, taken on the device with
`tcpdump -i nflog:GROUP` behind an `iptables ... --uid-owner APP -j NFLOG` rule. It lists every
destination with its TLS server name or HTTP Host, and says where each secret was sent.

`device` needs a root adb. It searches logcat, every file of the app and a backup made by the
system's local backup transport for the secrets. KEYS.json maps a name to a secret.

`device` exits with 1 if it finds a secret or anything of the app in a backup. Both also exit
with 1, saying NOT CHECKED, where there was nothing to look at: an adb error, no root, an empty
logcat or capture, an app that was not set up, or a backup that did not run.
"""

import argparse
import base64
import collections
import ipaddress
import json
import pathlib
import re
import shlex
import struct
import subprocess
import sys

PACKAGE = "io.github.arrclient.app"


def forms(secret):
    """The ways a secret would show: as it is, URL or basic-auth safe, hex and UTF-16."""
    raw = secret.encode()
    found = {raw, raw.hex().encode(), secret.encode("utf-16-le")}
    # Base64 of the secret at each of the three alignments, without the unstable ends.
    for skip in range(3):
        encoded = base64.b64encode(b"\0" * skip + raw).rstrip(b"=")
        found.add(encoded[4 if skip else 0 : -2])
    return found


def secrets_in(data, secrets):
    return sorted(name for name, secret in secrets.items() if any(f in data for f in forms(secret)))


# Traffic.


def packets(path):
    """(time, IP packet) of a capture with link type NFLOG."""
    data = pathlib.Path(path).read_bytes()
    order = "<" if data[:4] in (b"\xd4\xc3\xb2\xa1", b"\x4d\x3c\xb2\xa1") else ">"
    link = struct.unpack(order + "I", data[20:24])[0]
    if link != 239:
        raise SystemExit(f"link type {link}, not NFLOG")
    at = 24
    while at + 16 <= len(data):
        seconds, _, length, _ = struct.unpack(order + "IIII", data[at : at + 16])
        frame = data[at + 16 : at + 16 + length]
        at += 16 + length
        tlv = 4
        while tlv + 4 <= len(frame):
            # The attribute headers are in the byte order of the device.
            size, kind = struct.unpack("<HH", frame[tlv : tlv + 4])
            if size < 4:
                break
            if kind == 9:  # NFULA_PAYLOAD
                yield seconds, frame[tlv + 4 : tlv + size]
            tlv += (size + 3) & ~3


def decode(ip):
    """(protocol, destination, destination port, source port, TCP sequence, payload)."""
    if ip[0] >> 4 == 4:
        header, protocol, destination = (ip[0] & 15) * 4, ip[9], ip[16:20]
    else:
        header, protocol, destination = 40, ip[6], ip[24:40]
    destination = str(ipaddress.ip_address(destination))
    body = ip[header:]
    if protocol == 6:
        source, port, sequence = struct.unpack(">HHI", body[:8])
        return "tcp", destination, port, source, sequence, body[(body[12] >> 4) * 4 :]
    if protocol == 17:
        source, port = struct.unpack(">HH", body[:4])
        return "udp", destination, port, source, 0, body[8:]
    return f"ip-{protocol}", destination, 0, 0, 0, b""


def server_name(stream):
    """The server name of a TLS ClientHello, or None."""
    if len(stream) < 44 or stream[0] != 0x16 or stream[5] != 1:
        return None
    try:
        at = 43
        at += 1 + stream[at]
        at += 2 + struct.unpack(">H", stream[at : at + 2])[0]
        at += 1 + stream[at]
        end = at + 2 + struct.unpack(">H", stream[at : at + 2])[0]
        at += 2
        while at + 4 <= end:
            kind, size = struct.unpack(">HH", stream[at : at + 4])
            if kind == 0:
                length = struct.unpack(">H", stream[at + 7 : at + 9])[0]
                return stream[at + 9 : at + 9 + length].decode()
            at += 4 + size
    except (IndexError, struct.error):
        pass
    return None


def traffic(path, secrets, since):
    flows = collections.defaultdict(dict)
    for seconds, ip in packets(path):
        if seconds < since:
            continue
        protocol, destination, port, source, sequence, payload = decode(ip)
        segments = flows[(protocol, destination, port, source)]
        if payload:
            key = sequence if protocol == "tcp" else len(segments)
            if len(payload) > len(segments.get(key, b"")):
                segments[key] = payload
    if not flows:
        fail(f"{path} holds no packet of the app" + (f" since {since}" if since else ""))

    destinations = collections.defaultdict(lambda: [0, set(), set(), set()])
    for (protocol, destination, port, _), segments in flows.items():
        stream = b"".join(segments[key] for key in sorted(segments))
        entry = destinations[(protocol, destination, port)]
        entry[0] += 1
        if name := server_name(stream):
            entry[1].add(f"TLS {name}")
        for host in re.findall(rb"\r\n[Hh]ost: *([^\r\n]+)", stream):
            entry[1].add(f"HTTP {host.decode(errors='replace')}")
        entry[2].update(secrets_in(stream, secrets))
        if stream.startswith((b"GET ", b"POST ", b"PUT ", b"DELETE ")):
            entry[3].add("cleartext")

    print(f"{'destination':40} flows  names / secrets in cleartext")
    for (protocol, destination, port), (count, names, found, _) in sorted(destinations.items()):
        print(f"{protocol} {destination} {port}".ljust(40), f"{count:5}  {', '.join(sorted(names))}")
        if found:
            print(f"{'':47}secrets: {', '.join(sorted(found))}")
    return destinations


# Device.
#
# An audit that could not look must not pass: every adb call has to succeed, and each part has to
# show that it had something to look at.


def adb(serial, *args):
    result = subprocess.run(["adb", "-s", serial, *args], capture_output=True, timeout=600)
    if result.returncode:
        error = (result.stderr or result.stdout).decode(errors="replace").strip()
        fail(f"`adb {' '.join(args)}` exited with {result.returncode}: {error}")
    return result.stdout


def shell(serial, command):
    return adb(serial, "shell", command).decode(errors="replace")


def fail(reason):
    raise SystemExit(f"NOT CHECKED: {reason}")


def files_under(serial, directories):
    """Every file under those of `directories` that exist."""
    command = "".join(
        f"if [ -d {d} ]; then find {d} -type f || exit 1; fi; " for d in map(shlex.quote, directories)
    )
    return shell(serial, command).splitlines()


def device(serial, secrets, out):
    out = pathlib.Path(out)
    out.mkdir(parents=True, exist_ok=True)
    leaked = False

    def report(what, data):
        nonlocal leaked
        found = secrets_in(data, secrets)
        leaked = leaked or bool(found)
        print(f"{what} ({len(data)} bytes): {', '.join(found) or 'no secret'}")

    if shell(serial, "id -u").strip() != "0":
        fail("adb is not root (`adb root`), so the app's files cannot be read")
    if not shell(serial, f"pm path {PACKAGE}").startswith("package:"):
        fail(f"{PACKAGE} is not installed")

    # adbd logs the commands it is given, so what ui.py types would be found there.
    log = b"\n".join(
        line
        for line in adb(serial, "logcat", "-d", "-b", "all").split(b"\n")
        if line.strip()
        and not line.startswith(b"--------- ")
        and b"adbd service requested" not in line
    )
    if not log:
        fail("logcat is empty")
    (out / "logcat.txt").write_bytes(log)
    report("logcat, all buffers, without adbd's own lines", log)

    files = files_under(
        serial,
        [
            f"/data/data/{PACKAGE}",
            f"/data/user_de/0/{PACKAGE}",
            f"/storage/emulated/0/Android/data/{PACKAGE}",
        ],
    )
    if f"/data/data/{PACKAGE}/files/arr_client.sqlite" not in files:
        fail(f"the app's database is not among its {len(files)} files: was the app set up?")
    print(f"{len(files)} files of the app")
    for name in files:
        data = adb(serial, "shell", f"cat {shlex.quote(name)}")
        found = secrets_in(data, secrets)
        leaked = leaked or bool(found)
        print(f"  {len(data):9}  {name}  {', '.join(found)}")

    return backups(serial, report) or leaked


def backups(serial, report):
    """A backup, as the system would make one, kept on the device by its test transport: once as a
    cloud backup and once as a device-to-device transfer, which have rules of their own. With
    everything excluded the agent has nothing to send, and the transport says it rejected the
    package. True if anything of the app was stored."""
    transport = "com.android.localtransport/.LocalTransport"
    stored = "/data/data/com.android.localtransport"
    leaked = False

    def selected():
        return re.findall(r"\* (\S+)", shell(serial, "bmgr list transports"))

    shell(serial, "bmgr enable true")
    if "currently enabled" not in shell(serial, "bmgr enabled"):
        fail("the backup manager is not enabled")
    previous = selected()
    shell(serial, f"bmgr transport {transport}")
    try:
        if selected() != [transport]:
            fail("the local backup transport could not be selected")
        for mode, value in (("cloud backup", "false"), ("device transfer", "true")):
            shell(
                serial,
                "settings put secure backup_local_transport_parameters"
                f" is_device_transfer={value}",
            )
            result = shell(serial, f"bmgr backupnow {PACKAGE}")
            print(f"bmgr backupnow, as {mode}:", " | ".join(result.split("\n")))
            outcome = re.search(rf"Package {re.escape(PACKAGE)} with result: (.+)", result)
            if "Backup finished with result: Success" not in result or not outcome:
                fail(f"the {mode} did not run")
            outcome = outcome.group(1).strip()
            # What the transport holds of the system's own record shows that data reaches it.
            held = files_under(serial, [f"{stored}/files"])
            if not held:
                fail(f"the local transport holds nothing at all after the {mode}")
            kept = [name for name in held if PACKAGE in name]
            print("  files of the app in the backup:", kept or "none")
            for name in kept:
                report(name, adb(serial, "shell", f"cat {shlex.quote(name)}"))
            if kept or outcome == "Success":
                leaked = True
            elif not outcome.startswith(("Transport rejected package", "Backup is not allowed")):
                fail(f"the {mode} ended with: {outcome}")
    finally:
        shell(serial, "settings delete secure backup_local_transport_parameters")
        if previous:
            shell(serial, f"bmgr transport {previous[0]}")
    return leaked


def read_keys(path):
    secrets = json.loads(pathlib.Path(path).read_text())
    if not secrets or not all(isinstance(s, str) and len(s) >= 8 for s in secrets.values()):
        fail(f"{path} does not name secrets of at least 8 characters to look for")
    return secrets


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    one = commands.add_parser("traffic")
    one.add_argument("capture")
    one.add_argument("keys")
    one.add_argument("--since", type=int, default=0)
    two = commands.add_parser("device")
    two.add_argument("serial")
    two.add_argument("keys")
    two.add_argument("out")
    args = parser.parse_args()
    secrets = read_keys(args.keys)
    if args.command == "traffic":
        traffic(args.capture, secrets, args.since)
    elif device(args.serial, secrets, args.out):
        sys.exit(1)


if __name__ == "__main__":
    main()
