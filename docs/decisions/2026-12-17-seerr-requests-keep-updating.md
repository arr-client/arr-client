---
date: 2026-12-17
title: "The Seerr Requests and Issues lists read again every 30 seconds while shown and say how old they are (#774)"
---

The Requests list and the Issues list of a Seerr service read again by themselves while they are the screen in front and the app is in the foreground. They use the shared `VisiblePoller` with a 30 second interval, so a hidden tab, a covered page (including the Approve, Decline and Retry question) and a backgrounded app make no request, and a return reads again at once. A request someone else approved, declined or deleted therefore stops showing as an orange Waiting for approval row with live buttons.

- One read is the session and the pages already loaded, one request at a time, the same reads a pull makes. A pull or the refresh button joins a poll that is running; a read caused by the list's own change (approve, decline, retry, delete) or by the check made before sending replaces a poll that is running, so an older read never overwrites a newer one. No poll starts while a change of the list's own is on its way, while the list is paging, or while a question is being asked.
- A poll changes nothing on screen until it has an answer: no loading state, no stale banner, the place in the list, filters, sort and open questions stay. A good answer replaces the rows (a changed request changes chip and buttons, a deleted one leaves). A failed answer keeps the rows and shows the existing stale notice with the age of the last good read and turns the change buttons off.
- The wait doubles after a failed read and returns to 30 seconds after a good one. The shared backoff stops at three doublings, so the longest wait is 4 minutes, under the 5 minute ceiling the story names. The stale notice's own automatic retry for an unreachable server stays; both go through the same single read.
- From one minute on, a list that was read successfully says "Read N minutes ago" (hours and days later) as words with a clock icon, in a plain text line (no live region); under a minute it says nothing, and while the stale notice shows, the notice carries the age.
- Approve and Retry still ask first (owner decision) and still read the list again before sending, so an Approve on a row that is out of date is refused with the status the server shows and nothing is sent.
- No new write, no notification, no change to the wording of approve and decline (#606). Discover, the title page and Account do not poll; a later story can add them.
- The clock is a provider (`listClockProvider`) so tests move time without a real timer. Tests use the recorded Seerr 3.5.2 fixtures with the status changed, as the other manage tests do; nothing was run on a device or against a server.
