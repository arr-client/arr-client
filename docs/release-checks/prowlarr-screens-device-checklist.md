## Prowlarr screens: device checklist

**Nobody has run this list.** Every box is unchecked and no result is recorded. The Prowlarr screens were tested at widget level over recorded
fixtures and with fakes. No screen of Prowlarr was opened on an emulator in the round above. What Prowlarr offers and what is missing is in
[prowlarr-parity.md](../product/prowlarr-parity.md).

How to run it: a release build of the commit that is tagged, a Prowlarr 3.1.0.5799 (and one of 1.17.2.4511 for the refusal in the last steps) with
several indexers of mixed state (one turned on and answering, one turned on that fails, one turned off, one private and one public if you have them),
an application or two that Prowlarr syncs to (one with a tag), at least two download clients of the protocol you grab, with one that you can stop, and a
tag. Grab only to a client and an indexer you can lose a download on. The words for **Light, dark and true black**, **TalkBack** and **200%** are those of
the Sonarr checklist above; **300%** is the largest text setting of the phone, with every label whole and nothing cut or overlapped. State must always be a
word and an icon as well as a colour. Write the date, device, Android version, server version and the commit beside a box when you tick it; leave the
box empty if you did not run the step.

Do not read a box here as a result. A step that fails is a new issue, not an edit of this list. Run every step that grabs on a client you can lose a
download on.

### Prowlarr: what is left to run

All 32 steps below are unchecked. The order that covers the most with the fewest steps is:

1. **Prowlarr page and tile**, **Indexers board**, **Summary, sort and find**.
2. **Search**, **Kinds and filters**, **Result facts**, **Filter the found results**, **Seeder badges**, **Kind tiles and chips**, **Next 100**, **Empty and failing**.
3. **Grab one**, **Grab with a chosen client**, **Refused grabs**, **Grab again**, **Grab several**, **An expired result**.
4. **Statistics**, **History**, **History by day**, **Setup**, **Status**.
5. **A server that is down**, **An old Prowlarr**, **Update over v0.6.0-beta.1**, **Notifications**.
6. **TalkBack** and **300%** on every step that names them, once, on the phone.

The steps that only a real server can answer are **Grab one** to **An expired result**, **Refused grabs**, **Next 100**, **History**, **Statistics**,
**A server that is down** and **An old Prowlarr**.

### Prowlarr page and indexers

- [ ] **Prowlarr tile on Home.** No longer applies (discovery-first slice 6): Home has no tiles and shows no counts; the counts are on the page. Was: expect the counts of indexers turned on, paused and turned off, in words, an icon and a colour each, and health.
  Nothing is sent when Home opens beyond reads. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Prowlarr page.** The same counts, **The last 24 hours** (queries and grabs), health messages and the shortcuts to Indexer search and
  Statistics, and Status. A part that fails says so and offers **Retry**. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Indexers board.** Each indexer as a coloured row (green turned on, orange paused after failures with the time, grey turned off), each state
  an icon and a word, with Torrent or Usenet, Public, Semi-private or Private, priority, what it serves and tags. No address, key or setting is
  shown. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Summary, sort and find.** Tap All, Turned on, Paused and Turned off; sort by Name, Priority and State; type part of a name with a capital
  or an accent. The sort and state are kept after leaving; the typed name is not. TalkBack: [ ]. 200%: [ ].
- [ ] **An indexer's figures and Search this indexer.** Each row shows **Last 30 days** with Queries, Grabs, Failed and Average response; an
  indexer with failures or a slow average shows it in the warning colour with the word; one that was not asked says **No activity in this
  period**. With Prowlarr's statistics failing, the rows still list under one warning with **Read the figures again**. **Search this indexer**
  opens Search with only that indexer in Filters and sends nothing until Search is pressed. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **A paused indexer.** Make an indexer fail (stop its address), search, and reopen the board: it reads Paused with a time, not Turned on.
  After the time it reads Turned on again. TalkBack: [ ].
- [ ] **The list when Prowlarr cannot be read.** Stop Prowlarr, open the Indexers tab: the last list shows with how old it is and why. TalkBack: [ ].

