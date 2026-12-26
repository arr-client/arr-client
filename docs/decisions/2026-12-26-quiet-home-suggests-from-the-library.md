---
date: 2026-12-26
title: "A quiet Home suggests titles from the saved library and points at Discover"
---

Issue #897 changes what Home shows when no rail has anything (nothing airing, nothing new). It replaces the empty and failed copy of `docs/decisions/2026-12-24-tonight-feed-home.md`.

- **Source: the saved library only.** Suggestions come from `cachedList()` of each library, never from a fresh `list()`. A fresh list reads the whole library over the network for every quiet Home, and dozens of existing tests rightly assert that Home and Search do not list libraries. The saved list is what the Library tab keeps, so it also works with the server stopped and carries the time it was read. A profile that never opened its Library tab has no saved library and sees "A quiet day", not a rail.
- **What is suggested.** Held titles only (downloaded or partial), shuffled once a day with the seed of the Tonight hero, at most 12, under "From your library". The app does not know what was watched, so the name never says Recommended or unwatched. Series, movies and books win: albums and artists (square covers) are shown only when none of those is held. Authors, seasons and episodes are not suggested.
- **Copy replaced.** "Nothing to show yet" becomes "A quiet day" with a kind line, and with a "Look in Discover" button when Discover is offered. "Could not read what to show" and "A service did not answer" are gone: any failed read while the rails are empty shows the shared quiet read line (muted icon, "Home could not read every service just now." and the reason) with Retry; the saved rail stays with "Read at" when a read failed or is more than a day old. "Open calendar" stays as a secondary link.
- **Not done.** Discover rails as a source of suggestions belong to the Discover tab work; Home only points at Discover.
