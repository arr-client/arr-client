## Seerr screens: device checklist

None of these boxes is ticked. The round above ran no screen, no device and no TalkBack. Tick a box only after running the step on a phone, and write the date, device, Android version, server
version and the commit beside it; leave a box empty if you did not run the step. A step that fails is a new issue, not an edit of this list.

- [ ] **Add Seerr, Overseerr or Jellyseerr.** With an API key, a local account, a Jellyfin account and, on Seerr 3.x with Jellyfin, Quick Connect: **Test connection** names the product and version. Themes: [ ]. TalkBack: [ ].
- [ ] **Request from Discover.** A movie and a series (with seasons) as a member and as an administrator: the form says whether it is approved at once or waits, and the request is shown in the list. TalkBack: [ ]. 200%: [ ].
- [ ] **Approve, decline, retry and delete.** Each asks first and names the status the server returned. TalkBack: [ ].
- [ ] **A request whose answer is lost.** Request a movie, cut the connection as the answer would arrive, then refresh: the screen says the request arrived and shows the status; a request of another account is not called yours. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **A failed request.** Stop Radarr, request as an administrator, and see the failed request and the notice. TalkBack: [ ].
- [ ] **Seerr page (the Home tile no longer applies, discovery-first slice 6).** The request counts, and, on Seerr only, whether a stopped Radarr or Sonarr shows as a server Seerr cannot reach (stop it, restart Seerr, then open the page: a warm cache shows nothing; Jellyseerr and Overseerr never show it; #639). Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Requests list.** Colour, word and icon of each state, the filters by state, type and owner, and the sort. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Seerr requests keep updating (#774).** As an administrator open Requests with a waiting request, then approve that request from the Seerr web page: within about 30 seconds the row changes from orange "Waiting for approval" to purple "Approved" by itself, its Approve and Decline buttons go, and the place in the list, the filter and the sort stay. Delete a request on the web page: its row leaves. Open the Approve question and wait a minute: nothing is read behind it. Open a title from the list, wait a minute, come back: it reads again. Put the app in the background for two minutes: no request leaves the phone. With the server unreachable the rows stay with "Saved data from ..." and Retry, and Approve is off; with the server back it recovers by itself. After a read is more than a minute old the line "Read N minutes ago" shows (words and a clock icon). On Issues, resolve an issue on the web page: its word changes. Press Approve, approve the same request on the web page while the app's question is open, then confirm: the app says it is no longer waiting and sends nothing. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the age line is plain text; a failed read is said once). 200%: [ ]. 300%: [ ]. Traffic: [ ].
- [ ] **Title page.** The state of each season, its episodes and the requests of the title; as a member, other accounts' requesters are not shown. TalkBack: [ ]. 200%: [ ].
- [ ] **Server and quality profile.** As an account with the advanced request right, choose them by name in the form; as a member, no choice is offered. TalkBack: [ ].
- [ ] **Quality profile of a request.** As an account with the advanced request right, request a movie with a chosen profile, then as an administrator open the request list: the row says "Quality profile: ..." and so does the question before Approve; a request made with the defaults says none. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Issues.** Open, Resolved and All with counts, a report on a series with a season and an episode, resolve and reopen. As a member the counts are the account's own and a line says so. TalkBack: [ ]. 200%: [ ].
- [ ] **Home rows with poster and state colour (#679).** No longer applies (discovery-first slice 6): Home has no Overview and no request or download rows. Was: Overview with a waiting and an own request and an active download of a movie, an episode, an album and a book: each row shows its poster or cover, the request's standing as a chip with colour, icon and word, and the download's state badge; third-party artwork off gives the placeholder. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Account page.** Who is signed in and what the account may do; with an API key the page says it is the first administrator. TalkBack: [ ].
- [ ] **Second request over a quota.** Compare the form's block with the server's refusal (#641). TalkBack: [ ].
- [ ] **Discover rows (#703).** On Upcoming movies and Upcoming series, then Trending and a search: each row shows a calendar icon with the release date (the first air date of a series) and, on Upcoming only, "today", "tomorrow" or "in N days"; up to two lines of the synopsis with an ellipsis; the first two genre names; and the request state chip as before. A title already out shows only its date. A title without a synopsis or date shows no empty line, and turning the server off after the list loaded leaves the rows readable without genres. Themes: [ ], [ ], [ ]. TalkBack reads the name, the date and the state: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Seerr Discover as a poster grid.** On Discover tap the grid button: posters with a coloured
  badge (icon and word, and 4K where it exists), the list button brings the list back, the choice is
  kept after closing the app, the place in the list stays about the same, **Show more** and the hide
  switch work, tapping a poster opens its title page. With artwork off: initials, no images. At 200%
  and 300% text the names wrap and nothing is cut. Themes: [ ], [ ], [ ]. TalkBack: [ ] (one button per
  poster: name, type, year, state). 200%: [ ].

- [ ] **Seerr Discover by genre, studio and network (#806).** On Discover open the **Genres** chip: Movie
  genres and Series genres appear (one read each); choose one and its titles list with their state chips,
  **Show more** and refresh keep the choice, the selected chip "Genre: name" returns to the usual lists. On a
  title page tap a genre, a studio (movie) and a network (series): Discover opens on that list. A server that
  lacks a list says it does not offer it; stop the server and open Genres: the message has **Retry**.
  Artwork off: initials, no images. Themes: [ ], [ ], [ ]. TalkBack: [ ] (chips named, selected state
  announced). 200%: [ ]. 300%: [ ].