### Search

- [ ] **Search.** Type a term and search. Expect nothing to be sent until you press search, the count, and each result with its indexer, size, age and
  peers. A blank term is refused. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Kinds and filters.** Open **Filters**: choose Text, Movie, TV, Audio and Book, indexers and categories. Changing them does not search; the
  notice says the results are from the earlier search and **Search again** repeats it. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Result facts.** Categories, number of files, how often grabbed, the day published and flags (Freeleech) where the indexer sent them; a fact it
  did not send is left out. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ].
- [ ] **Filter the found results.** Open **Filter and select** under the count (closed to start with). The words box and the protocol chips; the count says how many are shown; nothing is requested. TalkBack: [ ].
- [ ] **Seeder badges and Hide dead (#726).** Search a torrent indexer that sends seeders: each torrent row is tinted and edged and says No seeders (0, red, error icon), Few seeders (1 to 4, orange, warning icon) or Well seeded (5 and over, green, check icon) above its title; a Usenet result has no badge. The bands are written once, in a sentence behind the button **What the seeder badges mean** inside **Filter and select**: closed to start with, open after a tap, and TalkBack says whether it is open and reads the sentence. At 300% the first result is on screen while **Filter and select** is closed. Open **Filter and select**: **Hide dead** hides the No seeders results and says how many; nothing is requested. Grab a No seeders result: the confirmation adds "Nobody is seeding this result. Prowlarr will accept it but the download may never start." and the grab still goes through; a batch holding one says so. Themes: [ ], [ ], [ ]. TalkBack: [ ] (the row starts with the kind, then the swarm word). 200%: [ ]. 300%: [ ] (the badge wraps).
- [ ] **Kind tiles and chips (#798).** Search a term that several indexers answer with movies, TV, music and books together. Expect each result to start with an outlined tile with an icon and a word (Movies, TV, Audio, Books or Other), grey like the page and never red, purple, green or orange, and a result with no category to have no tile. Open **Filter and select**: inside it expect **All kinds** and one chip per kind found, each with its count ("Movies 12"), and a line saying the counts are of the results found and the indexers are not asked; nothing is requested when you tap a chip. Choose **Books**: only books stay, and "N of M results shown" says how many. Add **Torrent**, **Hide dead** and a word: they combine. Choose a kind and a word that match nothing: the page says which kind and **Show all results** brings everything back. In select mode tick a result, choose another kind: a line says how many selected results are hidden and the grab holds only the shown ones. Themes: [ ], [ ], [ ]. TalkBack reads the kind once at the start of a row, and each chip with its count and whether it is chosen: [ ]. 200%: [ ]. 300%: [ ] (the chips wrap and no word is cut).
- [ ] **Next 100.** Search for something an indexer answers with 100 or more results. Expect the notice that the list may be cut off and **Show the
  next 100** once per press; where the indexer cannot send more, no button. TalkBack: [ ]. 200%: [ ].
- [ ] **Empty and failing.** A term nothing matches ("No results", with the note that a failing indexer is left out); choose only the indexer that
  fails or is turned off and expect the refusal that it may be unavailable. TalkBack: [ ].

### Grabs

- [ ] **Grab one.** Press Grab. Expect the confirmation naming the result and its indexer and that it is sent once, the list of download clients
  with Prowlarr's own choice first, and the answer worded as accepted by Prowlarr and not as a download started. Check in the download client that it
  arrived. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Grab with a chosen client.** Choose another client than the default. Expect the answer to name it, and the download in that client. A client of
  another protocol or one turned off is not offered. TalkBack: [ ].
- [ ] **Refused grabs.** Grab (a) a result the client already holds, (b) with the download client stopped, (c) a result whose indexer link fails.
  Expect (a) "The download client rejected it" with its reason, (b) that Prowlarr failed to hand it over and the client may be unreachable,
  (c) that Prowlarr could not get the download so nothing was sent. None says "try another" and each sends once. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Grab again.** After an outcome the app could not tell (cut the connection while it sends), the confirmation asks **Grab this result again?**
  and says to check the download client first. A result sent or accepted cannot be grabbed twice. TalkBack: [ ].
- [ ] **Grab several.** Open **Filter and select**, then **Select results to grab several**: at most 10, **Select all shown**, **Select none**; the bar with the count; the confirmation
  with the titles; the answer listing Accepted, Not reported, Outcome unknown and Not sent. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **An expired result.** Leave the results for a long while (Prowlarr keeps them a short time) and grab one: expect "search again". A result being
  replaced cannot be grabbed. TalkBack: [ ].

### Statistics, history, setup, status

- [ ] **Statistics.** 7, 30 and 90 days; the totals, the indexers worth a look (Failing often, Slow, each with colour, icon and words), the charts, and
  **Show as table**. Tap a figure to open the Indexers tab for that indexer. With no figures the screen says so. **Queries and grabs by app** (#727): each app
  by name without its version, queries and grabs in words, the ten biggest in the chart and all in the table; with no app the screen says "No app asked in this
  period"; no host or address shows. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **History.** Newest first; the kind chips, **Failures only**, **Indexers**, **Show older**; a row's kind, indexer, query, release, results,
  client, time and Succeeded or Failed in words. **History of this indexer** from an indexer. **Asked by** the app, the kind of search and **Took** the time
  (#727); a time of 2 seconds or more says **Slow** with a warning icon; the **Asked by** chips filter the loaded rows and say "N of M loaded". Themes: [ ], [ ], [ ].
  TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **History by day (#732).** A heading for each day, **Today** and **Yesterday** with the date (or the date alone with relative dates off), above rows that
  show the time only. The heading says how many events of that day are loaded ("14 events loaded so far" while **Show older** is there, "14 events" when
  every event is loaded) and, where some failed, "2 failed" with an icon. Tap **Show older**: the counts grow and no heading repeats at the seam. Choose a
  kind, **Failures only** or an **Asked by** app: the counts follow the rows left. Swipe by headings with TalkBack: each heading is read whole, with its
  counts, and is not a button; a row is read with the full date. Near midnight: an event just after and one just before sit under different headings.
  Themes: [ ], [ ], [ ]. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Setup.** Applications (kind, sync level, on, tags, a problem in orange or red), Download clients (protocol, on, priority) and Tags (what uses
  each). No key, password or address shows. A section that fails offers a retry and the rest stays. TalkBack: [ ]. 200%: [ ]. 300%: [ ].
- [ ] **Status.** From the Prowlarr page: version, database, health, scheduled tasks, updates and events with a level filter. No root folders and no disk
  space. Log lines with a key or an address show [redacted]. TalkBack: [ ]. 200%: [ ].

### Connection, upgrade, notifications

- [ ] **A server that is down.** Stop Prowlarr: the page and each tab keep the last data with its age and offer **Retry**; the app does not
  freeze. Start it and expect it to read again by itself. TalkBack: [ ].
- [ ] **An old Prowlarr.** Add a Prowlarr older than 1.17.2.4511 (for example 1.15): expect the test to refuse it as too old, with its version, and
  no search or grab offered. TalkBack: [ ].
- [ ] **A wrong key and a wrong address.** The messages for a rejected key, a closed port and a sub-path with no Prowlarr. TalkBack: [ ].
- [ ] **Update over v0.6.0-beta.1.** Install this build over v0.6.0-beta.1 with your services in it: they, their sign-ins and accepted certificates are
  kept. The local database moves to schema 6, so a **downgrade** to an older build cannot open it; do not try it on data you need.
- [ ] **Notifications.** A Prowlarr health problem (an indexer that fails) notifies once. Notifications need a physical phone.
- [ ] **Light, dark and true black, and 300%.** The Search, Indexers, History and Setup tabs and the Prowlarr page in each theme and at the largest text
  size: nothing cut, overlapped or unreadable. TalkBack reads every control's name and state. Themes: [ ], [ ], [ ]. TalkBack: [ ]. 300%: [ ].
  Widget tests (#661) already check Search, its filter sheet, the Indexers tab and one indexer's page at 320 dp and 300% in the three themes; History and Setup are not covered by them.
