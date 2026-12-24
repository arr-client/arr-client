---
date: 2026-12-24
title: "A failed or old read on the Lidarr artist and album pages is quiet: the stamp, the words and a Retry, no alert strip (discovery-first, #837)"
---

The artist and album pages showed old data under `StaleNotice` (grey fill, history icon, progress bar, "Saved data from N minutes ago") and a failed album, track or history read as raw text with a button (`docs/design/discovery-first.md`, section 7). This changes those two pages only.

- **Old data.** The two pages use `QuietReadScaffold` (new, in the Lidarr module) instead of `StateScaffold`. A page whose saved copy is shown has the `ReadStamp` at the top, "Read at 20:04" with the dim dot, spoken as "Last read at 20:04" and not a live region, then one line, "Showing what was saved. Changes are off until it is read again.", which gives the reason the buttons below are off. While the page is read again with no failure, that is all: no bar.
- **A failed re-read of a saved page.** Under the stamp: a `cloud_off` icon and the reason in the muted text colour, led by "This page could not be read again. Try again.", as one polite live region, then a text Retry of 48 dp. `AutoRetry` is kept, as in the library. Saved data stays on the page.
- **A section that could not be read.** Albums, tracks and history show "Albums could not be read. Try again.", "Tracks could not be read. Try again." and the existing "History could not be loaded.", the reason in words and the existing Retry buttons ("Retry albums", "Retry tracks", "Retry history"), in the muted colour with the muted icon, no error colour.
- **Honest.** Nothing says fresh; a failure is always in words; the monitor switch, the searches and the edits stay off while the page is a saved copy, as before, and the page now says why.
- **Kept.** An item that is gone (`NotFound`) still shows the "gone" view, and a read that failed with nothing saved still shows the full-page message with Retry. The layout of the data below the stamp is the same widget tree as before, so a dialog that is open while the page goes stale is not lost.
- **Not changed.** `StaleNotice`, `StateScaffold` and `FailureMessage` are shared by other screens and are untouched, as in the library decision (2026-12-23). No new colour, no new request, no write, no allow-list change, no path editing.
- **Wording.** New strings in `lidarr_en.arb`: `albumsNotRead`, `tracksNotRead`, `pageNotRead`, `savedReadOnly`.
- **Tests.** Widget tests on fakes at 320 dp, 100%, 200% and 300% text, light, dark and true black, with the stamp, the live regions, the colours, the 48 dp Retry, and no image requested with artwork off. Tests that looked for "Saved data from" or `StaleNotice` on these pages now look for the stamp.
- **Not run.** Nothing on a phone, with TalkBack or against a real Lidarr.
