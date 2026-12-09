---
date: 2026-12-09
title: "Prowlarr indexers survive an unreadable failure status, and a paused indexer is not Turned on (#514)"
---

The indexers (`indexer`) and their failure status (`indexerstatus`) are read independently. When only the status cannot be read (a server error, an answer that is no list, no connection), the indexers are still listed, each carries `failuresRead: false`, and the Indexers tab shows a warning line with a retry button ("Read the failure status again") that reads both again; it is never hidden. The search filter reads the same list, so it still offers the indexers. A status record that has no whole-number `indexerId`, or is not an object, is skipped and the others are kept. When `indexer` itself fails, that failure is passed on as before.

A row has one status line, with icon, word and colour from the shared state palette (`ItemStateColors`), the icon in the accent and the word in the normal text colour, so colour is never the only carrier: Turned off in Prowlarr (block icon, Unmonitored grey) wins over everything, then Paused after failures until a time (pause icon, Needs attention orange), then Turned on (check icon, Downloaded green). A paused indexer used to read "Turned on" and then a second line about the pause, but Prowlarr does not search it until the time passes, so it no longer reads as turned on. The icon, word and time are one merged TalkBack label.
