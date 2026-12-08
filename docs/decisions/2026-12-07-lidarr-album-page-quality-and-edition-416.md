---
date: 2026-12-07
title: "The Lidarr album page: file facts, a file's quality and the album's edition (#416)"
---

Seen on a throwaway Lidarr 3.1.6.5079 while recording the fixtures (an album with five tagged test files):

- `PUT trackfile/editor` answers 202. A quality id the server does not define is stored all the same and every
  read of the track files then fails with 500, so the app offers only the qualities of `qualitydefinition`.
- Changing the monitored release with `PUT album/{id}` unlinks the album's files and matches them again. The
  files stay on disk. A file that does not match the new edition is left unlinked, and a rescan did not link it.
  The new track file records are read from the files again, so a quality set by hand is lost.
- With `anyReleaseOk` on, Lidarr switched back to the edition that matched the files best, at once.

So:

- The edition page has the switch "Let Lidarr switch editions", off to start with, so that a chosen edition
  stays chosen. The app sends `anyReleaseOk` as the switch says, and the question before the change says which of
  the two it is, that the files are re-matched and not moved, and what can happen to a file that does not match.
- Both changes read the record again first and send nothing if it is no longer as shown: the file's path and
  quality, or the edition in use and the chosen edition.
- `PUT album/{id}` carries the whole record as read, with only the `monitored` flags of the releases and
  `anyReleaseOk` changed. Its allow-list entry is closed to the keys of the recorded album records; a path, root
  folder or move field is refused.
- A file's quality keeps the revision the server holds for it.
- A refusal gives the server's reason. Lidarr answers a body it cannot read with problem details, whose
  `errors` map holds lists of messages; the shared client now reads them for every service. A map of plain
  strings, as Bazarr sends, is not read: its `message` is, as before.
- No path is edited and no file is moved by the app (2026-12-05, #261, #268).
- Release group and scene name are shown when sent. Lidarr sets them on a download import, which the throwaway
  server did not run, so the tests add them to a recorded file record.
