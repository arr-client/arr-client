# Subtitles

Subtitles need a Bazarr service. Bazarr is not a library: it is linked to the movie and series
services it serves.

## Link Bazarr

Open **More**, **Services**, the options of the Bazarr service, then **Linked services**. Choose the
Radarr and Sonarr services it gets subtitles for. Nothing is linked unless you choose it. The
profile needs a movie or series service to link.

## Use it

- On a linked movie or series screen, a **Subtitles** section shows the languages that are missing,
  the subtitle files, and **Manage in Bazarr**. Tracks inside the video are not listed.
- **More**, **Subtitles** has tabs for what is **Wanted**, **History** and **Browse**, for movies
  and episodes.
- The subtitle screen of an item can search and download a missing language, search the providers
  and pick a candidate (the search can take up to two minutes), synchronize a file, or delete one.
  Synchronizing and deleting ask first, and deleting cannot be undone.

Bazarr does a search, a download or a synchronization before it answers, so the app waits up to five
minutes and says so while it waits. You can leave the screen meanwhile; the request carries on and
is not cancelled. If there is still no answer, the app says the request may still be running and
does not send it again; refresh the item to see what changed.

Bazarr acts on its own time. A request that was sent may still be working, and a failure may show
only in Bazarr's log; refresh to see what changed.

Back to [Home](Home).
