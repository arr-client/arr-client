---
date: 2026-12-23
title: "The Readarr page starts with rows of covers, and the Needs attention block leaves it (discovery-first, #841)"
---

The owner's discovery-first direction asks a reader opening the Books page to be asked what to read next, not what is wrong. The shared `PosterRail` and `PosterCard` (slice 4) are used here for the first time.

- **Order.** Recently added, Coming soon, Downloading now, Missing, This week, Your books, links. Needs attention, Upcoming books and the old Recently added block are gone from `bookDashboard`; the two rows replace the last two.
- **Recently added** is the books imported in the last 14 days (the issue's window; the old block used 7), newest first, at most 20. **Coming soon** is the calendar releases from today on, soonest first, at most 20. Both read what the old blocks read (`recentlyAddedProvider`, the upcoming calendar range): no new request.
- **Covers.** 2:3 at 104 dp (128 from 600 dp), the state as the corner chip with icon and word (downloaded for an arrival; the state of the release for a coming one), a line under the title (arrived when, or the kind of release and the day), "n of m" in the spoken label. A tap opens the book. See all opens the library (Recently added) or the calendar's agenda (Coming soon).
- **Empty rows are left out.** No "nothing new" lines; the old notes are gone with the old blocks.
- **Honesty.** A service that has not answered shows its progress or its failure with Retry, as before. A row that answered earlier and failed since keeps its covers, with the dim dot and "Read at" and the reason in words and Retry. Interrupted imports count as a failure the same way.
- **Artwork off** shows the typographic tile and asks for no image (a loader spy proves it). The row is lazy: only the covers near the screen are built.
- **Where Needs attention went.** Stuck downloads and server errors are on the Service health page (Settings), which already lists each service's health issues and a downloads row that opens Activity on the warning filter. The server-health section of the service page stays. Radarr and Lidarr pages still have the block; those are other stories.
- **Wording.** Two keys: "Coming soon" and "Arrived {when}". "Recently added" is the existing key.
- **Tests.** `apps/arr_client/test/features/home/book_dashboard_test.dart`: the order and headings, no Needs attention, covers open the book, See all, rows left out, the 14 day window, laziness with `skipOffstage: false`, artwork off with a spy, a stale row and a failed row, and 320 dp at 1.0, 2.0 and 3.0 text in light, dark and true black with the shared accessibility helper.
- **Not run.** Nothing was looked at on a device or with TalkBack; the release check **Books page rails** is added unticked.
