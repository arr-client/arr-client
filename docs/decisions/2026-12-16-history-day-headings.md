---
date: 2026-12-16
title: "History and Blocklist group their events under day headings (#715)"
---

The shared `FeedList` of Activity, History and the Blocklist inserts a day heading wherever the local calendar day changes in the list order, and the rows show only their time. No new read, write, fixture or allow-list entry: the dates are those already in the history and blocklist records.

A day is the phone's local calendar day (`dayOf`, from the instant's local date), so an event at 23:30 UTC belongs to the local day it falls on. "Today" and "Yesterday" come from `todayProvider` (the app clock) and `addDays`, calendar arithmetic and not a duration, so a daylight saving change cannot move a day. The words use the strings of Home's headings (`calendarTodayDate`, `homeYesterdayDate`) and only when relative dates are on; otherwise the heading is the full date, as on the other screens.

The heading is the calendar agenda's `DayHeading`, a plain header for TalkBack and not a tap target. It is not sticky, as the agenda's is not. The list stays a lazy `ListView.builder`: headings are computed from the merged rows, so one pass gives each row at most one heading, and a day split across two pages or two instances gets one heading at the seam, because the rows are already merged and sorted by date.

The row keeps the full date in its spoken label (the time text carries it as its semantics label) and in the event details. `HistoryEventTile` keeps the date and time for the per-item history, which has no headings (`showDay`). The lists have no other sort, so there is no ungrouped mode. The Queue is not grouped.
