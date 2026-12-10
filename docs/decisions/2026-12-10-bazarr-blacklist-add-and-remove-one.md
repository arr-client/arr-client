---
date: 2026-12-10
title: "Bazarr blacklist: add one subtitle and remove one entry, each after a confirmation, sent once"
---

Issue #552. Owner decision: the blacklist may be changed, but only by two simple operations. Add one subtitle (from a
History row) and remove one entry (from the Blacklist tab). There is no "remove all", no bulk action and nothing else
is edited.

What Bazarr does, read in its source (public, untrusted, not run) and checked on a throwaway Bazarr 1.6.2:

- `POST {episodes,movies}/blacklist` takes `seriesid` and `episodeid` (episodes) or `radarrid` (movies) with `provider`,
  `subs_id`, `language` (the code only) and `subtitles_path`. It deletes the subtitle file from the disk, records the
  blacklist entry and a Deleted event in the history, and starts a search for a replacement. It answers `200` with the
  body `""`. With the file gone it answers `500` and the text "Subtitles file not found or permission issue." A second
  call for the same file therefore does nothing.
- 1.6.2 refuses a `subtitles_path` that is not one of the title's known subtitle files. 1.5.0 does not: it removes any
  path ending in a subtitle extension. The app only ever sends the path Bazarr itself gave in the history row, and
  reads the title's files first (below), so the difference does not matter to it.
- `DELETE {episodes,movies}/blacklist` takes `provider` and `subs_id` (form body works; episodes answer `204`, movies
  `200` with `""`) and removes every row with that pair. With `all=true` it empties the whole blacklist, and with no id
  it removes nothing; the app sends neither.
- The recordings (`blacklist_added`, `blacklist_removed`, `blacklist_add_failed`, sanitised) come from a throwaway
  container with one episode and one movie, each with a dummy `.srt` placed on its disk, and rows inserted into its
  database for the history (a download needs a provider account). Containers and volumes were removed. Success of an
  episode removal is an empty `204`, which needs no fixture. Nothing was recorded on 1.5.0.

Add:

- A button Blacklist and delete is on a History row (the History tab and a title's own recent history) only when the
  row is a download (Downloaded, Downloaded by hand or Upgraded) with a provider, an id of the subtitle and a path,
  is not already blacklisted, and is the newest event that changed that file among those loaded (a newer download of
  the same path hides the button; a newer Synchronized does not, as it does not change which subtitle it is).
- Before asking, the app reads the title and its recent history and sends nothing unless the title still lists a file at
  that path and the newest change to that file is this very download (same provider and id). The same two reads are
  made again after the confirmation and before the write, so a file that was replaced or deleted meanwhile, or a list
  that could not be read, stops it with a message that nothing was sent.
- The confirmation names the title, the language and the provider and says in words that the file is deleted from the
  disk, that this cannot be undone, that Bazarr will not use the subtitle again and searches for a replacement (which
  can use a provider's daily limit), and that the request is sent once. The button is the red one used to delete a
  file.
- The file path is never shown, logged or put in a message. It is carried by the history row model
  (`SubtitleBlacklistSource`, whose text form is its name only) from the answer to the request and nowhere else. The
  subtitle files already shown elsewhere show their path; this change shows none more.
- One confirmation per subtitle can be open, and it stays held until the write has finished, so a second tap while the
  write is under way opens nothing. The write goes through the one request mark of the title, so it is also refused
  while another write to that title is under way. It is sent once. A request with no answer says "No answer from
  Home in time ... It was not sent again. Refresh to see what changed" and is never repeated; a refusal says so and is
  not repeated. A new tap asks again with fresh reads. Bazarr 1.5.0 records the blacklist row before it tries to delete the
  file, so after any answer, a refusal included, the history, and the blacklist if its tab is open, are read again; a row
  that was already added then shows as Blacklisted and the button is not offered again.

Remove:

- A button Remove from blacklist is on each entry that has a provider and an id (the id is read from `subs_id` only to
  be sent back, is never shown and is not in the text form of the entry). The confirmation names the title, the language
  and the provider, says that Bazarr may download the subtitle again the next time it searches, that no file is deleted
  and that the request is sent once; it is not in the delete colour.
- After the confirmation the entry must still be in the list as read now (the list is not stale), else nothing is sent.
  The write is `DELETE {episodes,movies}/blacklist` with `provider` and `subs_id` only, once; an unknown outcome is
  worded as such and never repeated; the list is read again after it. Bazarr removes every row with that provider and id,
  so when more than one loaded entry shares the pair the confirmation says how many entries will be removed, and when the
  blacklist is only partly loaded (more pages) it says more than the loaded ones may be removed. The reread after a
  blacklisting on a title screen keeps the "No answer" note, so it stays until the person refreshes on purpose.

The write allow-list stays closed: `POST {episodes,movies}/blacklist` with the two id query parameters of its kind
(`seriesid` and `episodeid`, or `radarrid`) and exactly `provider`, `subs_id`, `language` and `subtitles_path` as form
fields, all required and not blank; `DELETE {episodes,movies}/blacklist` with no query and exactly `provider` and
`subs_id`, both required and not blank. A query string on the delete, `all` in any place or case, a missing, blank or
extra field, a missing or swapped id, and any other method are refused by tests. The provider also refuses to send a
history row that is not a download, is already blacklisted, has no provider, id, path or language, or an entry with no
provider or id, whatever the screen does. The write answer `""` is taken as accepted (as an empty body is); any other
body is a malformed answer.

No new table, setting or stored value. History and blacklist lists are not cached, so `subs_id` and the path are never
written to the device.
