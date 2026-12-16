---
date: 2026-12-16
title: "Radarr cast and crew rows show a round photo from the headshot already read (#690)"
---

The cast and crew rows of the movie page were text only although the model already carried the headshot.

- **Evidence.** The recorded `credit_1.json` of Radarr 5.6.0.8846 and 7.0.3.10918 carries `images[].coverType: headshot` with `remoteUrl`; `credit_record.dart` reads it into `Credit.image`. No new fixture was recorded, no server was started and the allow-list is unchanged.
- **Reads.** None added: the photo comes from the answer of the one `GET credit` the page already makes. No person page.
- **Photo.** A 40 dp circle beside the name, through the shared artwork poster with the artwork of the instance (cache and instance key), so an image is only ever asked for through the existing loader and nothing is kept outside the artwork cache. The shared poster now falls back to a headshot when it has no poster or cover and takes an optional icon; the credit rows pass a person icon. A person without a picture, a picture that fails, and the artwork setting off all show the person icon and, when off, ask for no picture.
- **Lazy.** The credit rows are now separate children of the page list instead of one column, so photos are built as they scroll into view; the first 10 cast and 5 crew are shown until Show all, as before. The Show all state is kept by the page.
- **Accessibility.** The photo is excluded from semantics; the merged label of a row is still the name and the character or job. At 200% and 300% text the photo stays 40 dp and the text wraps beside it.
- **Tests.** Both recorded versions (each person gets their own photo), crew rows, a person without an image, a failed image, artwork off with a loader fake that records every picture it hands out, the setting turned off while shown, no extra read, ten photos until Show all and lazy after it, the 40 dp circle and its place, the row label, and 320 dp at 100%, 200% and 300% text in the light, dark and true black themes with the shared accessibility helper (dark and true black asserted to be dark). Mutated and failing: another person's photo, a different photo size, a picture that ignores the setting, no laziness, no person icon.
- **Not run.** Nothing was run against a server or on a device.
