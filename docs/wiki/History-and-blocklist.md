# History and blocklist

## History

**Activity**, **History** lists what the services did: grabbed, imported, download failed, file
renamed, file deleted. An entry shows details such as the indexer, download client, release group
and the server's message. A title's detail screen has its own history. Older events load on request.

The list is grouped under day headings, newest first: **Today** and **Yesterday** when relative dates are on
(Settings, Display), the full date otherwise. A day is the day on your phone, so an event just after local
midnight sits under the new day. Each row then shows only its time; the full date is still read out with
the row and shown in the event's details. The blocklist is grouped the same way. Loading older events adds
rows under the right heading without repeating one. A heading is a heading for TalkBack and cannot be
tapped.

**Sonarr, Radarr and Lidarr history** can be filtered. Chips above the list choose one kind of event: All,
Grabbed, Imported, Download failed, File deleted, File renamed or Download ignored (and, for Lidarr, File retagged), each with its icon
and its word. **Filters** opens a sheet with quality and language (Lidarr: quality only), and for Sonarr series. Choices of
one kind add up, and the kinds apply together. A change of filter starts again from the newest
event. Services that cannot filter are hidden while a filter is in use, and so is Radarr while a
Sonarr series is chosen. Neither server can filter by date, so there is no date range. Tap an event
to see its details: series or movie, episode, release, date, quality, languages, custom formats and
score, indexer, download client, release group, the server's message or reason, and where a file was
imported to or came from. For a movie, the details show the movie; the list shows it above the
release name.

A Radarr history row shows the poster of its movie beside the event word and icon, and a Sonarr
history row keeps its episode still. With third-party artwork switched off, a plain placeholder shows
and the app asks for no image. When the server sent no picture for a movie, the History row keeps its
event icon.

A Lidarr history row shows the square cover of its album, in the History tab and in the history of an
album, beside the event word and icon. The history of an artist keeps its event icons where the server
sends no album with it. With third-party artwork off a placeholder shows and the app asks for no image;
an event whose album has no picture keeps its event icon. When the album's images are all of other
kinds (for example only a disc image), the row still takes the cover place and shows a placeholder album
icon, with the state-colour icon beside the title.

**Mark as failed** on a grab asks first. The server records the download as failed and adds the
release to its blocklist; its own settings decide whether it then looks for another release. Items in
the same download, such as the other episodes of a season pack, are marked with it.

## Blocklist

**More**, **Blocklist** lists the releases a server will not grab again. **Remove from blocklist**
asks first, and removing an entry means the server may grab that release again.

For Sonarr, **Filters** narrows the list by series and by protocol (torrent or Usenet); for Radarr,
by protocol, and so for Lidarr, which cannot filter the blocklist itself, so the choice is applied to each
page that is read. A Radarr entry names its movie. A Sonarr or Radarr row shows the poster of its series or
movie, and in select mode the poster stays beside the checkbox; with third-party artwork off, or when
the server sent no picture, a plain placeholder shows and the app asks for no image.

The list is read 50 entries at a time. **Select**, then **Select all 120** (the number is how many the
server has, after the filter) reads the rest first, showing how far it is ("Reading 50 of 120") with a
**Cancel** button, and selects every entry once all are read. If you cancel, or a page cannot be read,
nothing is selected and nothing is sent. At most the newest 2,000 entries are read this way; with more
than that the button says "Select newest 2,000 of 5,000". **Remove selected** asks first, with the
count, and sends the removal to each service in requests of at most 200 entries, one after the other,
each sent once. If one request fails the rest are not sent, and the list is read again so that it
shows what the server has.

Releases get onto the blocklist when you mark a grab as failed, or remove a queue entry with
**Block this release** switched on (see [The queue and downloads](Queue-and-downloads)).

Back to [Home](Home).
