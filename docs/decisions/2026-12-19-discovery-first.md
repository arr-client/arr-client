---
date: 2026-12-19
title: "The app is for finding something to watch, not for diagnosing downloads: discovery first, alerts out of the main flow"
---

The owner, who is the only user until v1.0, said on 2026-12-19: "work on the graphics.. the ui is gross.. get inspiration from netflix and other online content providers.. it should look engaging.. all the 'alerts' need to stop.. the app should allow users to find new content, figure out what to watch for the night.. not be tech support because a torrent has stalled.."

- **Direction.** Home becomes a "Tonight" feed: a hero pick and poster rails (next up, new and upcoming this week, recently added, trending and popular from Seerr, by genre) on a dark cinematic surface, with the services as a quiet strip at the bottom. Discover is a first-class tab. Title pages get a backdrop, a logo or title treatment and one state-aware primary action. The plan, the tokens and the ordered slices are in `docs/design/discovery-first.md`.
- **Alerts.** The Needs attention band, health and disk sections, download trouble counts on Home and tiles, and error-coloured status shouting leave the main flow. Trouble is shown in one quiet Service health page reached from Settings. Only what the user must act on to continue stays visible (a service that refuses the key or sign-in). Every surface and the recommendation for it are in `docs/design/alert-inventory.md`. This replaces the Needs attention band of the service tiles design (`docs/design/service-tiles.md`) and the Home layout of `docs/design/sonarr-ux-direction.md` as the first screen.
- **Honesty stays.** The rules for stale, loading and failed data still hold for data: old data is still marked and a failed read is still not hidden, but with a quiet dim dot and "Read at" stamp, not a banner or error colour. Nothing invents a watch history: Sonarr, Radarr and Seerr do not know what was watched, so there is no "Continue watching" and no "unwatched" claim.
- **Accessibility stays.** Colour is never the only cue, state has words and icons, 320 dp and 200% and 300% text, TalkBack labels for every rail and card, reduced motion respected.
- **Supersedes.** This outranks the feature-parity polish rounds and diagnostic stories. Parity gaps that only add diagnostics are not filed or built. The qBittorrent stories #812 (why a torrent is not moving) and #813 (tracker details) are dropped.
- **Not run.** This is a direction and an inventory written by reading the source. Nothing was run on a device or against a server.
