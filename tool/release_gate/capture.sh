#!/usr/bin/env bash
# Captures the app's own outgoing packets on the device, for `audit.py traffic`
# (docs/release-checks.md). Needs a root adb (`adb root`, on a google_apis image).
#
#   capture.sh SERIAL start       after installing the app, before opening it
#   capture.sh SERIAL pull FILE   copies the capture so far
#
# DNS lookups are not in it: Android's resolver makes them, not the app.
set -euo pipefail

serial=$1
package=io.github.arrclient.app
case $2 in
start)
    if [ "$(adb -s "$serial" shell id -u)" != 0 ]; then
        echo "adb is not root (adb root)" >&2
        exit 1
    fi
    uid=$(adb -s "$serial" shell "dumpsys package $package" | sed -n 's/.*appId=\([0-9]*\).*/\1/p' | sed -n 1p)
    if [ -z "$uid" ]; then
        echo "$package is not installed" >&2
        exit 1
    fi
    for tables in iptables ip6tables; do
        rule="OUTPUT -m owner --uid-owner $uid -j NFLOG --nflog-group 81"
        adb -s "$serial" shell "$tables -C $rule 2>/dev/null || $tables -I $rule"
    done
    # An earlier capture must not be taken for this one.
    adb -s "$serial" shell "pkill tcpdump; rm -f /data/local/tmp/app.pcap"
    adb -s "$serial" shell "logcat -G 16M; logcat -c"
    adb -s "$serial" shell \
        "setsid tcpdump -i nflog:81 -s 0 -U -w /data/local/tmp/app.pcap </dev/null >/dev/null 2>&1 &"
    if ! adb -s "$serial" shell "sleep 2; pidof tcpdump" >/dev/null; then
        echo "tcpdump is not running: nothing is being captured" >&2
        exit 1
    fi
    echo "capturing packets of uid $uid"
    ;;
pull)
    adb -s "$serial" pull /data/local/tmp/app.pcap "$3"
    ;;
*)
    echo "usage: capture.sh SERIAL start|pull FILE" >&2
    exit 2
    ;;
esac
