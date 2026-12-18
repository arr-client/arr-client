---
date: 2026-12-17
title: "The artist and author pages say whether new albums or books will be monitored, from the record already read (#781)"
---

`monitorNewItems` was parsed for artists and authors but shown nowhere, so an artist set to No new albums read Monitored while its future albums never reached Wanted. Both pages now show a **New albums** (Lidarr) or **New books** (Readarr) fact under Details, drawn by one shared widget, `NewItemsFact` in the `ui` package, so the two services have no copy of it. The words are the ones the edit sheet and the add sheet already use.

**No request, no write.** The value is on the record the page already reads. The Edit button opens the existing edit flow (`navigator.openEdit`), and the page reads again when the sheet closes, so the fact shows the new value without reopening the page.

**What each value looks like.** All and Only newer are neutral text. None is the Needs attention chip (the orange tone and warning icon of `docs/design/state-colours.md`) with the words and one sentence, "New albums will not be monitored, so they will not reach Wanted.", and an Edit button of 48 dp. A screen reader reads one item, for example "New albums: No new albums, warning", followed by the sentence; the button stays its own control.

**Unknown is not guessed.** A server that sends no value, or a word the app does not know, reads **Not read**. The app never shows All as a default, because that would claim monitoring the server may not do. This differs from the story's first wording, which left the fact out; saying it was not read lets the owner see the page is incomplete instead of wondering whether the fact exists.

**Saved page.** The fact shows the saved value and the page's stale notice carries the age. The Edit button is off while the saved copy is shown, as the three-dot menu is.

**Not done.** A library filter or tile marker for artists whose new albums are not monitored, and any change of the setting from the page without the edit sheet, stay out of scope.
