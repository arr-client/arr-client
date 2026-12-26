# Indexer search

Needs a Prowlarr service. **More**, **Indexer search** has four tabs.

## Search

Type a search term and press search. Nothing is searched until you ask: a search asks every chosen
indexer, and some indexers count each search against a daily limit. A search can take up to two
minutes and the results are not kept if you leave the screen. An indexer that fails a search is left
out without a warning.

**Filters** limits the search to chosen indexers and categories; where nothing is chosen, every
indexer and every category is searched. It also holds the kind of search: Text, Movie, TV, Audio or
Book. A search by kind may find fewer results than a text search, because an indexer answers it only
when it supports that kind. Changing the filters does not search. A notice over the results says
that they are from the earlier search, and **Search again** repeats the search with the new filters.

A search asks each chosen indexer for up to 100 results. If an indexer sent all 100, the list says so
and that it may be cut off. Where Prowlarr says that indexer can send more, **Show the next 100**
asks only the cut-off indexers for the next 100, once per press, and adds what they send to the
list. It may count against their limits, and nothing is asked until you press it. Where the indexer
cannot send more, or the app could not read whether it can, the app says so and shows no button;
narrow the search with a more exact term, a category or a kind instead.

A result shows its indexer, size, age and peers, and, where the indexer sent them, its categories,
number of files, how often it was grabbed, the day it was published and its flags (for example
Freeleech). A fact the indexer did not send is left out.

**Filter the found results** with the words box and the chips All protocols, Torrent and Usenet. Under the
count of results, the button **Filter and select** opens them, together with the kind chips, the seeder
sentence and the way to select several results; it starts closed so that the first result is on the screen
of a small phone at large text, and TalkBack says whether it is open. A result stays when its title or indexer
holds every word (capitals do not matter) and it is of
the chosen protocol. This only hides results already found: nothing is asked of Prowlarr, and the count
says how many of the found ones are shown.

**Kind.** Each result starts with a small outlined tile with an icon and a word for what it is, read from the
categories the indexer gave it: **Movies**, **TV**, **Audio**, **Books**, or **Other** for console, PC, adult and
anything else. The tile is grey like the page: red, purple, green and orange are kept for state. A result the indexer
gave no category has no tile and is never called Other; the **Categories** line under the title keeps the exact
subcategory. When the results are of more than one kind, a row of chips above the list, **All kinds** and one chip per
kind found, each with how many of the found results are of it ("Movies 12"), narrows the list. The chips work together
with the protocol chips, **Hide dead** and the words box, and the line "N of M results shown" says how many show. They
only hide results already found, on your phone: nothing is asked of Prowlarr or the indexers. If nothing is left the
page says which kind it was and **Show all results** takes the filters off. A result you ticked in select mode stays
ticked when a filter hides it, a line says how many are hidden, and only the results shown are grabbed.

**Seeders.** A torrent result is tinted, edged and marked in words, with an icon: **No seeders** (0, red),
**Few seeders** (1 to 4, orange) or **Well seeded** (5 and over, green). The mark is read aloud for the row after the
kind. A result for which the indexer sent no number, and every Usenet result, has no mark: no number is not the same as
nobody seeding. The button **What the seeder badges mean**, inside **Filter and select**, opens a sentence saying what each band is;
it starts closed and TalkBack says whether it is open. The number is the indexer's claim and can be out of date. The chip **Hide dead** hides the
No seeders results and says how many it hides; it only hides results already found, and nothing is asked of Prowlarr.

**Grab** asks first. The confirmation says that the result is sent to Prowlarr once, and lists the
download clients that are turned on and of the result's protocol, read from Prowlarr, with Prowlarr's own
choice (by priority, or the client set on the indexer) as the first and default. Choose one to send it to
that client; the answer names it. A client of another protocol or one that is turned off is never offered.
If the clients cannot be read, or none is turned on for that protocol, the confirmation says so and
Prowlarr chooses. Grabbing a result marked No seeders adds a line that nobody is seeding it and the download may never start; the grab is still yours to make. Prowlarr only hands the result over: if it cannot, for example because it has no
download client for that kind of result, the app says so. If the app cannot tell whether a grab arrived,
it does not send it again by itself; check the download client first, and a second grab of that result
asks again.

**Select results to grab several** adds a checkbox to each shown result, at most 10 at a time, with
**Select all shown**, **Select none** and **Stop selecting**, and a bar at the foot with the count and the
Grab button. Results that cannot go in a batch are shown with the reason: an earlier grab of unknown
outcome (grab it alone to repeat it), a protocol Prowlarr did not give, or a protocol no turned-on client
takes. The confirmation lists the titles and, for each protocol, the clients Prowlarr chooses among;
Prowlarr's bulk grab takes no client, so none can be chosen for several. One request is sent, once. The
answer lists every result: **Accepted**, **Not reported as grabbed** (Prowlarr gives no reason: the result
may have expired, or the indexer or the download client failed), **Outcome unknown** (it was not sent
again), or **Not sent** with the reason. A result that is not reported as grabbed or is of unknown outcome is never
sent again in a batch, and a single grab of it asks again first; check the download client before
grabbing it again.

