---
date: 2026-12-07
title: "A local address on a phone that is on no Wi-Fi or Ethernet network is not covered by the permission model (#27)"
---

It is `LocalNetworkPermissionState.notCovered`, not `notRequired`: the app cannot tell whether Android requires the permission for a hotspot or USB tether, which `ConnectivityManager.allNetworks` does not list as Wi-Fi or Ethernet. It never prompts for it. When a connection or read to such an address times out, the failure is `Unreachable(networkNotCovered: true)` and the message adds that the app cannot tell whether Android allows a hotspot or tether connection and to join the server's Wi-Fi instead. Treating tethered interface subnets as local in `LocalNetworkPlugin.snapshot()` waits for a device run (the hotspot and tether rows of the checklist), so #27 stays open.
