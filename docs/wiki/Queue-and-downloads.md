# The queue and downloads

**Activity** shows the **Queue** of every service that has one, with **History** beside it (see
[History and blocklist](History-and-blocklist)). Home shows active downloads too, and a title's
detail screen shows its queue entries.

## The queue

Each entry shows its state (queued, downloading, paused, delayed, downloaded, warning, failed, and
whether it waits to import or is blocked) and its progress. If a qBittorrent service is in the same
profile, the app also shows its live progress and state for a matching download. qBittorrent is only
read; nothing is changed in it. Open an entry to see the reasons the server gives.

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

v0.1.0-beta.1 says only that a file may be replaced. Do not rely on its dialog.

Next: [History and blocklist](History-and-blocklist).
