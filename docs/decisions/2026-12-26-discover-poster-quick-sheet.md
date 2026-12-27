---
date: 2026-12-26
title: "A long press on a Discover poster opens a quick sheet that requests or opens, and never marks a title Requested itself"
---

Deciding "I want this" from a Discover rail cost opening the page, finding Request, confirming, going back and finding the rail again (#895).

- **A long press, and the same thing for TalkBack.** A poster on the Seerr Discover rails (the five rails of the tab and the Trending rail in Search) opens a bottom sheet on a long press. The same action is in the screen reader's action menu on the poster (Request for a title that can be requested, Quick look for one that cannot), and a tap still opens the title page. The long press is never the only route: the title page keeps its Request button.
- **The sheet is a look, not a new request flow.** It shows the poster, title, kind and year, rating and two lines of the synopsis when the rail data has one (nothing is read for it). Request closes the sheet and opens the existing request form, with its seasons, quota, destination and the sentence that says what will happen. No write is made from the sheet, so no quota, quality profile or confirmation is bypassed.
- **What a request does is said before it is made.** The sheet reads the account once, only when it opens, and shows the same sentence as the form (approved at once, passed on to Radarr or Sonarr; or waits for a manager). While it reads, the sheet says it is checking; if the read fails it says so and still offers Request, because the form decides; an account that may not request, or a blocklisted title, is told so and offered Open page only.
- **A standing is words and an icon, and offers Open page only.** Available, Partly available and Requested show their word, icon and one sentence; no Request button.
- **Requested comes from the read-back.** After the form closes the rail reads again and the chip is drawn from what Seerr answers, as after opening a page. A request the server refused or the person abandoned leaves no Requested chip; the app never guesses.
- **Only Seerr rails.** Import list and library rails already have an Add button on each poster; the Because you have rail has no title data for a sheet. Neither changes.
- **Removed:** the unused `DiscoverCard` and its two strings.
