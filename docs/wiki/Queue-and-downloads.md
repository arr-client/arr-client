# The queue and downloads

**Activity** shows the **Queue** of every service that has one, with **History** beside it (see
[History and blocklist](History-and-blocklist)). Home no longer lists downloads; a title's
detail screen shows its queue entries. The page of a movie, series, episode, artist, album, author or book shows the same figures in an **In the queue** card with **Open in queue**, whether or not a qBittorrent is in the profile; if the queue cannot be read the card says so and offers **Retry**.

## The queue

Each entry shows its state (queued, downloading, paused, delayed, downloaded, warning, failed, and
whether it waits to import or is blocked) and its progress. If a qBittorrent service is in the same
profile, the app also shows its live progress and state for a matching download. qBittorrent is only
read; nothing is changed in it. Its own list of torrents is on its service page (see [Torrents](Torrents)). Open an entry to see the reasons the server gives.

On Home, the tile of Sonarr, Radarr, Lidarr and Readarr splits its queue: how many entries are downloading (purple), how many need attention (red with an error icon when one has failed, otherwise orange with a warning icon) and how many are waiting (queued, paused, delayed or waiting to be imported). A count of zero is left out, and a failed or stuck entry is not counted as downloading, and that includes an entry that failed or whose download client is unavailable but that is already importing: it needs attention, as it does on the Activity tab. The attention count is the one on the Activity tab; entries you marked as seen are left out and the tile says how many. Tap the attention count to open the queue with the Warning filter on. That filter covers every service, so the queue can show more rows than the tile's number.

The Active downloads section on Home and the Activity queue both start with one line: how many entries are downloading (purple, downloading icon), then, when a qBittorrent in the profile reports them, the speed of those torrents added up ("in all") and "first done in about" the shortest time left. Entries that share one download are counted once in the speed. A figure the app cannot know is left out, never shown as zero: with no qBittorrent in the profile, or when it cannot be read, the line has the count only, and when the torrents report no speed at all the speed is left out. On Home, qBittorrent is read only while at least one entry is downloading. Entries that are stuck or failed are counted apart ("N need attention", red with an error icon when one has failed, otherwise orange with a warning icon). The rows on Home show the same qBittorrent lines as the Activity queue, and when qBittorrent cannot be read they keep the server's figures and say so, with Retry. Only reads are made.

A Radarr entry shows the movie with its year and its poster, with the release name under it; the details also give the indexer, the languages and the custom format score. A download Radarr has not matched to a movie shows the release name and no poster.

A Lidarr entry shows the artist and album with the album cover, with the release name under it; the details also give the indexer and the custom format score. A download Lidarr has not matched to an artist shows the release name and no cover.

A Readarr entry shows the author and book with the book cover, with the release name under it; the details also give the author, the indexer and the custom format score. A download Readarr has not matched to a book shows the release name and no cover.

- **Grab now** takes a delayed release at once.
- **Remove**, for one entry or a selection, asks first. You choose whether the download and its files
  are also removed from the download client, whether the release is blocklisted, and whether the
  server searches for a replacement. Entries that share one download are removed together, and the
  dialog says so.
- An action that changes something is never sent twice by itself. If the connection breaks, the app
  says the outcome is unknown: check the queue or history before you try again.

## Manual import

When a download waits for a manual import, open its entry and press **Import files**. This is
offered for Radarr, Sonarr, Lidarr and Readarr; for other services it points you to their web
interface. Choose the movie, series and episodes, or the artist, album and tracks, or the author and
book, for each file, and the quality and languages where the service has them. The server checks
each correction, and the app shows what it rejected. Then confirm.

**Read the warning before you confirm.** An import deletes files:

- Radarr and Sonarr delete the file that the chosen movie or episode already has, with its subtitles
  and other extra files, for good unless the server has a recycle bin. A file that holds several
  episodes goes whole.
- Lidarr deletes the file each chosen track already has, with its lyrics and other extra files, for
  good unless the server has a recycle bin.
- Readarr deletes every file the chosen book already has, of any format or edition, with their extra
  files, for good unless the server has a recycle bin. In a Calibre library the book's formats are
  removed from Calibre.
- The server may remove the whole download, files you did not choose included, and may delete the
  download folder past the recycle bin. The dialog counts the files you did not choose.

After the import is sent, the app reports what the server says. If it cannot tell whether the import
arrived, check the history before you import again.

## Sort and filter the queue (Sonarr)

With a Sonarr in the profile, the queue has a **Sort** button and a **Filters** button. Sort by
added, progress, time left, title, size or series, either way; the order is kept for the profile.
Filters are by status (downloading, paused, queued, waiting to import, failed, warning), protocol,
quality, language and series, and they apply together. The Filters button says how many kinds are in
use. **Include unknown series items** hides the downloads Sonarr cannot match to a series when off.
Filters are not kept when you leave the app.

A Sonarr row also shows the protocol, indexer and languages, and when the entry was added and when
it is expected to finish. The entry page adds the series, custom format score, size and the output
path.

Nothing in the app pushes you to look at a stuck download: the **Activity** entry of the navigation
has no badge and Home shows no count. When some downloads need a look, the first chip above the
queue list says **Needs a look: N**, with the number as plain text. Tap it to list only those
downloads (the **Warning** filter, the same set the number counts); tap it again to see the whole
queue. The chip is there only when something needs a look or was marked as seen. An entry needs
attention when the import is blocked, the download failed or is failing, a finished download waiting
to be imported has a warning or an error, or the download is still going but it will not finish well:
your download client reports it with a warning and a message (for example a stalled torrent with no
connections), the download failed, the download client could not be reached, or Sonarr warns that it
cannot import it (for example it cannot read the episode from the title). Such a row is orange, with a
warning icon and the word Warning (a failed download is red, with the word Error), the same words are
on its page, and the message is there too. A release held back as a fallback is not counted. A healthy
download is purple and is not counted. The chip is also spoken: for example "Needs a look, 2
downloads". The count is as fresh as the last time the queue was read. A service whose last read
failed is left out of the count
([#336](https://github.com/arr-client/arr-client/issues/336)). Everything that is wrong with a
service, including these downloads, is also listed on the **Service health** page in Settings.

While the **Needs a look** chip is on, a quiet row at the top of the list offers **Mark these as
seen**, which asks first and then leaves the entries that need a look out of the count. Sonarr and
Radarr have no such thing, so it is kept on your device only: nothing is sent to a server and the
entries stay in the queue with their warning or error. After it the row offers **Show N seen
again**. A new entry that needs a look, or a marked entry whose state changes (a warning that turns
into an error, say), counts again, and so does one that left the queue and came back. **Show N seen
again** counts the marked entries again. The marks are kept for each profile.

Next: [History and blocklist](History-and-blocklist).
