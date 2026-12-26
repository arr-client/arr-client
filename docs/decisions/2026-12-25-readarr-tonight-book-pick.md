---
date: 2026-12-25
title: "Books can be the Home hero and a pick in the tonight sheet, with no claim about reading (#842)"
---

Books join albums (`docs/decisions/2026-12-24-lidarr-tonight-album-pick.md`) as candidates of the Home hero and the More picks sheet. No new request is made and nothing is stored.

- **Candidates.** A book imported today ("Arrived today") or yesterday ("Arrived yesterday"), and a book that comes out from today to six days ahead with its file on disk ("Out this week, downloaded"), from the calendar and recent imports Home already reads. A book imported earlier is not offered, so the sheet never claims more than 48 hours of arrival. A book that is missing, partly there, downloading, unreleased, unmonitored or needs attention is never a candidate. Authors are never candidates.
- **No claim about reading.** The app does not know what was read, so no reason says read, unread or next. "Next in your series, 12 days since book 1 arrived" is not built: Home does not read the series or the arrival of book 1, and a line from a guess would be invented.
- **Hero.** The cover (40% of the width, never over 220 dp, 2:3) on a blurred, darkened copy of itself, the author and title, the reason, and one 48 dp **Open book** button, then **More picks** with the **Read at** stamp when the data is old. With third-party artwork off or no cover the cover is the book icon, the blurred layer is not built and no image is asked for.
- **Picker.** The kind choice gains **Books**. An empty Books choice says "Nothing new arrived this week" and offers **Show everything** and, where Discover exists, **Look in Discover**. The sheet heading is now "What to watch, hear or read tonight".
- **Tests.** Pure logic in `packages/core/test/discovery/tonight_pick_test.dart`; widget tests in `apps/arr_client/test/features/home/tonight_book_test.dart` (hero, route, yesterday, out this week, artwork off with no image given, old data, failed read, first screen at 320 x 640 dp, the sheet, text sizes 1.0 to 3.0 at 320 dp in light, dark and true black with accessibility checks). Not run: a device, TalkBack, a real Readarr.
