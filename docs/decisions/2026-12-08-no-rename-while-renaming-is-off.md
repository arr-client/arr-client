---
date: 2026-12-08
title: "Sonarr, Radarr and Lidarr are not asked to rename files while renaming is off (#506)"
---

With renaming turned off in its naming settings a server keeps file names but still moves files. Tried on throwaway containers with generated media (removed afterwards), with the previews and commands the app sends: Sonarr 4.0.0.748, 4.0.20.3014 and 5.0.0.3041 (`RenameFiles`, `RenameSeries`) moved files from the series folder, odd folders, `Season 01` and nested folders into `Season 1`, and out of the season folder for a series without season folders; Radarr 5.6.0.8846 and 7.0.3.10918 (`RenameFiles`, `RenameMovie`) moved files from subfolders into the movie folder; Lidarr 2.0.7.3849 and 3.1.6.5079 (`RenameFiles`, `RenameArtist`) moved files from album folders into the artist folder. The preview lists these moves. Series, movie and artist folders themselves were not renamed.

So all rename commands of the three modules go through one gate in `packages/servarr` (`startRename`): `GET config/naming` is read just before each command, and `renameEpisodes`, `renameMovies` or `renameTracks` must be the boolean `true`. `false` is the failure `RenamingRefused`; a failed read or an answer without that boolean is `RenamingRefused` with the cause. Either way nothing is sent. The setting is only read; the allow-lists permit that one `GET` without a query and no write of it. The rename preview pages read the same setting first and show the reason in place of the preview and the Rename button (the menu entries stay, so the reason can be found). The renaming of a selection asks each service whose library is `RenameGated` before the confirmation and lists a refusing service as not sent. Lidarr's retag is not affected.

With renaming on, a rename still moves files into the folders the naming format names, inside the same series, movie or artist (tried on 4.0.20.3014, 7.0.3.10918 and 3.1.6.5079); the preview shows the new path, and this stays offered as decided for #267.

Readarr is not covered here. Its library can use the same gate by calling `startRename` with `renameBooks` and implementing `RenameGated`.
