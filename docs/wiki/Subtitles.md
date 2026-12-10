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
- **History** shows each event with a coloured badge, in words and with an icon: Downloaded,
  Downloaded by hand, Upgraded, Uploaded, Synchronized, Translated or Deleted (an action number the
  app does not know reads Other, with the description Bazarr gave). A **Blacklisted** or **Can be
  upgraded** tag appears where Bazarr says so. Filter chips and menus narrow the events already
  loaded by action, language and provider; **Show more** loads older ones. The time is the text
  Bazarr gives.
- The subtitle screen of a movie or episode ends with **Recent history**: the last ten events of
  that title. It only reads.
- The subtitle screen of an item can search and download a missing language, search the providers
  and pick a candidate (the search can take up to two minutes), synchronize a file, or delete one.
  Synchronizing and deleting ask first, and deleting cannot be undone.

- The providers button on the Subtitles page lists each provider Bazarr uses, with a coloured badge,
  an icon and a word: **Good**, **Throttled** (with Bazarr's reason and when it tries again),
  **Not working** or **Status unknown**. Throttled providers come first. The manual search offers
  **See the providers** when nothing was found. The list is read only: no account details are read,
  and resetting throttled providers is done in Bazarr.

Bazarr acts on its own time. A request that was sent may still be working, and a failure may show
only in Bazarr's log; refresh to see what changed.

Back to [Home](Home).
