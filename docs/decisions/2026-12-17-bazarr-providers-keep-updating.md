---
date: 2026-12-17
title: "The Bazarr Providers screen says when it was read and reads again while it is shown (#776)"
---

The Providers screen of Bazarr answers "why do my searches return nothing?". A Throttled card shown hours after it was read, or a green Good shown after the provider was throttled, is a false answer to exactly that question. The screen now says how old its data is and keeps it current while it is in front. It stays read only: no write, no reset of a throttled provider, no notification.

**Age.** Under the note the screen says "Read just now" (under a minute) or "Read N minutes, hours or days ago", taken from the time of the last good read (`ReadController.fetchedAt`), never from the time of the last try. The line is plain text; each card keeps its colour, icon and word. The age is recomputed every 15 seconds from a clock the tests replace (`readClockProvider`).

**The wait is the server's.** Bazarr prints "in 12 hours" with no time zone and no moment. The app does not compute a clock time from it and shows no Today or Yesterday. Once the data is a minute old the wait reads "Tries again in 12 hours, as read 3 minutes ago": the server's words, labelled with when the app read them. Under a minute the wait stands alone.

**Reading again.** The screen sits inside the shared `VisiblePoller` with a 60-second interval (the poller's own backoff, up to 5 minutes after failures). The poller reads only while the page is the current route and shown, and the app is in the foreground; it reads at once on return. One request runs at a time: a poll, the refresh button, **Retry** and the automatic retry of the failure notice join the read that is running (`ProviderStatusesController.poll`). A poll shows no loading mark when it succeeds: the list is replaced and the age returns to "Read just now". Other Bazarr lists are unchanged: Wanted keeps its own pull.

**A failed read.** The last list stays with the existing failure notice (the shared stale notice, with **Retry**) and the age of the last good read. No provider changes colour without a good read.

**Accessibility.** The age and the note are one item, read in that order, and not a live region, so a re-read is not announced. The cards keep their label (state word first, then name, reason and wait with its age). Tested at 320 dp with text from 1.0 to 3.0 in steps of 0.25 in the light, dark and true black themes.

**Tests** use the recorded Bazarr 1.5.0 and 1.6.2 provider fixtures only; a changed state between two reads is made by moving a recorded record's status.
