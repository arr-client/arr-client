---
date: 2026-12-14
title: "The series page has Previous series and Next series, stepping through the saved library in sort-title order, with no new request (#650)"
---

The one Missing row of the Sonarr parity audit (Sonarr's previous and next series arrows in the series header) is built as two buttons under the header of the series page.

- **Order.** The library the app saved on the phone (`LibraryProvider.cachedList`), by `sortTitle` and then id, which is Sonarr's own order for the arrows. The library screen's sort and filters are not used: the buttons do not depend on what the user last looked at.
- **No request.** The buttons read the saved library only. Nothing is read from the server, no write is made, no fixture was recorded and no allow-list entry was added. A phone that has never opened the library, a series that is not in the saved list, and a library of one series show no button; a neighbour deleted on the server since the library was saved opens the existing "no longer exists" page.
- **Navigation.** A button replaces the page (`pushReplacement`, as Previous episode and Next episode do), so Back returns to where the user came from and not through every series stepped over.
- **Look.** The same button as the episode steps (`StepButton`, 48 dp, icon and word, the spoken name carries the series title); no colour and no state is involved.
- **Versions.** The recorded `series.json` of Sonarr 4.0.0.748, 4.0.20.3014 and 5.0.0.3041 were used: the saved library of each steps through every series in title order. The wording and the order do not depend on the version.
- **Tests.** Unit tests of the neighbours, widget tests of the page (both ends, nothing saved, no list read on a step) and of 320 dp at 200% and 300% text in the light, dark and true black themes. Each key test was mutated and failed. The screens were not run against a server and nothing ran on a device.
- **Not decided here.** A search from every page and the date patterns of Sonarr's UI settings are left as Partial: they need an owner decision (see the parity document).
