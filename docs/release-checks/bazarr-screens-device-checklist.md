## Bazarr screens: device checklist

**Nobody has run this list.** Every box is unchecked and no result is recorded. The Bazarr screens were tested at widget level over recorded
fixtures and with fakes. No screen of Bazarr was opened on an emulator in the round above, and no real subtitle provider was reached. What Bazarr
offers and what is missing is in [bazarr-parity.md](../product/bazarr-parity.md).

How to run it: a release build of the commit that is tagged, a Bazarr 1.6.2 (and one of 1.5.0 for the steps that name it) linked to a Sonarr and a
Radarr with a few titles: a series and a film with a language profile and a missing subtitle, a title with no language profile, one whose subtitle is
on the disk, and at least one **working provider** (the steps that search need one). A throttled provider helps for the Providers step. Search and
download only on titles and providers whose daily limit you can spend, and delete and blacklist only subtitle files you can lose. The words for
**Light, dark and true black**, **TalkBack** and **200%** are those of the Sonarr checklist above; **300%** is the largest text setting of the phone,
with every label whole and nothing cut or overlapped. State must always be a word and an icon as well as a colour. Write the date, device, Android
version, server version and the commit beside a box when you tick it; leave the box empty if you did not run the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list.

### Bazarr: what is left to run

All 49 steps below are unchecked. The order that covers the most with the fewest steps is:

1. **Bazarr tile on Home** (no longer applies), **Bazarr service page**, **Provider counts on the page**, **Subtitles page and its tabs**.
2. **Wanted board**, **Search from a Wanted row**, **Search several titles**, **Browse board**, **Posters on Browse and Wanted**, **A title with no language profile**.
3. **A title and its files**, **Search and download**, **Manual search**, **Match words, release names and the order**, **Download one candidate**, **Replace a file**, **Synchronize**, **Delete a
   file**, **Upload a subtitle file**, **Upload that is refused before it is sent**, **Upload when Bazarr cannot save it**, **The uploaded file is not kept**, **Blacklist and delete**, **Remove from the blacklist**, **Waiting for an answer**, **Leaving while it waits**.
4. **History**, **History by day**, **Blacklist tab**, **Providers**, **Providers read again by themselves**, **Language profiles**, **Status**, **Tasks and jobs**, **Updates and events**, **Redaction**.
5. **The Subtitles block on a series, an episode and a film**, **A server that is down**, **Bazarr 1.5**, **A wrong key and a wrong address**,
   **Update over the previous release**.
6. **TalkBack** and **300%** on every step that names them, once, on the phone.

The steps that only a real server and a working provider can answer are **Search from a Wanted row** to **Replace a file**, **Waiting for an answer**,
**Leaving while it waits**, **Providers**, **Redaction**, **A server that is down** and **Bazarr 1.5**.

### Home, the page and the tabs

- [ ] **Bazarr tile on Home.** No longer applies (discovery-first slice 6): Home has no tiles and shows no counts; the counts are on the page. Was: expect the number of movies and of episodes without subtitles, in words, an icon and a colour, and Bazarr's health.
  Nothing is sent when Home opens beyond reads. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Bazarr service page.** The same two counts, the versions of Sonarr and Radarr Bazarr is connected to (or "not connected"), health messages,
  and the shortcuts to Wanted, History, Browse, the providers and Status. A part that fails says so and offers **Retry**. Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Provider counts on the page (the Home tile part no longer applies, discovery-first slice 6).** Under the two counts the page has "Subtitle providers" with Active (green, check),
  Throttled (orange, pause) and Not working (red, error icon) as tiles with a number, a word and an icon; with every provider active it reads "All N
  providers active". Throttle a provider in Bazarr (or break one provider's account) and pull to refresh: Home shows nothing of them (the Home tile line no longer applies, discovery-first slice 6). A tile opens the Providers screen. Stop Bazarr and pull: the wanted counts
  stay, the providers row says it could not be read or shows the last counts with their age and never "All N providers active". TalkBack reads a tile as
  "3 providers throttled, button". No recording of a provider throttled by its own limit exists yet (the recorded ones are a ConfigurationError and a
  ConnectionError with a wait): note the status words Bazarr shows for the provider you throttled. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Subtitles page and its tabs.** Wanted, Browse, History and Blacklist, with movies and episodes chips. A tab's name, count and state are
  spoken. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].

