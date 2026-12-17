---
date: 2026-12-17
title: "A search result already in a library shows its state, from the saved library only (#766)"
---

A search result that a library service already holds says what state it is in, next to the service name, as the shared state chip (`ItemStateLine`, which wraps `StateChip`) with an icon and a word and the state colours of `docs/design/state-colours.md`. For a series it adds "34 of 40 episodes" when the saved item knows its episode count.

**One rule for the state.** The state is `tileState(item, null)`, the function the library rows use, applied to the library item the service saved. There is no second copy of the rule and no new colour.

**No new request.** The app reads the saved item with `LibraryProvider.cachedItem(ref)`, which reads the local cache only. It is read for a result when its tile is built (the list is lazy, so 200 results build and read only what is on screen), one local read per held title and service, never a request to a server. The library read (`list`) is not started by search.

**What counts as known.** A saved item counts only when its fetch time is less than a day old (`heldMaxAge`). A saved item that is older, absent, or that cannot be read gives no chip and no episode count: the line says "In <service>" and "State not read". The state is never guessed and never shown as Downloaded because it could not be matched. While the local read is under way the line shows the service name only.

**Several services.** A title held by two instances shows one line per instance, each with its own state, in the order of the profile's instances.

**Accessible.** The tile is one spoken sentence: the title, "In <service>", the state word, then the episodes. The chip always carries its icon and its word. At 320 dp and 300% text the chip and the counts wrap under the service name. With third-party artwork off the poster stays a placeholder and no image is requested (the poster is unchanged). Tapping a result does what it did before.
