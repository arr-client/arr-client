## Readarr and Bookshelf against real servers

Verdict of round 1: **no crash and no defect of the app found, and no data loss caused by the app.** Every
request the app makes behaved as the adapters expect on Readarr 0.4.18.2805 and on Bookshelf 0.4.21.182,
and the places where the servers delete or move files are the ones the app already refuses or warns about.
What the round did find is about the servers, and it shapes what the release says: Bookshelf's name search
failed in this round for every term tried, so adding a title there worked only by id; a manual import
deletes every file the book already had, on both servers; and the server's own rename moves files out of
their book folder while "Rename books" is off. Readarr and Bookshelf are **partly verified**: this round ran
the adapters, not a screen and not a device, and the "Not run" list below is long.

Date: 2026-12-09, from about 07:30 to 08:30 UTC (the container clock). **How it was run**: no emulator and
no APK. The app's own code ran in throwaway Dart tests (not committed): the app's real HTTP client
(`InstanceHttpClient`, the `X-Api-Key` header) behind the module's allow-list client, into the real
`ReadarrModule.probe`, `ReadarrLibraryAdapter` and its shelf (reads, edit, bulk edit, delete, `deleteFile`),
`ReadarrLookupAdapter`, `ReadarrCommandAdapter`, `ReadarrReleaseAdapter`, `ReadarrQueueAdapter` (manual
import included), `ReadarrHistoryAdapter`, `ReadarrCalendarAdapter`, `ReadarrWantedAdapter`,
`ReadarrSystemAdapter`, `ReadarrUnmapped`, `ReadarrFiles` (rename and retag) and `ReadarrBookEditor`
(quality and edition). No request left the module's allow-list. Every result below was read back from the
server by a separate plain request (not from the adapter's own answer), and the files on disk were counted,
sized and hashed inside the containers before and after each phase, unless it says otherwise. Code under
test: main at **4a7d1ca3** (the commit of #511, which added the author and book pages; the adapters of those
pages ran, the pages did not).

Servers, all throwaway containers:

- **Readarr** is **0.4.18.2805** (`lscr.io/linuxserver/readarr:develop-0.4.18.2805-ls157`), the last Readarr
  release. Its stock metadata address (`api.bookinfo.club`) does not resolve, so its hidden Development
  setting was pointed at `https://api.bookinfo.pro` (what the rreading-glasses project says to do). That is
  the **metadata source of every Readarr result below**: real Goodreads-based authors and books (Mary
  Shelley, Frank Herbert, Jane Austen).
- **Bookshelf** is **0.4.21.182** (`ghcr.io/pennydreadful/bookshelf:softcover-v0.4.21.182`), the version
  the app was tested with, left at its default metadata source (also `api.bookinfo.pro`). Its status reads
  `appName` Readarr and `packageAuthor` pennydreadful.
- One qBittorrent **4.4.5** for both (one category for each server) and nginx as a fake Torznab indexer and
  host of made-up `.torrent` files. The indexer returns the same four releases for every query.
- Files were generated: small EPUBs and MP3s with ID3 tags. Real servers added the root folder, the
  download client and the indexer (done through the servers' own API, not through the app, which cannot do
  it).

Containers, volumes, the network and the qBittorrent image were removed afterwards, and so were the scratch
files.

### Results

Every action below was read back from the server unless it says otherwise. "Both" is Readarr 0.4.18.2805
and Bookshelf 0.4.21.182.

| Area | Check | Versions | Result |
|---|---|---|---|
| Connect | `probe`: the version it reports equals `system/status` | Both | Pass: 0.4.18.2805 and 0.4.21.182 accepted (minimum 0.4, tested 0.4.21.182) |
| Connect | A wrong API key; a closed port; the address of qBittorrent; a wrong sub-path | Readarr | Pass: `AuthFailed`, `Unreachable`, `AuthFailed` (not "Not a Readarr server"), `ProxyInterception` (the HTML page). Bookshelf: its status was read, its failure classes were not repeated |
| Search | Name search of "mary shelley" (4 authors, 4 books) and "dune" (2 authors, 5 books); `work:<id>` finds the author and the book; `author:<id>` finds the author and 160 books | Readarr | Pass, with the metadata source above |
| Search | Name search of "mary shelley", "dune" and an ISBN | Bookshelf | **Failed for every term**: `ServerError`, shown with the hint that the metadata source may be the cause. The server's log: a 403 from its Goodreads call, and "Invalid response received from Goodreads". `author:<id>` and `work:<id>` worked. No 429 or 503 was seen in this round; what the earlier note recorded as 429/503 was not reproduced |
| Search | The metadata source made unreachable, and the stock address (does not resolve) | Readarr | Name search is an empty answer, and the app says the source may be the cause; `work:<id>` and an add of a new author are a `ServerError` with the same hint; with the source restored, the search worked again |
| Search | The same, source unreachable | Bookshelf | Name search, `work:<id>` and the add: `ServerError` with the hint |
| Search | `author:<id>` for an author the library already holds | Readarr | Server behaviour: 500 "Sequence contains no matching element" (its search controller); the app shows the metadata hint, which is not the cause. Bookshelf answers it |
| Add | The add options: quality profiles (eBook, Spoken), metadata profiles (Standard, None), root folder, tags; the seven monitor options and the three "monitor new books" options | Both | Pass |
| Add | Add the author Mary Shelley with monitor none: not monitored, the folder under the root folder, profiles 1 and 1, new books "all", 27 books of which 0 monitored | Both | Pass |
| Add | The same candidate added a second time | Both | Pass: `Conflict` |
| Add | Add the book "Dune" of an author not in the library with "Only this book": the author Frank Herbert and 44 books were created, only Dune monitored | Both | Pass |
| Library | The author list, the shelf of 71 books, one author, its books (title, monitored, profile, path, size equal the raw record), the cached list, the book states (Unmonitored, Missing, Downloaded) | Both | Pass |
| Library | The files of a book read as EPUB and MP3 with their size | Both | Pass |
| Commands | "Rescan files" (the `RescanFolders` command): accepted, completed; `Frank Herbert - Dune.epub` was matched, `Frankenstein - Mary Shelley.epub` and untagged files with other names stayed unmatched | Both | Pass. Readarr matches untagged files by file name only in the form "Author - Title" |
| Commands | Search for an author and for a book, "Update all", RSS sync, "Search all missing": started, running, completed | Both | Pass |
| Monitor | The author switch and the book switch: only that field changed | Both | Pass |
| Monitor | The seven monitor options on an author with 27 books and no files: All 27, None 0, First 1, Latest 1, Existing 0, Missing 27, Future 0 | Both | Pass, identical |
| Edit | Quality profile, tags and "monitor new books" (none, new, all): only those fields differ, changed back | Both | Pass |
| Bulk | The author editor for two authors (monitored, profile, tag added and removed) and bulk monitoring of books: only the fields sent moved | Both | Pass |
| Rename | "Preview rename" and the bulk rename while "Rename books" is off | Both | Pass: `RenamingRefused`, nothing sent. The server's own preview, called by hand with renaming off, would take the EPUB out of its book folder into the author folder |
| Search | Interactive search of a book: 4 releases from the fake indexer; guid, indexer, title, size, quality, seeders and every rejection equal `GET release`; the rejections included "Unknown Author" | Both | Pass |
| Search | Grab of a release the server does not allow (download-allowed false) | Both | Pass: the app lets it through, the server accepted it, qBittorrent holds it in the instance's category |
| Queue | The queue: title, download id, book, author, quality, size, client, protocol equal the raw entry. A stalled entry reads warning, downloading, "The download is stalled with no connections". A completed entry the server could not match reads import blocked and needs a manual import ("Couldn't find similar book" on Readarr) | Both | Pass |
| Queue | Remove one entry with the client's copy kept and no block; remove one with the torrent removed and the release blocked; two entries that share one download id vanish together, so removing the second is `NotFound` | Both | Pass |
| History | The first page, the history of a book and of an author, `eventsSince`, `importsSince`, the event filters: counts, titles and book equal the raw events | Both | Pass |
| History | "Mark as failed" on a grabbed event: a `downloadFailed` event and a blocklist entry ("Manually marked as failed", torrent) | Both | Pass. The server left the queue entry and the torrent in qBittorrent; removing them takes the queue's own action |
| Blocklist | The list, the protocol filter (torrent 1, usenet 0), removing one entry | Both | Pass |
| Manual import | The candidates of the import-failed entry equal `manualimport?downloadId=`; before an author and a book are chosen the file has no match; the 9 qualities; reprocess | Both | Pass. On Readarr the reprocess rejection read "Book match is not close enough: 52.1 % vs 80 %" and the app still offers the import. On Bookshelf: "Has the same filesize as existing file", or "Not an upgrade for existing book file(s)" |
| Manual import | The import ("Manually imported 1 files"): the file was **copied** (the download stays) into the **author folder**, under the download's own name (no rename), not into a book folder | Both | Pass |
| Manual import | **Data safety: importing a file into a book that already has files deleted every file the book had**: on Readarr the EPUB and the retagged MP3, on Bookshelf both MP3s, of the same book. The history shows `bookFileDeleted`; no recycle bin was on | Both | The app's warning names exactly this; this round confirms it on both servers. The import also changed the book's monitored edition and title to the edition chosen from the reprocess answer (the behaviour #483 documents) |
| Wanted | Missing and Cutoff unmet, the four sort keys (release date, title, author, last search) in both directions, monitored and unmonitored: 32 lists, each in the order and with the count the server gives | Both | Pass. "Monitor selected" off and on works |
| Calendar | October to November 2025 with unmonitored shown (2 events) and without (0): equal to `calendar`; the window "next 30 days" held no book, so Home's "Coming up" was not exercised | Both | Pass |
| Home | Recently added and Downloaded today | Both | Pass |
| System | Health (no issue), disk space, root folders, status, scheduled tasks, 5 updates, events | Both | Pass |
| Import lists | The reader read three lists made through the server's API: Goodreads List (a Goodreads source), LazyLibrarian (another source) and, on Bookshelf only, Hardcover; each with its source, whether it adds by itself, what it monitors, whether it searches, profiles and folder. Nothing was synced | Both | Pass for the reader. A list that imports was not run |
| Unmatched files | The list of unmatched files equals `bookfile?unmapped=true`; matching `Frankenstein - Mary Shelley.epub` to a book imported it **in place** (no file moved, and the book's other file stayed linked); deleting one unmatched file removed only that file, and a second delete is `NotFound` | Both | Pass |
| Unmatched files | "Add missing authors" (a rescan with new authors): accepted and completed, but **added no author** for untagged EPUBs, even in a folder named after the author; nothing moved | Both | Seen. The scan check reported no refusal and tag scrubbing off |
| Unmatched files | A root folder that is a Calibre library | Neither | **Not run**: no Calibre library was available, and marking the root folder as one through the API did not take effect. On a normal root folder the scan check read "not refused", "Add missing authors" and a retag were sent |
| Retag | The preview lists Title, Date, Original Release Date, Label, Image Size and Track Count; the run rewrote the MP3 (16 809 bytes to 109 001 on Readarr, to 840 871 on Bookshelf, which put an embedded cover in it); "write tags" was off for existing files and tag scrubbing off | Both | Pass. After a retag the preview of that file still lists differences; it never reads empty |
| Rename | With "Rename books" switched on by hand on the server: the preview lists the files; running it on one EPUB renamed it inside its folder; running it on MP3s moved them into a new book folder | Both | Pass. On Bookshelf the preview gave several files the **same new name** ("... - Frankenstein (1).epub"); running it on all of them moved only the MP3s and **skipped the colliding EPUBs** (nothing overwritten, nothing lost) |
| Quality | The 9 qualities are listed; a file's quality changed from EPUB to MOBI and back | Both | Pass: only the record changed, nothing on disk |
| Edition | "Change edition": the effect the app names (Readarr keeps the files, Bookshelf moves them) was accepted by both; the files and their paths were unchanged | Both | Pass for the request. The link of a file to its edition is not in the file record, so it was **not read back** |
| Delete | A book file: gone from the server and from disk, the other files stayed; the same file again is `NotFound` | Both | Pass |
| Delete | A book with the files kept and the exclusion on: the book is gone, the exclusion exists, the file stays on disk | Both | Pass |
| Delete | An author with the files kept and no exclusion: the author is gone and the files stay; again is `NotFound` | Both | Pass |

Not a finding, but seen: the Readarr queue kept the manually imported entry until its next refresh, and
the server makes no queue entry for a download it already imported under the same download id, so a second
grab of the same release shows nothing in the queue.

Defects of this round, ranked (data loss, wrong data, crash, missing feature, cosmetic): **none of the app.**
Behaviours of the servers that the release notes say, in order of what they could cost:

1. **Data loss (server behaviour, the app warns)**: a manual import into a book that has files deletes
   those files.
2. **Files move (server behaviour, the app refuses)**: the server's rename with "Rename books" off takes
   files out of their book folder; Bookshelf's rename may give two files one name and skips one.
3. **A retag rewrites files** (and may embed a cover), and with tag scrubbing on erases other tags.
4. **No name search on Bookshelf in this round** and no way to tell on stock Readarr whether an empty
   answer means "nothing found" or "no metadata source".

### Not run in round 1

- **Every screen, the release build and any device**: this round ran adapters, not widgets. Nothing was
  looked at, and nothing at 200% text, in the dark theme or with TalkBack. That includes the screens added
  by #482 (the author and book pages, the series order of an author's books).
- **A Calibre library**: the refusal of a retag, of "Add missing authors" and of a rename in a Calibre root
  folder is in the tests against fakes; no Calibre library was on a server.
- **Tagged files**: files with tags that Readarr could match by themselves, "Add missing authors" that adds
  an author, and any file placed in a book folder by the server.
- **Versions**: Readarr 0.4.0 to 0.4.17, 0.4.19 to 0.4.20 on Bookshelf, Bookshelf's `hardcover` image, and
  any other metadata source than `api.bookinfo.pro`.
- **A metadata source that rate limits** (429) or is out (503): the servers' answers in this round were a
  403 behind a Goodreads call on Bookshelf and, with the source unreachable, a connection failure; both
  reach the app as a server error with the hint.
- **Connect and failures** of Bookshelf (a wrong key, a closed port), HTTPS, a self-signed or changed
  certificate, basic authentication, a slow or cut answer, a restart, a locked database.
- **Queue and download**: a download that transfers (the torrents had no source), a failed entry, a download
  client that is down, a recycle bin, rename on import.
- **Import lists**: a list that syncs and adds books; the exclusion of a list's book.
- **Calendar and Home**: a book with a release date to come ("Coming up" on Home).
- **Notifications and the background checks**: the notification engine was not run; only the adapters that
  feed it (`history/since`, health, queue) were.
- **Scale and platform**: libraries of 500 and 1500 authors, other time zones, a physical phone, other
  Android versions, the arm64 APK.
- **Real services**: a real indexer, and a real download of a book.
- **What the app does not offer**: any setting of the server (the metadata source, naming, tag writing,
  the Calibre connection) is changed on the server, and was changed by hand for this round where it says so.

What only a person or a device can check (a physical phone, TalkBack, real indexers, the release-key update
path) is, as for Sonarr and Radarr, not claimed by anything in this section
([the list](sonarr-against-real-servers-t082.md#sonarr-what-is-left-for-the-owner)).