### Wanted, Browse

- [ ] **Wanted board.** Each row a coloured, badged title with "Missing: en, fr" (red), "Only forced or hearing impaired missing" (amber) or
  "Nothing listed as missing" (grey). The tab says "N movies are missing subtitles", or "50 of 120 loaded" while more remain, and **Show more** loads
  the next 50. Pull to refresh. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Search from a Wanted row.** The button of one missing language is named for the title and the language. Pressing it asks first and names
  the cost (every provider, daily limits, sent once). Confirm: the row says the request was sent, not that a subtitle was found. Look in Bazarr's
  History and Tasks: one search. TalkBack: [ ].
- [ ] **Search several titles.** Select titles (at most 10 titles and 20 requests, the ones over are refused with a word), confirm once: the dialog
  counts the requests and runs them one after another, each ending as requested, refused, no answer or not sent; a request with no answer stops the run and what was not sent is marked; **Stop after this request** ends it. TalkBack: [ ].
- [ ] **Browse board.** Movies and series as coloured rows (Complete, Missing N, No language profile, No episode files), the summary chips that filter,
  the sort by name, most missing and last aired, the name box with a capital and an accent. The sort and filter are kept after leaving. When Bazarr
  cannot be read the last board shows with its age. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Posters on Browse and Wanted.** With Bazarr's web login off (1.6.2) or on Bazarr 1.5.0, each Browse and Wanted row shows the title's poster
  at its start, and a title with none shows its initials. Switch Bazarr's web login on (Settings, General, Security, Authentication) and reopen the board:
  the posters go, the rows keep their colours, words and icons, no error banner shows, and one line says posters need Bazarr's web login to be off.
  Bazarr stays connected on the service page (its key is not marked rejected). Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Poster on the title, series and episode screens.** With Bazarr's web login off (1.6.2) or on Bazarr 1.5.0, a movie's screen and a series' screen
  show the poster beside the title, and an episode's screen shows its series' poster. A title with none shows its initials. At 200% and 300% text the
  poster sits above the title and "Missing" and the file buttons stay whole. With the web login on, the posters go, no error banner shows, and one line (the
  same as on Browse) says posters need Bazarr's web login to be off. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the poster is not read). 200%: [ ]. 300%: [ ].
- [ ] **A title with no language profile.** Orange, "No language profile: Bazarr does not search this title", with an icon, counted by the summary chip
  and absent from the Wanted tab. TalkBack: [ ]. 200%: [ ].
- [ ] **A series and its episodes.** The episodes under a heading per season, newest first (Season 2, Season 1, Specials, Other), each heading with its state word, icon, bar and "2 of 10
  episodes have every subtitle"; a complete season collapsed and opened by its heading; each episode tinted with its state word, "Missing: en, fr" and file count; **Missing only** with
  the number hidden; an episode with no video file reads **No file**; an episode opens its title. TalkBack headings: [ ]. 200%: [ ]. 300%: [ ].

### A title and its writes

- [ ] **A title and its files.** Missing languages with a search button each; the subtitle files with language and the end of the path visible, and two
  buttons per file. Tracks inside the video are not listed. The cost line is shown. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Search and download.** Press it for one missing language: it sends at once, with no question (the Wanted row asks, this does not), says "Search request sent", and the title is not
  said to have a subtitle until you refresh. Refresh after a minute: the file is listed, or Bazarr's History says nothing was found. Seconds to the
  file: [ ]. TalkBack: [ ].
