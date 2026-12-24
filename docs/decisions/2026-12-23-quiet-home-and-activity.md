---
date: 2026-12-23
title: "Home and Activity stop alerting; trouble is one tap away in Activity and Service health (discovery-first slice 5)"
---

The owner said "all the alerts need to stop": the app is for finding content and choosing what to watch, not for tech support when a torrent stalls. Slice 1 gave the trouble a quiet home (Service health under Settings) and slice 2 quieted the notifications. This slice removes the alerts from Home and Activity (`docs/design/alert-inventory.md` rows H1 to H7, T1 to T9, A1 and A2) and adds the small quiet replacements that section 7.1 of `docs/design/discovery-first.md` asks for, so that nothing is hidden from someone who goes looking.

**Removed**

- The Needs attention band at the top of both views of Home, with its green "Everything is working" line (H1).
- The unreachable-profile banner (a `MaterialBanner` with a live region) shown above Home (H2).
- On the Overview: the Active downloads, Health and Disk space sections (H3 to H5). They still exist on the service pages and the Service health page, which this slice does not change.
- On the service tiles: the status colours, the border and tint, the Connected, Warning and Problem lines, and every trouble counter: downloads that need attention, waiting and marked as seen, problems, stalled, paused and errored torrents, pending, declined and failed requests, open issues, paused indexers, wanted subtitles, failing and throttled providers, and the missing count (T1 to T9). A tile keeps the plain counters of content (downloading, new today, coming up, requests in progress and available, indexers on and off, queries and grabs, finished torrents and speeds), in neutral text.
- The badge on the Activity entry of the navigation (A1) and the filled queue alerts box above the queue (A2).

**Quiet replacements**

- **Needs a look.** The first chip of the row above the queue list. Its label has the count as plain text ("Needs a look: 3"), taken from `queueAlertsProvider.count`, the count that the removed badge showed. It is shown when that count or the count of entries marked as seen is above zero, and while the filter is on, so that it can be turned off. Tapping it applies the existing Warning filter (`QueueStatusFilter.warning`: `QueueEffect.needsAttention`, "Needs manual import" and "Import blocked" included); tapping it again removes that filter. It is a filter chip, not a live region, and says in words "Needs a look, N downloads" to a screen reader. Entries marked as seen are not in the count but stay in the filtered list, as before.
- **Mark these as seen** and **Show N seen again** are two text buttons in a quiet row at the top of the list while the filter is on. They call `SeenAlertsController.markAll` (after the existing confirmation, which says that it only hides the count on this device) and `showAgain`.
- **Not reachable.** On Home, above the tiles (and above the Overview), a service that does not answer has one quiet line with a `cloud_off` icon in the muted text colour: "{service} is not reachable" and the reason below ("No answer", "Server name not found", "Certificate not trusted", "Certificate changed"). A tap opens the service page; for a certificate the line has a "Review certificate" button that opens the certificate review of that instance. The other profiles of the app are still offered ("Switch to {profile}") when a service cannot be reached. The tile of the service says "Not reachable" in words with the same icon, and the Overview's services list says so too. One line for each service, so two services of one kind are two lines.
- **Signed out stays.** A service that refuses the key or the sign-in has one row, "Sign in again to {service}", which opens its form, and "Sign in again" on its tile. It is the only prompt that stays, because nothing loads from that service until the user acts.

**Honesty.** A tile no longer says "Connected" or any other all-clear word; a counter that could not be read is left out or says "loading", never zero. Nothing was added that claims fresh data.

**The deliberate trade.** With the badge, the box and the band gone, nothing pushes the owner to look at a stuck download or an unreachable service; both are one tap away (Activity, Needs a look; Service health). This is what the owner asked for (section 7.1 of the design).

**Not in this slice.** The Tonight feed and the services strip (slice 6), the quiet read stamp on Home sections (the per-service read notices of H6 keep their present look until the feed replaces them), and the service page's own Health and downloads blocks. The unused wording of the removed surfaces stays in the ARB file for a later clean-up.

**Tests.** Each removed surface has a test that it is gone and one that the information is still reachable (the Activity chip with the same count and the same list, Service health). The chip's count equals the filtered list, the chip applies and removes the filter, both buttons work (with the confirmation), the unreachable line for a refused connection, an untrusted and a changed certificate with the way to the review, two instances apart, signed out, artwork off unchanged, and 320 dp wide with text 1.0 to 3.0 in 0.25 steps in light, dark and true black with the shared accessibility helper.

**Not run.** Nothing was run on a device, with TalkBack or against a server.
