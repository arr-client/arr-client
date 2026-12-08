---
date: 2026-12-08
title: "A Lidarr album add offers Monitor new albums instead of a Monitor option"
---

Adding an album offers no Monitor choice; it offers **Monitor new albums** (all, none, only newer),
as adding an artist does (#471). Checked on Lidarr 3.1.6.5079 and 2.0.7.3849:

- New artist: with the album named in `albumsToMonitor`, every `monitor` value left only that album
  monitored. `none` also left the artist unmonitored, so the app sends `future`.
- New artist: `monitorNewItems` decided what an album listed after a later refresh got: `all`
  monitored it, `none` did not, `new` monitored it only if released after the newest album.
- Artist the server has: the album was monitored and the artist's `monitored` and `monitorNewItems`
  stayed as they were, whatever was sent.

The add of an artist is unchanged. An album add keeps the remembered Monitor option of that service,
so it does not change what the next artist add starts with.
