---
date: 2026-12-29
title: "The Seerr page opens on your requests as posters"
---

Issue #1002: the Seerr service page now leads with up to three poster rails of the signed-in person's own requests, above the existing Requests counts. Nothing was removed from the page.

- **Data.** The rails read the same requests as the Discover Your requests rail (`discoverRequestsProvider`, the person's own requests, newest first, one per title, at most 20, titles looked up four at a time). No extra request is made. Pulling the page down and coming back from a title read them again.
- **Grouping.** Ready to watch holds available requests and partly available ones (whole ones first, then the partly available, with the Partly available word). Coming to you holds approved requests that are not available yet. Waiting for approval holds pending ones. Declined, failed, removed and blocklisted requests are in no rail; Declined and Failed stay in the counts, and the Requests screen lists them.
- **Posters.** The poster is the Discover request poster, now public as `RequestPoster`, so tap opens the title page, long press opens the quick look (or the title for a request that cannot be looked at), and the screen reader gets the same Quick look action. No new poster card was written.
- **See all.** Each rail opens the Requests screen on the matching state (Available, Approved or processing, Waiting) with the scope set to the person's own requests.
- **Loading, failed, stale.** Loading is the Discover rail skeleton, a failed read is the quiet Could not read Your requests with Retry, and a later failed or old read keeps the posters with a read stamp. The empty case is one line that points to Discover.
- **Relaxed: counts stay as tiles.** The issue asked for the counts as chips on the rail headings and for Declined, Failed and Open issues to move into a list. The counts count everyone's requests for a manager while the rails hold only the person's own, so a count on a rail heading would disagree with the posters under it. The count tiles, the needs-approval line, Open issues and the quotas are unchanged below the rails, and no existing test of them was touched.
- **Relaxed: no purple and amber corners.** The poster corners use the shared request chips as they are on Discover: green for Ready, a tinted Partly available, and the neutral chip with its icon and word for Being added and Waiting for approval, so colour is never alone. Recolouring them would change the Discover rail too.
- **Relaxed: no Ready in about 2 days.** The poster keeps the kind and year line the Discover rail has. The time left of a download is on the Requests screen and the poster has no room for a second reason line at 320 dp and 300% text.
- **Relaxed: Ready to watch is not only available.** Partly available requests are listed there with their own word, because part of the title can be watched.
- **Headings are never cut.** The rail headings may take as many lines as they need. At 320 dp and 150% text the default three lines cut Ready to watch.
- **One poster per title.** Requests of one title (for example an HD and a 4K request) are collapsed to the newest per title, as on Discover. A pending request wins over available media and stays under Waiting for approval.
- **Neutral chip colours.** Being added and Waiting for approval keep the neutral shared chip, not the purple and amber of the state colours direction. A follow-up, shared with Discover.
- **Own requests only.** The rails are the person's own requests. A manager's pending approvals for other people live in the counts and the needs-approval line. A follow-up.
- **Status codes.** The Jellyseerr and Seerr status code mapping is the adapter's and is not tested here; the rails test uses the shared model.
- **Not done.** The cap of 20 is taken before the requests are grouped, so a person with many declined requests sees fewer posters than 20 in the rails, as on Discover.
