# Subtitles

Subtitles need a Bazarr service. Bazarr is not a library: it is linked to the movie and series
services it serves.

## Link Bazarr

Open **More**, **Services**, the options of the Bazarr service, then **Linked services**. Choose the
Radarr and Sonarr services it gets subtitles for. Nothing is linked unless you choose it. The
profile needs a movie or series service to link.

## Use it

- On a linked movie or series screen, a **Subtitles** section shows the languages that are missing,
  the subtitle files, and **Manage in Bazarr**. Tracks inside the video are not listed.
- **More**, **Subtitles** has tabs for what is **Wanted**, **History**, **Blacklist** and **Browse**,
  for movies and episodes.
- **Blacklist** lists the subtitles Bazarr was told never to use again, which is why a good-looking
  file is not picked: the title, the language (forced and hearing impaired in words), the provider
  and when. Tap an entry to open its title; an episode entry opens its series. **Remove from
  blacklist** takes one entry off, after a question that names it: Bazarr may then download that
  subtitle again, and no file is deleted. There is no way to empty the blacklist from the app. The
  identifier of the subtitle is not shown. Movies come as one list; episodes 50 at a time with
  **Show more**.
- **Browse** is a coloured board. Each movie or series is tinted and badged with its state, in words
  and with an icon: **Complete** (nothing missing, green), **Missing** with how many (red), or **No
  language profile** (orange: Bazarr never searches a title that has no language profile), or, for a
  series with no episode file, **No episode files** (grey; it is not called complete). A title
  that is not monitored says so. A series shows a bar and the words "3 of 4 episodes have every
  subtitle". The figures above the list (All, Complete, Missing, No profile) filter it. Sort by
  name, most missing or, for series, last aired; the name box finds a title with or without accents.
  The sort and the filter are kept for next time. Bazarr lists 50 titles at a time: the board says
  how many are loaded of the total, and the figures, the filters and the name box work on the titles
  loaded until you choose **Show more**; each figure says so to a screen reader and in its tooltip. If Bazarr cannot be reached, the last list read is shown
  with its age. Bazarr's own file path of a title is never read. A poster is drawn at the start of each
  Browse and Wanted row, or the title's initials when there is none. Bazarr hands pictures only to a
  signed-in web page, not to the app's key: they show while Bazarr's web login is off (and on Bazarr
  1.5). With the login on, Bazarr answers no and the rows show initials with one line saying posters
  need Bazarr's web login to be off; the rest of Bazarr keeps working. The same poster sits beside the
  title on a movie's screen and a series' screen, and an episode's screen shows its series' poster; at
  large text it moves above the title. A title with none, or a poster Bazarr refuses, shows its initials
  and the same single line.
