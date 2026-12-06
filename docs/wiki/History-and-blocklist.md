# History and blocklist

## History

**Activity**, **History** lists what the services did: grabbed, imported, download failed, file
renamed, file deleted. An entry shows details such as the indexer, download client, release group
and the server's message. A title's detail screen has its own history. Older events load on request.

**Sonarr and Radarr history** can be filtered. Chips above the list choose one kind of event: All,
Grabbed, Imported, Download failed, File deleted, File renamed or Download ignored, each with its icon
and its word. **Filters** opens a sheet with quality and language, and for Sonarr series. Choices of
one kind add up, and the kinds apply together. A change of filter starts again from the newest
event. Services that cannot filter are hidden while a filter is in use, and so is Radarr while a
Sonarr series is chosen. Neither server can filter by date, so there is no date range. Tap an event
to see its details: series or movie, episode, release, date, quality, languages, custom formats and
score, indexer, download client, release group, the server's message or reason, and where a file was
imported to or came from. For a movie, the details show the movie; the list shows it above the
release name.

**Mark as failed** on a grab asks first. The server records the download as failed and adds the
release to its blocklist; its own settings decide whether it then looks for another release. Items in
the same download, such as the other episodes of a season pack, are marked with it.

## Blocklist

**More**, **Blocklist** lists the releases a server will not grab again. **Remove from blocklist**
asks first, and removing an entry means the server may grab that release again.

For Sonarr, **Filters** narrows the list by series and by protocol (torrent or Usenet); for Radarr,
by protocol. **Select**, then **Select all** and **Remove selected** clears everything the filter
leaves. A Radarr entry names its movie.

Releases get onto the blocklist when you mark a grab as failed, or remove a queue entry with
**Block this release** switched on (see [The queue and downloads](Queue-and-downloads)).

Back to [Home](Home).
