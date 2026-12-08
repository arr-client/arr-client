---
date: 2026-12-08
title: "The Lidarr calendar sends Show unmonitored and reads an unmonitored artist's album as Unmonitored (#488)"
---

`LidarrCalendarAdapter.events` dropped the `unmonitored` option. It now passes it to the shared calendar
read, which sends `unmonitored=true` on `GET calendar` when on and nothing when off, as for Sonarr and
Radarr. The allow-list already had the parameter.

On throwaway containers of Lidarr 3.1.6.5079 and 2.0.7.3849 (two artists, one of them unmonitored, each
with a monitored and an unmonitored album; containers removed) both versions answered the same: without
the parameter, or with `unmonitored=false`, only albums that are monitored and belong to a monitored
artist; with `unmonitored=true`, every album. A monitored album of an unmonitored artist therefore reads
Unmonitored in the calendar, as an episode of an unmonitored series does in the Sonarr calendar. Files and
the queue still come first, so a downloaded album stays Downloaded. The library, artist page and Wanted
states are not changed here. The answers are recorded as `overview_calendar_monitored_only` and
`overview_calendar_with_unmonitored` in both version folders; for 2.0.7.3849 they replace
`overview_calendar` and `overview_calendar_unmonitored`.

The This week block of the Lidarr page reads the same provider as those of Sonarr and Radarr, which asks
for unmonitored items, so it now counts unmonitored albums too, as decided for the others in
`2026-12-06-the-this-week-block-of-the-sonarr.md`.

That block counted an unmonitored item dated after today as released, because Unmonitored ranks above
Unreleased in the item state. The count of the Radarr and Lidarr pages now goes by the date: nothing
without a file counts as released before its day, whatever its state. Its state, colour and word are
unchanged. The calendar options sheet now names the services each option applies to, and the switch is
called Show unmonitored.
