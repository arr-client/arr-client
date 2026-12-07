---
date: 2026-12-07
title: "Radarr collections are listed, monitored and filled through two closed writes; extra files are read only"
---

#354 item 18. Recorded from throwaway containers of `lscr.io/linuxserver/radarr:5.6.0.8846-ls224` and
`7.0.3.10918-ls329` (two real movies of one collection added with the lookup answer, sanitised with
`tool/sanitize_fixture.dart`; `RefreshCollections` was added to `tool/fixture_allow_list.dart` so the command
name is kept; the `type` and `extension` of the extra files were put back by hand after the sanitiser, as for
earlier fixtures). Containers and volumes were removed.

What the servers do, as recorded on both versions:

- `GET collection` lists every collection with its `movies` (each with `isExisting` and `isExcluded`),
  `missingMovies`, `monitored`, `searchOnAdd`, `rootFolderPath`, `qualityProfileId` and `minimumAvailability`.
  A collection appears a few seconds after the first movie of it is added. Artwork has a `remoteUrl` only.
- `PUT collection` with `{collectionIds, monitored}` sets `monitored` on each collection and answers with the
  list: 200 on 7.0.3 and 202 on 5.6.0, both with a body, so the app accepts either and then reads again.
- A command `RefreshCollections` with `collectionIds` adds the missing movies of a monitored collection
  (2 movies in the library, 5 after) and adds nothing for a collection that is not monitored. One earlier
  run on 5.6 reported the command failed while the movies had been added, so the app reports what arrived from
  a second read of `collection`, never from the command's status.
- `GET extrafile?movieId=` lists `id`, `movieId`, `movieFileId`, `relativePath`, `extension`, `languageTags`
  (absent on 5.6) and `type`. Both versions reported a `.txt` file as `subtitle`, so the kind is taken from the
  extension and `type` is not shown; `movieFileId` was 0 on one version and 1 on the other for the same
  files, so it is not shown either.

What the app does:

- The writes are a closed list, with a contract test per version and an allow-list test: `PUT collection`
  with exactly `collectionIds` and `monitored`, and a command `RefreshCollections` with exactly
  `collectionIds`. `POST collection`, `PUT collection/{id}`, any other field (root folder, profile, tags,
  path), any `extrafile` write and `RefreshCollections` without ids are refused. No path is edited and
  nothing is moved.
- Monitoring changes one collection at a time. The switch is off while it saves, the busy state is set before
  the first await, and the collection is read again after every answer, so an outcome that is unknown (a lost
  answer) shows what the server holds and nothing is sent again.
- **Add N missing movies** confirms first (count, collection, whether Radarr searches on add) because it
  adds several movies. It is offered only on a monitored collection, because the server adds nothing for
  another. One request is sent per confirmation, one collection at a time.
- A movie on the exclusion list is not counted as missing and is labelled as such.
- A movie of a collection cannot be opened from the collection: the collection list has no library id, only a
  TMDb id. This is a gap, not a decision.
- Extra files show on the movie page only when there are some; a failed read shows the reason and a retry and
  leaves the rest of the page alone.
- The collections screen is a module route (`radarr/collections`), reached from a shortcut that appears when
  the library adapter implements `MovieCollectionsEntry`; the Radarr module now registers two screens, so the
  widget tests take `routes().first` for the movie page.
- The Collections shortcut shows on every Radarr instance. On a server without `GET collection` the screen shows
  the error with a retry and nothing else.