## Indexers

Lists the indexers, whether they are turned on, and when one is paused after failures. A paused
indexer reads as paused (orange) and not as turned on, because Prowlarr does not search it until
the time passes; one that is turned off reads as turned off (grey). If Prowlarr's failure status
cannot be read, the indexers are still listed with a note and a button to read it again, and the
search filters still offer them. Prowlarr
reports failures only for indexers it has paused, so an indexer with no failure shown may still have
failed. Prowlarr health problems also show on Home, and can be notified (see
[Notifications](Notifications)).

Each indexer is a coloured row: green for turned on, orange for paused, grey for turned off, each
with an icon and the words. The row also shows how it is reached (Torrent or Usenet), whether it is
Public, Semi-private or Private, its priority (1 is the highest), what it serves (Movies, TV, Audio,
Books, from the categories Prowlarr sent) and its tags. No setting, address or key is shown.

At the top, **All**, **Turned on**, **Paused** and **Turned off** count the indexers; tap one to show
only those, tap it again to show all. **Sort by** Name, Priority or State, and **Find an indexer by
name** narrows the list. The sort and the chosen state are kept for next time; the typed name is not.

The name box ignores capital letters and accents. The app's local database moves to a new version with
this feature, so an older build of the app cannot open it afterwards; the saved list and choices live in
a small table of their own, cleared with the cache.

The last list Prowlarr gave is kept on the device. When Prowlarr cannot be reached, that list is shown
under a notice that says how old it is and why it could not be refreshed.

**History of this indexer** under an indexer opens the History tab for that one.

Each indexer also shows its own figures for the last 30 days: Queries, Grabs, Failed and Average
response. Failures and a slow average (two seconds or more) are shown in the warning colour with the
word. An indexer that was not asked at all says "No activity in this period". If Prowlarr's figures
cannot be read, the indexers are still listed under a warning with a button to read them again.

**Search this indexer** opens the Search tab with only that indexer chosen in the Filters. It does not
search: type a term and press Search, which costs a query at that indexer.

## Statistics

The Prowlarr page has a **Statistics** entry. Choose 7, 30 or 90 days; the app asks Prowlarr for that
period and shows it read only.

- Totals: queries, grabs, failures and the average response time of all indexers.
- Worth a look: the indexer with the highest failure rate, the slowest one and the one most grabbed
  from. A failure rate of one in ten or more is called "Failing often" and an average response of two
  seconds or more is called "Slow", each with a colour, an icon and those words. Below that the same
  indexers are still named, without the warning. The screen states both limits.
- Charts: queries and grabs by indexer, queries and grabs by app, failure rate by indexer, and average
  response time. A chart names the ten biggest; **Show as table** lists every indexer or app with the
  same numbers, for a screen reader too.
- By app: which app asked your indexers (Sonarr, Radarr, Lidarr, Readarr, or Prowlarr itself), with
  its queries and grabs in words. Prowlarr records the app as a user agent such as `Sonarr/4.0.1`; the
  app shows only the name and adds the versions of one app together. Only a known app name is shown
  (Sonarr, Radarr, Lidarr, Readarr, Whisparr, Prowlarr, Bazarr, Overseerr, Jellyseerr, Seerr, Mylar,
  qBittorrent, Jellyfin, Plex, Emby, Tautulli, LunaSea, nzb360, Mozilla, Other), written the same
  whatever case was sent. Everything else, including names that could be a person, a device or a host,
  shows as Unknown app. An app that is not on the list therefore also shows as Unknown app. The addresses of the clients are not shown. Where no app asked in the period, the screen
  says so.
- A failed query is one of the queries, not an extra one: an indexer with 4 queries of which 1 failed
  shows 25 % failed. The average response covers the queries and feed checks Prowlarr timed.
- Tap a figure to open the indexers list with only that indexer; **Show all indexers** lifts the choice.
- If Prowlarr cannot be read, the last numbers stay with their age. If it has no figures for the period
  (no indexer was searched), the screen says so.

## History

What Prowlarr recorded, newest first: searches an indexer answered, releases grabbed, RSS reads,
sign-ins and information reads. Each row says what happened, which indexer, the text that was
searched (as typed), the release that was grabbed, how many results came back, the download client,
when, and whether it succeeded. A row is green for a search that worked, purple for a grab, grey for
the other events that worked and red for anything that failed; the word Succeeded or Failed is
always written too. A kind of event the app does not know shows the name the server gives it.

