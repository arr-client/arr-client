---
date: 2026-12-18
title: "A failed queue entry that is importing needs attention (#738)"
---

A queue entry whose `status` is failed or downloadClientUnavailable and whose `trackedDownloadState` is importing was classified as downloading by `QueueEffect.of`, so the Activity badge, the Warning filter and the Home tile counted it as downloading. The one rule `QueueEffect.of` now puts it in needs attention, and the badge, the filter and the tile all read that rule, so there is no second classifier and no new read or write. Its severity follows the rule already used for a failing download: a `status` of failed is an error (red, with the word Error and its icon), while downloadClientUnavailable stays a warning (orange, with the word Warning), exactly as it is for an entry that is still downloading. An entry that is importing without a failed or unreachable status is unchanged and stays downloading, and an importing entry with `status` warning and messages is also unchanged. A test over the recorded queue fixtures of Sonarr and Radarr proves that every entry lands in exactly one bucket and that a failed entry is never downloading.
