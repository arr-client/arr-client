---
date: 2026-12-07
title: "The local network permission is asked wherever a saved service needs it, not only in the connection test (#164)"
---

`LocalNetworkGate` in `apps/arr_client/lib/app/platform/` listens to the active profile's services and to the app resuming, waits for the app lock, and hands the hosts to `LocalNetworkAsker`, which shows the same explanation dialog as the form (`explainLocalNetwork`) and then the system question, once per process: a Cancel on the explanation is not asked again until the next start (the services say Local network access not allowed and a test asks again). It never asks in the background and never for hosts the permission does not apply to. Verified only at Dart level with the platform channel faked; no Android 17 device was available, so #164 stays open until the device checklist in `docs/release-checks.md` is run.