- [ ] **Manual search.** Open it: one request that asks every provider (note the seconds: [ ]), each candidate with provider, language, score, what
  matches and what does not. An empty answer is worded and offers **Providers**. **Search again** asks again. TalkBack: [ ]. 200%: [ ].
- [ ] **Match words, release names and the order (#722).** In the manual search each candidate starts with a coloured chip and a percentage: Good match
  (80% and over, green, check icon), Fair match (60% to 79%, orange, warning icon) or Weak match (under 60%, red, error icon), then the provider, the
  language, the release name (up to two further releases on lines beginning "Also", then **Show N more releases** and **Show fewer releases**), the uploader when Bazarr sent one, and what matches. The line above the list
  writes the bands, and "Your video" names the file of the title, to compare with the release names (a very long name is cut in the middle and keeps its extension); with no path from Bazarr, or a path ending in a slash, it is left out. Best match
  first is the default; **Server order** restores Bazarr's order. A score outside 0 to 100 shows "Score: N" with no colour. A long release name wraps.
  Download still names its language and provider. Themes: [ ], [ ], [ ]. TalkBack: [ ] (one item per row, starting with the match word). 200%: [ ]. 300%: [ ].
- [ ] **Download one candidate.** Choose one for a language that has no file: it is sent at once, with no question, and reads "requested" for that candidate, once. A refused one can be tried again; one with no answer
  cannot be sent again. Seconds from the tap to the file: [ ]. TalkBack: [ ].
- [ ] **Replace a file.** Download a candidate for a language that already has a file: the confirmation says the file may be replaced; after it the
  list shows one file. TalkBack: [ ].
- [ ] **Synchronize.** On a file, **Synchronize**: the confirmation says in place, no copy, cannot be undone. Seconds on a feature-length video: [ ].
  Bazarr's History shows a synchronization. TalkBack: [ ].
- [ ] **Delete a file.** The confirmation names the file and says "This cannot be undone". After it the file is off the disk and the list is read
  again. A second tap on the same file while the first is working opens nothing. TalkBack: [ ].
- [ ] **Blacklist and delete.** On a History row of a download that is still on the disk: the confirmation names the title, the language and the
  provider and says Bazarr **deletes the file from the disk, which cannot be undone**, will not use that subtitle again and searches for a
  replacement. After it the row reads Blacklisted and the button is gone. On Bazarr 1.5: remove the file in Bazarr first, then try: the answer is a
  refusal and the row may nevertheless read Blacklisted. TalkBack: [ ].
- [ ] **Upload a subtitle file.** On a film and on an episode, tap **Upload subtitle file**: the Android picker opens and the .srt files you have are
  visible in it (note if not: [ ]). Choose one: a dialog lists the languages Bazarr has turned on and **Continue** is off until one is chosen. The
  confirmation names the file, the language, forced, hearing impaired and the video. Choose a language that already has a file: it says the file is
  replaced and the button reads **Upload and replace**. Confirm: "Upload requested" and **Check Tasks**; on Bazarr 1.6 the job then appears under
  Finished recently as "Uploading ...". Seconds from the tap to the file on Bazarr: [ ]. After a refresh the list shows the file. TalkBack: [ ]. 200%: [ ].
- [ ] **Upload that is refused before it is sent.** Choose a video file, an empty file and a file above 10 MB: each is refused with a message and
  nothing is sent (Bazarr's History shows nothing). Cancel at the picker, the language dialog and the confirmation: nothing is sent. TalkBack: [ ].
- [ ] **Upload when Bazarr cannot save it.** Upload for a video whose file Bazarr cannot find (a path that is not mapped): the message carries Bazarr's
  own words, once, and the app does not send again. Upload with Bazarr stopped half-way: the message says there was no answer and that it was not sent again.
  TalkBack: [ ].
- [ ] **The uploaded file is not kept.** After an upload, look for the file in the phone's app storage and cache (or reinstall-free check with a file
  manager): no copy of the subtitle remains. Done: [ ].
- [ ] **Remove from the blacklist.** On a Blacklist entry: the confirmation says Bazarr may download the subtitle again and that no file is deleted;
  after it the entry is gone. TalkBack: [ ].
- [ ] **Waiting for an answer.** Start a search and watch the note: on Bazarr 1.6 it is sent at once; on 1.5 it waits for the answer (up to 5
  minutes). A message that says there was no answer says the request may still be running and was not sent again. TalkBack reads the waiting text: [ ].
- [ ] **Leaving while it waits.** Start a search, go back at once, return after a minute: the item shows the request as sent or as with no answer, and
  Bazarr's History shows one search. A second tap during the wait opens nothing. TalkBack: [ ].

### History, blacklist, providers, profiles

- [ ] **Download figures on History.** Above the events, "Downloads and upgrades" with "Today and the 6 days before" and "Today and the 30 days before", each with a number of movies and
  of episodes in words. Download a subtitle in Bazarr, pull to refresh: the number rises. With Bazarr stopped the line reads "The download figures could
  not be read." with a refresh button and the events still list. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Downloads per day chart (#797).** Under each of the two periods a bar for every day: movies solid, episodes striped on top, a legend
  with a film and a television icon, the first and last date written under the bars as Bazarr sent them, and a line such as "7 downloads in 7
  days, most on 2026-12-10". Without Bazarr downloading for days the days read as a tick and a quiet chart, or "No subtitles downloaded in the last
  7 days". **Show table** lists date, movies and episodes of every day; **Show chart** returns. Bars and legend are told apart with colour
  removed (grayscale setting). Themes: [ ], [ ], [ ]. TalkBack reads the summary line once and the table rows as sentences: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **History.** Newest first, each event a badge with an icon and words (Deleted, Downloaded, Downloaded by hand, Upgraded, Uploaded, Synchronized,
  Translated; an unknown one reads Other with Bazarr's own description), the language, provider, score and Bazarr's time text. Blacklisted and Can be
  upgraded tags. Filters by action, language and provider narrow the loaded events. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **History by day (#732).** A heading for each day, the date only and never **Today** or **Yesterday** (the day is the server's own), above rows
  that show the time only. The heading says how many events of that day are loaded ("14 events loaded so far" while **Show more** is there, "14 events"
  when every event is loaded) and, where some are blacklisted, "2 blacklisted" with an icon. Bazarr gives no time zone: the day is the date Bazarr printed,
  so compare it with Bazarr's own History, ideally with the server in another time zone than the phone: no Today or Yesterday appears. A date more than a day ahead, or with a four-digit year, sits under **Date not given**. An event whose time Bazarr printed in another form sits under **Date not
  given** and keeps Bazarr's text. Tap **Show more**: the counts grow and no heading repeats at the seam. Choose an action, language or provider: the
  counts follow the rows left. TalkBack reads each heading whole and not as a button, and a row with the full date. Themes: [ ], [ ], [ ]. TalkBack: [ ].
  200%: [ ]. 300%: [ ].
- [ ] **Blacklist tab.** Movies and episodes: title, language, provider and time. An episode entry opens its series. TalkBack: [ ]. 200%: [ ].
- [ ] **Providers.** Each provider as a coloured badge with an icon and a word: Good, Throttled (with Bazarr's reason and when it tries again), Not
  working, Status unknown; throttled first. Nothing resets or edits one. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Providers read again by themselves.** Under the note the screen says "Read just now". Leave it open: about every minute it reads again (watch
  Bazarr's log: one request to `providers`, and no more) and the line returns to "Read just now". Reset a throttled provider in Bazarr's own web page: within a
  minute the phone shows it as Good with no tap. Wait three minutes with the Bazarr server stopped: the list stays, the line says "Read 3 minutes ago", a
  throttled provider reads "Tries again in 12 hours, as read 3 minutes ago" (the server's own words, never a clock time) and **Retry** shows; start Bazarr and
  tap **Retry**: it reads at once. Open another page over it, or press Home, and wait two minutes: Bazarr's log shows no request; come back: one request at
  once. Themes: [ ], [ ], [ ]. TalkBack: [ ] (reads the age first, once, and does not announce each re-read). 200%: [ ]. 300%: [ ].
- [ ] **Language profiles.** Each profile with its languages (forced and hearing impaired in words and icons), its cutoff and the titles that use it.
  Read only. A Browse row, a title and a series name their profile. TalkBack: [ ]. 200%: [ ].

### System pages and secrets

- [ ] **Status.** The version of Bazarr, Python, the operating system, the time zone, the start time and the connected Sonarr and Radarr versions; no
  folder path, no root folders and no disk space. TalkBack: [ ]. 200%: [ ].
- [ ] **Tasks and jobs.** Bazarr's scheduled tasks with its own words for the interval and the next run, **Running** while one works, and the jobs
  queue on 1.6 (none on 1.5). Under **Finished recently** the last failed jobs (Failed, red, with an icon) and then the completed ones, each with its finish time; Bazarr keeps only the last 10 of each, and loses them when it restarts ([#569](https://github.com/arr-client/arr-client/issues/569)). TalkBack: [ ]. 200%: [ ].
- [ ] **A request Bazarr took that then fails.** On Bazarr 1.6 start a search for a title whose file Bazarr cannot read, or download a candidate after it
  expired: the note says Bazarr took the request, which does not mean it worked, and offers **Check Tasks**. TalkBack: [ ]. 200%: [ ].
- [ ] **Check Tasks.** The button opens the tasks page with one read of the jobs; a pull down reads again; the failed job is at the top of **Finished
  recently** with its name and no folder, address or key. TalkBack: [ ]. 300%: [ ].
- [ ] **Bazarr 1.5 has no finished list.** Tasks shows no jobs and no error; the note after a request still offers Check Tasks. TalkBack: [ ].
- [ ] **Updates and events.** The latest releases with their notes; the log lines with the warnings and errors filter. TalkBack: [ ]. 200%: [ ].
- [ ] **Redaction.** Make Bazarr log an address, a path and a key (a provider with a wrong password, a path that is not mapped): none shows in Events
  or Status; an address shows as hidden and a key as [redacted]. TalkBack: [ ].

### Linked services, connection, upgrade

- [ ] **The Subtitles block on a series, an episode and a film.** On the Sonarr and Radarr screens of a linked Bazarr: the missing languages, the
  files and **Manage in Bazarr**, and the same writes with the same confirmations. It is absent where Bazarr is not linked. TalkBack: [ ]. 200%: [ ].
- [ ] **A server that is down.** Stop Bazarr: the page and each tab keep the last data with its age and offer **Retry**; the app does not
  freeze. Start it and expect it to read again by itself. TalkBack: [ ].
- [ ] **Bazarr 1.5.** Add Bazarr 1.5.0: it is accepted; a search or a download is answered inside the request; there is no jobs queue; a blacklist add
  whose file is gone is refused and may leave the row. A Bazarr older than 1.5 (for example 1.4.5) is refused as too old, with its version. TalkBack: [ ].
- [ ] **A wrong key and a wrong address.** The messages for a rejected key, a closed port, the address of another service and a sub-path with no
  Bazarr. TalkBack: [ ].
- [ ] **Update over the previous release.** Install this build over the one before it with your services in it: they, their sign-ins and accepted
  certificates are kept.
- [ ] **Light, dark and true black, and 300%.** Every Subtitles tab, the providers and profiles screens and the Bazarr page in each theme and at the
  largest text size: nothing cut, overlapped or unreadable. TalkBack reads every control's name and state. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 300%: [ ].
