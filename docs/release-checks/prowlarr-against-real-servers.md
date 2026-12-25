## Prowlarr against real servers

Verdict of round 1: **no crash, no data lost and no defect of the app on Prowlarr 3.1.0.5799 and 1.17.2.4511; one defect found in the version limit, fixed here.** On Prowlarr before 1.17 a grab that failed
answered 200 and a download client chosen by the app was ignored ([#539](https://github.com/arr-client/arr-client/issues/539)), so the app would have
reported a grab as accepted that Prowlarr had not made, and would have sent a download to a client the person did not choose.
The module's minimum is raised from 1.0 to **1.17.2.4511**, the earliest version seen to answer correctly. Prowlarr is **partly verified**: this
round ran the app's adapters, not a screen and not a device, and the "Not run" list below is long.

Date: 2026-12-09, from about 21:15 to 22:00 UTC (the container clock). **How it was run**: no emulator and no APK. The app's own code ran in
throwaway Dart tests (not committed): the app's real HTTP client (`InstanceHttpClient`, the `X-Api-Key` header) behind the module's allow-list
client, into the real `ProwlarrModule.probe`, `ProwlarrIndexerSearchAdapter` (`indexers`, `categories`, `search`, `grab`, `grabMany`,
`indexerStatistics`), `ProwlarrHistory`, `ProwlarrSetup`, `ProwlarrSystemAdapter` and the module's health provider. No request left the module's
allow-list. Code under test: main at **d9c0e326** for the first runs on 3.1.0.5799 and 1.0.1.2220 (connect, reads, search, grabs, client down),
and at **db2776c9** (the indexers board of #538 merged) for the rest. Behaviours seen by the app's adapters are called "the app" below; the
version bisection of the grab answers was done by plain requests, as the table says.

Servers, all throwaway containers of `lscr.io/linuxserver/prowlarr`:

- **3.1.0.5799** (`3.1.0.5799-ls170`), the tested version, with an application list that was empty (no Sonarr or Radarr was set up to sync
  to).
- **1.17.2.4511** (`1.17.2.4511-ls69`), the minimum, and for the version limit **1.0.1.2220**, **1.2.2.2699**, **1.11.4.4173**, **1.15.0.4361**,
  **1.19.0.4568**, **1.29.2.4915** and **2.7.0.5723**. No image of 1.0.0 to 1.0.0.x or between 1.15.0.4361 and 1.17.2.4511 was run.
- Four fake Torznab indexers made for this round (Python, on the host): one that answers 7 releases (a TV show, a film, an album, a book, and
  two with a download link that fails with 500 and 404) and 150 releases for one query, one that answers nothing, one that answers 503 to a search,
  and one that was turned off. They carry no real tracker and no real files.
- Download clients: three **stub** qBittorrent servers made for this round (accept, answer "Fails.", answer 500), and one real **qBittorrent
  5.3.1** (`5.3.1_v2.1.3-ls490`) with made-up one-kilobyte torrent files whose tracker does not resolve, used only for two accepted grabs and for the
  duplicate. No download was started and no data was moved. Prowlarr's priorities were set by hand so that "Prowlarr's own choice" was the accepting stub.
- The indexers, clients and one tag were added to the servers through Prowlarr's own API, not through the app, which cannot do it. Prowlarr
  settings were not changed by the app.

Containers, volumes, the stubs and the scratch files were removed afterwards.

### Results

"3.1" is Prowlarr 3.1.0.5799 and "1.17" is 1.17.2.4511. Each result was read back from the server's answer or from the stub's log of calls.

| Area | Check | Versions | Result |
|---|---|---|---|
| Connect | `probe`: the version it reports equals `system/status` | 3.1, 1.17 | Pass: 3.1.0.5799 and 1.17.2.4511 accepted, not newer than tested |
| Connect | A wrong API key; a closed port; a wrong sub-path (`/prowlarr`) | 3.1, 1.17 | Pass: `AuthFailed`, `Unreachable`, and `ProxyInterception` for the sub-path (Prowlarr answers any path with its HTML page) |
| Connect | 1.0.1.2220 with the new minimum | 1.0.1.2220 | Pass: `UnsupportedVersion` carrying 1.0.1.2220 |
| Indexers | The list with the state of each: one turned off, one backed off after failures, two on. The backed-off one showed its "until" and "last failure" times; `supportsPagination` was true on 3.1 and 1.17 and false on 1.0.1.2220 | 3.1, 1.17 | Pass |
| Indexers | A grab whose indexer link failed put that indexer into a back-off of about a minute, after which a search of all indexers answered nothing at all until the back-off passed | 3.1, 1.17 | Seen. The app shows "No results"; the Indexers tab shows the pause |
| Health | `health`: none at first; after the failed searches and grabs one `IndexerStatusCheck` warning (two issues on 1.17) | 3.1, 1.17 | Pass |
| Categories, applications, download clients, tags | 76 categories on 3.1; no application; four download clients with protocol, on and priority (the app reads no setting of them); one tag | 3.1, 1.17 | Pass. The application list and its health problems were empty, so a row with a problem was not seen |
| System | Status, 0 commands, 8 to 9 scheduled tasks, 5 updates, the log (pages and the `warn` level) | 3.1, 1.17 | Pass. Prowlarr itself writes `apikey=(removed)` into its log lines |
| Search | A text search of "alpha": 4 releases with indexer, protocol, size, age and seeders equal to the raw record | 3.1, 1.17 | Pass |
| Search | The kinds: TV, Movie, Audio and Book each answered the releases the fake indexer holds for that term | 3.1, 1.17 | Pass |
| Search | Choosing one indexer; choosing categories | 3.1, 1.17 | Pass for the indexer. The fake indexer ignores categories, so a category filter was sent but **not shown to narrow** anything |
| Search | An indexer that answers nothing | 3.1, 1.17 | Pass: an empty list. Slow: this took over 30 seconds on 3.1 |
| Search | Only an indexer that fails (503), or only the one that is turned off, selected | 3.1, 1.17 | Pass: `Validation` "Search failed due to all selected indexers being unavailable". With every indexer selected, the failing one is left out without a word |
| Search | A term that matches nothing; a blank term | 3.1, 1.17 | Pass: empty list; blank is refused before any request |
| Search | A search sent **without** `limit` | 1.0.1.2220, 1.17, 1.29.2 | Answers an empty list. The app always sends `limit=100`; 3.1 and 2.7 answer without it |
| Paging | A query with 150 releases: `limit=100&offset=0` gave 100 (first to last in order), `offset=100` gave the other 50, `offset=200` gave 0 | 3.1, 1.17 | Pass. With one indexer selected the same |
| Grab | Prowlarr's own client choice (no `downloadClientId`): accepted, the accepting stub counted one add | 3.1, 1.17 | Pass |
| Grab | A chosen client (the accepting stub): accepted, one add | 3.1, 1.17 | Pass |
| Grab | The real qBittorrent chosen: accepted; the same result again: **409** "Download client rejected release: QBittorrent rejected the torrent file due to a conflict", shown as "The download client rejected it: ..." | 3.1 | Pass. The duplicate is qBittorrent's conflict answer |
| Grab | A client that answers "Fails." (stub) | 3.1, 1.17 | **500** "Download client failed to add torrent": `ServerError`, one add call |
| Grab | A client that answers 500 (stub) and a client that is stopped | 3.1, 1.17 | **500** "Failed to connect to qBittorrent, check your settings." and "..., please check your settings.": `ServerError`, one call |
| Grab | An indexer link that fails with 500, and with 404 | 3.1, 1.17 | **409** "Getting release from indexer failed": worded "Prowlarr could not get the download from the indexer, so nothing was sent to a download client."; the stubs saw no call |
| Grab | No download client at all (all deleted) | 3.1 | **500** "Torrent Download client isn't configured yet": `ServerError` carrying the message |
| Grab | A result Prowlarr no longer holds (an unknown guid) | 3.1, 1.17 | **404** "Couldn't find requested release in cache, try searching again": `NotFound` |
| Grab | A client id that does not exist | 3.1, 1.17 | **500** "Sequence contains no matching element": `ServerError`. The app only offers ids it read |
| Grab | A grab is sent once: every refused grab above made one POST and the stubs counted one add call each; nothing was retried | 3.1, 1.17 | Pass |
| Bulk | Two good results: both reported; a good one and one with a failing link: only the good one reported, the other left out without a reason (the app says "not reported"); an empty list refused before any request | 3.1, 1.17 | Pass. The accepting stub counted five adds for the five results accepted in the round (one single, one with a chosen client, two in the first bulk, one in the second) |
| Statistics | `indexerstats` for a window of two days: queries, grabs, failed queries and failed grabs for each indexer, its grabs equal the grabbed events of the history (15 on 3.1, 10 on 1.17, of which 8 and 5 failed); the indexer turned off from the start had none on 3.1 | 3.1, 1.17 | Pass |
| History | The first page of 50 (75 and 102 events), grabbed only (10 and 15), queries, failures only (8 and 14), one indexer, page 2; the client name of a grab is read on 3.1 and empty on 1.17 | 3.1, 1.17 | Pass. A failed grab shows as a failed event |
| Secrets | The app's diagnostic log after four failed grabs and a wrong-key read held the status of each and no key, no host name and no address | 1.17 | Pass |
| Version limit | A grab of a failing link, an expired result, a refusing client and a missing client, with and without a chosen client, by plain requests | 1.0.1.2220, 1.2.2.2699, 1.11.4.4173, 1.15.0.4361, 1.17.2.4511, 1.19.0.4568, 1.29.2.4915, 2.7.0.5723 | **Defect before 1.17**: 1.0.1.2220 and 1.2.2.2699 answered **200** to every one, with nothing sent for a failing link or an expired result; 1.11.4.4173 and 1.15.0.4361 answered 409 and 404 correctly but **ignored the chosen client** (200, sent to the client by priority); 1.17.2.4511 and later answer correctly. Fixed here by the minimum ([#539](https://github.com/arr-client/arr-client/issues/539)) |

Defects of this round, ranked (data loss, wrong data, crash, missing feature, cosmetic): **one, fixed here.** Prowlarr before 1.17 misreported a
grab and ignored the chosen client; with the app's minimum at 1.0 that would have shown a grab as accepted that was not made. Behaviours of the
servers that the release notes say:

1. **A failed grab backs the indexer off**: for about a minute a search of all indexers answers nothing.
2. **A search with every indexer chosen leaves a failing indexer out without a word**; one chosen alone is refused as unavailable.
3. **A grab with a chosen client that is down, refuses or is not configured is a 500**, and the app does not say which; it says what may be at
   fault.

### Not run in round 1

- **Every screen, the release build and any device**: this round ran adapters, not widgets. Nothing was looked at: not the Prowlarr page and its
  (the Home tile no longer applies, discovery-first slice 6), the Indexers board, the Search, History, Statistics and Setup screens, the grab confirmations, the batch bar, nothing at 200% or 300% text,
  in the dark theme or with TalkBack.
- **An application that syncs**: no Sonarr, Radarr, Lidarr or Readarr was set up in Prowlarr, so the Applications list was empty and a row with a
  health problem or a tag was not read.
- **Versions**: Prowlarr 1.0.0, 1.16.x to 1.17.1, 2.0 to 2.6 and 2.7.1 and later, 3.0 and 3.1.1 and later (none exist as images here, or none was run); and Usenet
  (SABnzbd, NZBGet) clients and indexers.
- **Real services**: a real indexer, a real tracker, a real download, a private tracker with a grab limit.
- **Search**: a category filter that narrows (the fake indexer ignores categories); a search by an id; indexer flags such as Freeleech; an indexer
  that answers 429 or a rate limit; a search that takes the full two minutes.
- **Connect and failures**: HTTPS, a self-signed or changed certificate, basic authentication, a reverse proxy, a slow or cut answer, a restart, a locked
  database.
- **Notifications and the background checks**: the notification engine was not run; only the health read that feeds it.
- **Kept data**: the saved list of the Indexers board (schema 6) was tested only by the unit tests; the upgrade from v0.6.0-beta.1 was not run on a device.
- **Scale and platform**: hundreds of indexers, other time zones, a physical phone, other Android versions, the arm64 APK.
- **What the app does not offer**: any setting of Prowlarr, turning an indexer on or off, testing one and syncing applications is done on the
  server, and was done by hand for this round.

What only a person or a device can check (a physical phone, TalkBack, real indexers, the release-key update path) is, as for the other services, not
claimed by anything in this section ([the list](sonarr-against-real-servers-t082.md#sonarr-what-is-left-for-the-owner)).
