---
date: 2026-12-10
title: "Bazarr service page, Home tile and health (#548)"
---

## Decision

Bazarr offers a health capability that reads `GET system/health` and returns each problem Bazarr lists as a warning with its object and text, shown as plain text, with no disk space. The Home tile and the service page count the movies and episodes without subtitles from the `total` of `GET movies/wanted` and `GET episodes/wanted` with `start=0&length=1`, and name the Sonarr and Radarr versions from `GET system/status` (`sonarr_version`, `radarr_version`; an empty text is read as not connected). No other request is made, no table was added, and the reads go through the same service read notifier as Prowlarr's indexer counts, so a failed read keeps the last counts with their age and an unreadable count is left out.

The counts and companions come through a core capability, `SubtitleOverview`, which the Bazarr provider implements, so the app names no service type. The page links to Wanted, History and Browse by a `tab` query on the Subtitles route and to the providers screen.

## Reasons

- Bazarr reports `system/health` problems as configuration trouble (Sonarr or Radarr not reachable, no language profile); one level is all it gives, so every problem is a warning and the tile turns amber, never red.
- The notification engine offered a health notification to every service with a health capability. Bazarr gives none by design, so it is now offered only for a `SystemReports` provider, which Bazarr is not.
- The versions are on the page and not the tile: a tile counter is a number.
- Health texts could carry a host or path; they are shown as text only, and the redaction of system pages stays with #551.
- The 1.6.2 fixtures `system_health.json` and `system_status_disconnected.json` were recorded from a throwaway Bazarr in a container (no language profile, no Sonarr or Radarr) and sanitised with `tool/sanitize_fixture.dart`.
