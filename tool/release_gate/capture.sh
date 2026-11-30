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
    uid=$(adb -s "$serial" shell "dumpsys package $package" | sed -n 's/.*appId=\([0-9]*\).*/\1/p' | head -n 1)
    for tables in iptables ip6tables; do
        adb -s "$serial" shell "$tables -I OUTPUT -m owner --uid-owner $uid -j NFLOG --nflog-group 81"
    done
    adb -s "$serial" shell "logcat -G 16M; logcat -c"
    adb -s "$serial" shell \
        "setsid tcpdump -i nflog:81 -s 0 -U -w /data/local/tmp/app.pcap </dev/null >/dev/null 2>&1 &"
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
