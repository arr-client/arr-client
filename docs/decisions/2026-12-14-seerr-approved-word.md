---
date: 2026-12-14
title: "Seerr says Approved, being fetched only when the server lists a download (#629)"
---

- Seerr marks the media of a request as processing when the request is approved, also when no Radarr or Sonarr is set up in Seerr; entries of `downloadStatus` appear only after Seerr's download tracker has polled a server. So a processing media says only that the request was approved, not that anything is being fetched.
- The state word of an approved request whose title is not there yet is Approved (purple, the Downloading tone, with a thumbs-up icon). It reads Approved, being fetched (with the downloading icon) only on a row of the Requests list whose media object lists at least one download entry. Discover tiles and the title page read no download entries, so they always say Approved.
- The state chip of the Requests list that sends `filter=processing` reads Approved, not yet available, with the same thumbs-up icon, because it lists approved requests of any kind whose title is not there yet.
- The message after sending a request that the server answers as processing reads "Seerr approved it and marked it as processing".
- The app still cannot tell whether a server is set up in Seerr; no word names one.