- Each event on the History tab and each entry on the Blacklist tab shows the poster of its title at the
  start (an episode shows its series' poster), asked for only as the row is shown. A title with none, or a
  poster Bazarr refuses, shows its initials, the row still opens, and the one line about the web login is
  shown once at the top of the list, not on every row. A title's own history on its screen carries no poster
  of its own, since the screen already shows it.
- A series' episodes are grouped under a heading per season, newest first as in Sonarr: **Season 2**,
  **Season 1**, **Specials** (season 0), and **Other** last for an episode for which Bazarr names no season.
  Each heading says how the season stands, in words, an icon and a colour, with a bar and "2 of 10
  episodes have every subtitle": **Complete** (green), **Missing N** (red, N episodes),
  **Only forced or hearing impaired missing** (orange), **Not monitored** or **No episode files** (grey), or, for a series with no language profile, **No language profile** (orange; Bazarr never searches it, so nothing is called complete). A season that
  is complete is collapsed; tap a heading to open or close it (TalkBack reads, for example,
  "Complete, Season 3, 10 of 10 episodes have every subtitle, collapsed"). The choice is kept only
  while the screen is open. Each episode is tinted and badged the same way, with "Missing: en, fr"
  and its number of subtitle files (a heading also says how many episodes have no file or are not monitored, and while Bazarr's language profile for the series has not been read nothing is called complete); an episode whose video file Bazarr does not list reads **No
  file** in grey, because nothing can be searched for it. **Missing only** hides what is complete,
  and says how many episodes it hides; when nothing is missing it says "Every episode has every
  subtitle" and offers **Show all episodes**. Tapping an episode opens it as before. The counts are
  those of the episodes Bazarr lists for the series, with no extra request.
- **History** shows each event with a coloured badge, in words and with an icon: Downloaded,
  Downloaded by hand, Upgraded, Uploaded, Synchronized, Translated or Deleted (an action number the
  app does not know reads Other, with the description Bazarr gave). A **Blacklisted** or **Can be
  upgraded** tag appears where Bazarr says so. Filter chips and menus narrow the events already
  loaded by action, language and provider; **Show more** loads older ones. The events are grouped
  under a heading for each day, written as the date only (Bazarr gives no time zone, so the app never
  says Today or Yesterday here: the day is the server's own), and the rows give the time only. The heading says how
  many events of that day are loaded and how many are blacklisted ("2 blacklisted", with an icon);
  while **Show more** is there it says "loaded so far", because older events of the day may still
  come, and the counts follow the filters. Bazarr gives no time zone, so the day and the time are
  those Bazarr printed, not converted; an event whose time Bazarr printed in another form is under
  **Date not given** and keeps Bazarr's own text. The title screen's recent history and the
  Blacklist tab are not grouped. Above the events,
  **Downloads and upgrades** gives the number of movie and episode subtitles Bazarr downloaded for
  today and the 6 days before, and for today and the 30 days before (downloads, manual downloads
  and upgrades, as Bazarr counts them; the earliest day counts only from the current time of day).
  Under each period is a chart with a bar for each day Bazarr sent, as it sent the date (no Today or
  Yesterday): movies are a solid bar and episodes a striped bar on top, with a legend in words and
  icons, so the two never rely on colour. A day with no downloads shows a small tick; a day Bazarr
  sent no count for shows a dot and is counted in words, never as zero. A line gives the total, the
  number of days and the busiest day ("7 downloads in 7 days, most on 2026-12-10"), which is what a
  screen reader reads instead of the bars; **Show table** swaps the chart for the date and the
  movies and episodes of each day. When every day counted nothing the chart says "No subtitles
  downloaded in the last 7 days"; when Bazarr sent fewer days than the period has, it says "Bazarr
  sent 3 days". The chart uses the same two reads as the figures.
  Refreshing the list reads them again;
  if Bazarr cannot give them, a line says so and the events still list. The time is the text
  Bazarr gives. A download that is still the file on disk has **Blacklist and delete**, here and in
  the recent history of a title: it asks first, naming the title, the language and the provider,
  and says that Bazarr **deletes the subtitle file from the disk, which cannot be undone**, never
  uses that subtitle again and searches for a replacement (some providers limit searches per day).
  The app checks just before, and again after you confirm, that Bazarr still lists that file and
  that this download is the latest change to it; if not, nothing is sent. The request is sent once;
  if Bazarr does not answer in time the app says so and does not send it again, so refresh to see
  what happened. The path of the file is never shown.
- The subtitle screen of a movie or episode ends with **Recent history**: the last ten events of
  that title. It reads, and offers **Blacklist and delete** on a download, as above.
- **Wanted** says how many movies or episodes Bazarr lists as missing subtitles ("50 of 120 loaded"
  while more remain). Each row is tinted and badged in words and with an icon: **Missing** with
  how many (red), **Only forced or hearing impaired missing** (amber), or **Nothing listed as
  missing** (grey). A button per missing language searches it and downloads the best match, after
  a question that names the cost. **Select titles** picks at most 10 titles and 20 requests and
  asks once, saying how many requests will be sent; they go one after another, each once. A
  request with no answer stops the run and is never sent again, and the result lists, per title
  and language, what was requested, refused, left without an answer, not sent or left out. A
  title whose earlier request had no answer is left out. **Requested** means Bazarr took the
  request, not that a subtitle was found. **Stop after this request** ends a run: the request under
  way finishes and is reported, the rest are not sent. Keep the app open while a run works: what was
  sent is remembered only while the app is open, so if the app is closed mid-run a title could be
  searched again and spend provider limits twice. Refreshing the list forgets what was sent.
  Nothing is searched when the tab opens.
- The subtitle screen of an item can search and download a missing language, search the providers
  and pick a candidate (the search can take up to two minutes), synchronize a file, or delete one.
  Synchronizing and deleting ask first, and neither can be undone.
- **What sends at once and what asks.** **Search and download** on a title screen sends at once, with
  no question ("Search request sent to {name}."), and a search can write a new subtitle file: in a test it
  did, for a language that had none. Choosing a candidate for a language that has no file also sends at
  once. A search from a Wanted row, a run over several titles, a synchronization, a delete, a blacklist
  add or removal, an upload, and a download that may replace a file all ask first.
- **Synchronize** changes the subtitle file in place on the server. No copy is kept.
- **Upload subtitle file**, on the screen of a movie or an episode, sends a subtitle file from the phone to Bazarr, which
  saves it next to the video. Choose the file (the picker is limited to the endings Bazarr takes: .srt, .sub, .smi, .txt, .ssa,
  .ass, .mpl and .vtt; a file with another ending, an empty one or one above 10 MB is refused with a message and nothing is
  sent), then the language from those Bazarr has turned on, with **Forced** and **Hearing impaired**. The confirmation names
  the file, the language and flags and the video, and says whether a file of that language is listed and would be replaced,
  which cannot be undone, or that the list could not be read. The request is sent once; the app does not keep the file. As with
  the other writes, "Upload requested" means Bazarr took the request, not that a subtitle was saved: Bazarr checks only the
  ending of the file name, so it can answer yes and save nothing, or save a file that is not a subtitle. Check the list of files
  and **Check Tasks** afterwards. If Bazarr refuses (for example it cannot find the video: "Path mapping issue?"), the app
  shows Bazarr's own words. Translating and extracting subtitles are not offered: translation sends the text to an outside
  service chosen in Bazarr.
- **Search providers** lists each candidate with a coloured word, an icon and a percentage: **Good match** (80% and over,
  green), **Fair match** (60% to 79%, orange) or **Weak match** (under 60%, red). The line above the list says so. Below it comes
  the provider, the language (with Forced and Hearing impaired), the release the subtitle was made for (the first one Bazarr
  lists, then up to two others on lines beginning "Also", with **Show N more releases** for the rest), who uploaded it when Bazarr says, and what matches and does not. "Your video"
  names the file of the movie or episode, as Bazarr already told the app (a very long name is cut in the middle and keeps its
  extension), so you can compare it with the release name: the
  closer they are, the likelier the subtitle is in sync. Candidates come best match first; **Server order** shows them as Bazarr
  sent them, until you leave the screen. A score outside 0 to 100 is shown as "Score: N" with no colour. The colour is a hint,
  not a promise: nothing is downloaded for you, and the provider addresses Bazarr sends are not shown or kept.
- **Download** asks first when a file for that language (with the same forced and hearing-impaired
  setting) is already listed, or when the list of files could not be read, because it may replace that file. Bazarr names files by language and flags and has a single-language setting, so a download with no question can still replace a file: the word is "may".
- **Search and download** and **Search providers** ask every provider Bazarr has. Some providers
  limit searches and downloads per day. The app searches only when you ask, once.

- The providers button on the Subtitles page lists each provider Bazarr uses, with a coloured badge,
  an icon and a word: **Good**, **Throttled** (with Bazarr's reason and when it tries again),
  **Not working** or **Status unknown**. Throttled providers come first. The manual search offers
  **See the providers** when nothing was found. The list is read only: no account details are read,
  and resetting throttled providers is done in Bazarr.
- The providers list says when it was read ("Read just now", "Read 3 minutes ago") and reads again about
  every minute while it is on screen. It reads nothing while another page covers it or the app is in the
  background, and reads at once when you come back. Bazarr's wait ("in 12 hours") is Bazarr's own words
  with no time zone, so once the list is a minute old it reads "Tries again in 12 hours, as read 3 minutes
  ago": the wait counts from that read, and the app never turns it into a clock time. When a read fails the
  list stays with the age of the last good read and a **Retry** button.
- The language profiles button on the Subtitles page lists each profile Bazarr has: its languages
  (forced and hearing impaired in words and icons), its cutoff in words, and how many movies and
  series use it. The counts cover the titles loaded (50 at a time) and say so. A Browse row, the
  screen of a movie or series, and an episode (through its series) name the profile of the title.
  A title with no profile reads, in orange, "No language profile: Bazarr does not search this
  title". Profiles are read only; they and the profile of a title are changed in Bazarr.

## Status, tasks, updates and events

On the Bazarr service page, **Status** opens the same pages Sonarr and Radarr have, read only.

- **Status** shows the version of Bazarr, Python, the operating system, the time zone, when Bazarr
  started and for how long, the versions of Sonarr and Radarr it reports, and its health problems.
  The folders Bazarr runs from are not shown. There are no root folders and no disk space.
- **Scheduled tasks** and the **jobs** queue are on the tasks page. A task says in Bazarr's own
  words how often it runs and when it runs next, and **Running** when Bazarr is working on it. A
  running or waiting job shows its state with a colour, an icon and a word, how far it has got and
  Bazarr's message. Under **Finished recently** are the last jobs Bazarr finished, failed ones
  first, each with Failed or Completed in a colour, an icon and a word, and when it finished. A
  failed job shows Bazarr's name for it and any message, with addresses, folders and keys hidden;
  Bazarr keeps only the last 10 failed and the last 10 completed jobs, and forgets them when it
  restarts. Bazarr 1.5 has no jobs queue, so none are listed. The app cannot run a task or
  change a job: that is done in Bazarr.
- **Updates** lists the latest releases with their notes. Bazarr is updated on its own server. When your version is not in Bazarr's short list, the app compares it with the newest release and says so only if yours is older.
- **Events** lists the log lines, with a filter for warnings and errors. Bazarr's log can hold
  addresses, host names, folders, keys and the accounts of providers, so every line is shown with
  those hidden as `[redacted]` and cut to a length; a bare account name written in a sentence cannot
  be told from other words and may show. The time of a line is Bazarr's own, in its own time zone. The app reads the log once and pages it on the phone, keeping only the hidden-and-cut text in memory until you pull down to read it again or close the app. Only the newest 2000 lines are kept, and the page says so when there are more.

A search, a download or a synchronization can take a while on Bazarr's side, so the app waits up to
five minutes (two for the manual search of the providers) and says so while it waits. You can leave
the screen meanwhile; the request carries on and is not cancelled. If there is still no answer, the
app says the request may still be running and does not send it again; refresh the item to see what
changed.

What a real Bazarr did in a test with one local provider: Bazarr 1.6.2 queues the work, answers at
once and finishes within a second; Bazarr 1.5.0 does the work before it answers, in under half a
second. How long a search with several real providers takes was not measured. Because 1.6.2 answers
before the work is done, a search or a download it accepted can still fail in its job queue (for
example a candidate it no longer holds). The app then says that Bazarr took the request, which does
not mean it worked, and offers **Check Tasks**: the tasks page lists the last failed and completed
jobs. The app does not match a failed job to a title; it lists the jobs.

- **Home** has a tile for Bazarr and a page behind it. The tile and the page count the movies and
  the episodes that lack a subtitle, in words and with an icon (orange while there are some, green
  when there are none). The page also names the versions of Sonarr and Radarr that Bazarr is
  connected to, or says "not connected", and shows what Bazarr reports as a problem, such as a
  missing language profile, as plain text. It opens **Wanted subtitles**, **Subtitle history**,
  **Browse subtitles** and **Subtitle providers**. A count that could not be read is left out, and
  an old one is shown with its age. Bazarr gives no notifications.
- The Bazarr page also has a **Subtitle providers** block: how many providers are **Active** (green,
  check), **Throttled** (orange, pause icon) and **Not working** (red, error icon), and **Status
  unknown** when Bazarr does not say. It reads "All 3 providers active" only while the read is
  current. A tile opens the providers list. The Home tile adds a line such as "2 providers
  throttled" only when something is throttled or not working and the read is under a minute old. If the providers could not be read
  the page says so with **Retry**, the counts of titles stay, and an old count shows its age and is
  never called "all active". The wait of a throttled provider is on the providers list, not here.

Bazarr acts on its own time. A request that was sent may still be working, and a failure may show
only in Bazarr's log; refresh to see what changed.

Back to [Home](Home).
