---
date: 2026-12-09
title: "Prowlarr search by kind, result facts and the cost of a search (#516)"
---

## Decision

The Prowlarr search takes a kind: Text, Movie, TV, Audio or Book, chosen in the filter sheet beside the indexers and categories. The kind is sent as `type` on `GET api/v1/search`, and the allow-list admits exactly `search`, `movie`, `tv`, `audio` and `book` for it and nothing else. Tried on a throwaway `lscr.io/linuxserver/prowlarr:3.1.0.5799-ls170` container with one fake Torznab indexer (a script of my own, outside the repository) and read from the requests the fake received: `type=tv` and `type=audio` reach the indexer as `t=tv` and `t=audio`; `type=music` and `type=tvsearch` are not known to Prowlarr and fall back to `t=search`, so the app must not send them; `type=movie` and `type=book` with a text query only (no imdb, tmdb or author ids) also reached the indexer as `t=search`. That is why the filter sheet says that a search by kind may find fewer results than a text search. The kind counts as one filter in the badge, and Clear filters takes it off.

Changing the filters no longer searches by itself. When the filters shown differ from those of the results on screen, a notice says that the results are from the earlier search and that searching again asks every chosen indexer and may count against their limits, with a Search again button. It goes away when the filters are put back or a search is made, and the button is off while a search runs. The start text, the filter sheet and the searching text say that a search asks every chosen indexer. Reads are searches against real indexers: nothing repeats a search by itself, and the grab is unchanged (one write, one shot).

A result shows, where the indexer sent them: categories (named ones only, each once), files, how often it was grabbed, the publish day and the indexer flags. A count of zero is left out, because Prowlarr sends `0` for what an indexer does not report, so zero files or zero grabs cannot be told from not sent. A publish date that cannot be read is left out. Flags are read from the strings Prowlarr sends (`freeleech`, `halfleech`, `doubleupload`, `internal`, `scene`, `freeleech75`, `freeleech25`, `nuked`, `exclusive`, `neutralleech`); a flag outside that list is not shown, as it would be unexamined server text. No link of a result (`guid`, `infoUrl`, `commentUrl`, `downloadUrl`, `magnetUrl`) is read for display, so the secrets test is unchanged.

`IndexerSearchProvider.search` gained a `type` of the new `IndexerSearchType`, default `search`; `ReleaseRow` gained `extraFacts`, a list of lines shown after its own, used only by Prowlarr.

Fixtures `search_audio.json` and `search_tv.json` of 3.1.0.5799 were recorded from that container (three results each, non-zero `files` and `grabs`, a result with no flags) and went through `tool/sanitize_fixture.dart`; the container and its volume were removed.
