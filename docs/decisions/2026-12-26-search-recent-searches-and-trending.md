---
date: 2026-12-26
title: "Search opens on recent searches and a Trending rail, and a search with no result offers somewhere to go"
---

Search opened on one sentence and a search icon. It now opens on something to tap, and a search that finds nothing is no longer a dead end (#896).

- **Recent searches are local.** Up to ten, newest first, kept per profile in the existing `ViewPreferences` table under the key `recent-searches` (no schema change, schema stays at 7). They are written when a search is submitted from the keyboard, when a recent search is tapped, and when a result is opened; a term that was only typed and left is not kept. A term is kept as typed (`tvdb:123` is stored as `tvdb:123`), trimmed, and a repeat that differs only in case replaces the older one.
- **Never sent anywhere.** The terms are read and written on the device only. The screen says so in words under the chips ("Kept on this device only, for this profile. Never sent anywhere."), and Clear recent searches removes them from the screen and from the device in one tap. Settings has no new step.
- **Not copied, not backed up.** Copying a profile's views to another profile skips them, like the alerts marked as seen. The setup backup lists views per media library only and does not carry them.
- **Trending only from a discovery source.** With Seerr in the profile Search shows the same Trending rail as Discover (same provider, same placeholder, failed read with Retry, old read with the time, artwork rule, large text), headed by "Trending on {name}. Not picked for you." Without Seerr nothing else is invented: recents and the existing hint, and no empty rail or error.
- **No result is not a dead end.** Under the existing message a Try these heading appears when the Discover tab is offered: a Browse Discover button, and the Trending rail again when a discovery source exists. When Discover is not offered the message stands alone.
