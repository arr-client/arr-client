---
date: 2026-12-18
title: "An album or book with files below the quality cutoff says so, with an upgrade search (#780)"
---

A Lidarr album page and a Readarr book page now say, under the state line, how many of their files are below the quality cutoff, and offer **Search for upgrades**.

**Not a new state.** `ItemState` is unchanged. The green Downloaded stays: the line is an addition in the existing warning tone (`ItemState.needsAttention`, orange) with an upgrade icon and words, so a colour is never the only signal. A new state on library tiles and album rows would need one read per album or a Wanted read; it is left to a follow-up, as are a library filter and any change of quality profile or cutoff.

**Derived from what the page reads.** The count is of the files the page already read (the track files of the album, the files of the book) whose `qualityCutoffNotMet` is true. No request is added. While the files are loading, or when their read failed, there is no line and no claim: the app never says that files are at the cutoff when it has not read them. Saved files shown as stale still give the line, with the button off, as the other actions of a stale page are. A file whose server sends no flag is not counted: the flag is read as `== true`, so an absent value is never a guessed "below".

**One shared piece.** `UpgradeLine` in the `ui` package draws the line and the button; `Iterable<MediaFile>.belowCutoff` in `core` counts. Lidarr says "N of M files below the quality cutoff" (M is the files on disk the page read), Readarr says "N files below the quality cutoff". The wording is in `ui_en.arb`.

**The search is the existing one.** The button sends the same single `command` request as **Search automatically** (`AlbumSearch` with the album id, `BookSearch` with the book id), through `CommandAction.search` and the command allow-list entries that already cover both. No new write kind and no change to `tool/fixture_allow_list.dart`. It is off while that command is running, while the page is stale and when the instance does not support the search. The accepted message is the one of the existing search; an upgrade search is the same command as the automatic search, and Lidarr and Readarr decide by the profile what is an upgrade.

**Accessibility.** The line is one item for a screen reader with the count; the button is read by name with the item ("Search for upgrades, Artist - Album"), is at least 48 dp high and the line wraps at 320 dp and at text sizes from 100% to 300%. Artwork is not involved.

**Verified.** Contract tests count the recorded track files of Lidarr 3.1.6.5079 (all flagged) and 2.0.7.3849 (none flagged) and the recorded book files of Readarr 0.4.18.2805 (one flagged) and Bookshelf 0.4.21.182 (none flagged) against the raw records. Widget tests cover none, some and all below, files not read and a failed read, the one request, the stale and offline button, lazy lists and the text sweep. A device check is added to `docs/release-checks.md` and left unticked.