The events are grouped under a heading for each day on the phone: **Today** and **Yesterday** with the
date (only the date if relative dates are off in Settings), then the date. Under a heading the rows give
the time only; a screen reader says the full date with the time. The heading says how many events of
that day are loaded and, where some failed, how many ("2 failed", with a red icon). While **Show older**
is there the heading says "loaded so far", because older events of the same day may still come; once
every event is loaded it says only the number. The counts follow the filters and the **Asked by** chips.
A day is the day on your phone, so an event just after midnight is under the next day.

A search or grab also says **Asked by** the app that sent it, what kind of search it was (general,
TV, movie, music or book; any other kind is left out) and how long the indexer took. A time of two seconds or more is written
**Slow**, with a warning colour and an icon. Only a known app is named (see Statistics); for any other the Asked by line is left out. Anything Prowlarr did not record is left out, never shown
as zero. **Asked by** chips under the filters list the apps found in the events already loaded and
filter them on the phone, without asking Prowlarr again; the line under them says how many of the
loaded events are shown, for example "3 of 50 loaded". Older events that are not loaded yet are not
included until you load them.

The chips choose one kind of event; **Failures only** keeps what failed; **Indexers** chooses one or
more indexers, and where none is chosen all are shown. Older events load on request with **Show
older**. If a read fails, the events already read stay with how old they are, and a retry button.

Reading only: nothing is marked as failed or removed, and the addresses Prowlarr records for each
request are not shown, because they can hold an indexer's key.

## The Prowlarr page

Open Prowlarr from the services strip at the bottom of Home. The page counts your indexers in words, with an icon and a colour each:

- **Turned on** (green): on and not paused.
- **Paused after failures** (orange): on, but Prowlarr has paused it until a time that has not passed.
- **Turned off** (grey): turned off in Prowlarr.

Under **The last 24 hours** it shows how many queries were sent to the indexers and how many grabs were made. This is a rolling window, from 24 hours ago to now, not a calendar day. Health
messages and shortcuts to Indexer search and Statistics follow.

Home shows no counts. Nothing is sent when you open the page: the app only reads the
indexers, their status and their figures. If a read fails, the last
counts stay with their age, and a count that was never read is not shown.

## Setup

What Prowlarr is set up with, read only. Three sections, each row coloured with an icon and a word:

- **Applications**: the apps Prowlarr copies its indexers to (Sonarr, Radarr, Lidarr, Readarr and
  others), each with its kind, its sync level (keeps fully in step, adds and removes only, or off),
  whether it is turned on, and its tags. An app that has tags only receives the indexers that share
  one of them. If Prowlarr reports a problem with an application, the row says so in orange or red.
- **Download clients**: each with its protocol, whether it is turned on and its priority (1 is the
  highest). Prowlarr hands a grabbed result to one of these by its protocol.
- **Tags**: each with what uses it (the applications and indexers by name, notifications and proxies
  counted), or that nothing does.

Keys, passwords, user names and addresses of applications and download clients are never read into
the app, shown or kept, and nothing here changes Prowlarr or starts a sync. A section that cannot be
read says so and offers a retry; the rest stays.

## Status

**Status** is on the Prowlarr service page: the version, branch, database and run time, the health
problems, and from it the scheduled tasks, the updates and the events with a level filter. Prowlarr
has no root folders and no disk space, so those sections are not shown. It is read only; nothing is
restarted, updated or backed up from the app. The lines of the events are shown with keys and the
addresses that carry keys replaced by [redacted].

## Versions, and what was checked

The app needs Prowlarr **1.17.2.4511 or later** and refuses an older one as too old. Before 1.17 Prowlarr
answered a grab that had failed as if it had worked, and ignored the download client you chose, so the app
could not tell you the truth about a grab. It is tested against 3.1.0.5799.

Prowlarr is **partly verified**. On 2026-12-09 the app's own requests were run against throwaway Prowlarr
3.1.0.5799 and 1.17.2.4511 servers with a fake indexer and test download clients: connecting, the indexers,
searching by kind with an empty answer and a failing indexer, the next 100 results, grabbing one result and
several (with Prowlarr's own client choice and a chosen one), the refusals (a duplicate in qBittorrent, a
client that refuses or is stopped, no client, an indexer link that fails, an expired result), statistics and
history. **No screen was opened, on an emulator or on a phone**, and no real indexer or real download was
used. The checklist of what a person has to run is in
[the release checks](https://github.com/arr-client/arr-client/blob/main/docs/release-checks/prowlarr-screens-device-checklist.md#prowlarr-screens-device-checklist);
every box in it is empty. See [Supported versions](https://github.com/arr-client/arr-client/blob/main/docs/user/supported-versions.md).

Two things Prowlarr does that surprise: a grab whose indexer link fails makes Prowlarr pause that indexer for
about a minute, and a search of all indexers then finds nothing from it; and a search of all indexers leaves
out an indexer that fails without saying so.

Back to [Home](Home).
