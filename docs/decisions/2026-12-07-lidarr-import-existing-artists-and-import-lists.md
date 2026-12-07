---
date: 2026-12-07
title: "Lidarr imports the artists already in a root folder and shows its import lists, read only (#422)"
---

Lidarr implements `ExistingImport` and `ImportLists`, so the shared Import existing screen and the shared
Import lists screen work for music, worded for artists.

- Lidarr 3.1.6.5079 does not send `unmappedFolders` with `GET rootfolder` (recorded and checked on a
  throwaway server). The folders of a root folder are the directories `GET filesystem?path=<root>/&includeFiles=false`
  lists, less every folder that is the `path` of an artist already in `GET artist` (a closing slash is
  ignored in the comparison). The path asked for is the root folder the server gave, with a closing slash,
  because without one Lidarr lists the parent. A root folder the server says is not accessible is not
  listed. The screen never types or edits a path.
- Each folder is looked up by its name with `artist/lookup`; only artists are considered (the album half of
  the shared lookup is dropped). A single artist of that name is ticked; several of that name, or only a
  near match, are Check this match and cannot be ticked until one is chosen; none is No match; an artist
  already in the library cannot be ticked. The same artist chosen for two folders is added once. Telling two
  artists of one name apart waits for the disambiguation of #415.
- An artist is added with one `POST artist` holding the lookup record, `rootFolderPath` of the root, `path`
  of the folder exactly as the server listed it, the quality and metadata profile, tags, `monitorNewItems`,
  and `addOptions` with the monitor option and `searchForMissingAlbums` (off unless chosen). The server
  keeps the path as sent (recorded), so the folder is never renamed to what Lidarr would derive, and nothing
  is moved, copied or deleted. Before every add the folders are read again; a folder the server no longer
  lists is refused without a request. `ArtistExistsValidator` and `ArtistPathValidator` are a conflict only
  here; the ordinary add keeps its own handling.
- The question before adding names the count and says nothing is moved, copied, renamed or deleted on disk
  and that Lidarr will scan each folder. One request per folder, never retried by itself; an unknown outcome
  reads the folders again.
- Import lists are read only: `GET importlist` with the quality profile and metadata profile named from
  `qualityprofile` and `metadataprofile`. Lidarr's list has no enabled flag, so every list reads as on;
  `enableAutomaticAdd`, `shouldSearch` and `shouldMonitor` (nothing, the listed album, all albums) are
  shown. The kinds Last.fm and Spotify are new to the shared list kinds.
- The allow-list gains `GET importlist`, `GET filesystem` (with `path` and `includeFiles=false` only) and
  requires `foreignArtistId`, `rootFolderPath`, `qualityProfileId` and `addOptions` on `POST artist`, with
  `path` permitted.
- Recorded on 3.1.6.5079 only: `filesystem_unmapped`, `artist_none`, `artist_one_imported`,
  `lookup_folder`, `lookup_folder_ambiguous`, `lookup_folder_none`, `add_import`, `add_import_exists`,
  `add_import_path_taken` and `importlist`. The two lists were created on the throwaway server (Last.fm
  user lists, which that server accepts only with automatic adding off, so no recorded list adds by itself).
