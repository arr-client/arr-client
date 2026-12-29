---
date: 2026-12-28
title: "Home shows what is downloading as a Coming to your library rail"
---

Issue #971 adds a poster rail on Home, between Tonight and Coming soon, of the shows and films that are downloading now. Each poster has a ring at the corner in the purple of downloading, and under it "Ready in 20 min" or "Waiting for a release", worded by the same code as the Activity rows. It reads the queue that Activity already reads: the shell watches the queue provider and polls every 4 seconds, so Home adds no poll, no request and no timer. A new download shows within one poll, and pulling down on Home reads the queue again as before.

- **What counts.** Only an entry that is downloading, or that waits for a release to be grabbed, with a title page to open, and that the app does not class as needing a look. Stuck, failed, paused, queued, import blocked and imported entries are left out and stay on Activity, so Home carries no alert wording and no tech support.
- **Quiet when unsure.** The rail is absent, with no gap and no invitation, when nothing is downloading, while the queue has not answered, when a read failed, and while a service shows old figures. A Home with only downloads on it is not the quiet Home.
- **One poster per title.** A season pack or two episodes of one series are one poster named for the series that opens the series page. If two downloads of one series are going, the one that will be ready first is shown. The same series on two services stays two posters.
- **Order and cap.** Soonest ready first, entries with no time after them, entries that wait for a release last, at most 20 posters.
- **Tap.** The poster opens the title page; on a service that has no library page it opens the entry in Activity. See all opens Activity. The ring is for the eye only; a screen reader hears the title, the percent, the time and the place.
- **Relaxed: shows and films only.** The issue said any entry with an item reference. Albums and books are left to Activity, since a rail has one poster shape and Home keeps its music in its own rails.
- **Relaxed: named entries only.** An entry whose plain title is not known (a series without its title, or an episode without its series) is left to Activity rather than shown under its release name.
- **Relaxed: no long press sheet.** The title is already in the library, so the quick sheet of Discover has nothing to request; the guard test lists the file with one card and that reason.
- **Relaxed: two lines for the time.** "Ready in 20 min" does not fit one line of a 104 dp poster, so the poster card and rail take an optional extra reason line (default none, so every other rail is unchanged) and the line may wrap to two, or three at large text.
- **Not done.** No per-title page of progress, no pause or remove from Home, no rail for music or books.
