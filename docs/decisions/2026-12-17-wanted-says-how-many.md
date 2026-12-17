---
date: 2026-12-17
title: "Wanted says how many are missing or below cutoff, from the page it already reads (#765)"
---

Each service header on Wanted, each tab and the select bar say how many items the list holds. No request is added: `WantedPages` (the record the controller keeps for each service) now carries `total`, the `ResultPage.total` of the latest page read, which the Sonarr and Radarr adapters fill from `totalRecords`.

**What counts as known.** A total from the server is shown as the server's, never below the number of rows loaded. A server that sent no total gives no count, even when the whole list was read, because the app counts only what the server says; the button then says "Showing 20" only. A service that has not answered, or failed at its first read, shows no count. The count is never 0 for unknown: 0 is shown on the tab only when the list was read and is empty, and the header leaves it out because "Nothing is missing." already says so.

**Filter.** The total belongs to the page read with the Monitored or Unmonitored filter in force, because the list is read again with the new query. It is not the Home tile count (monitored only).

**Stale.** While a list is read again, and after a failed read, the saved total says "as last read" in the header (with the history icon on the tab and in its spoken label) and the existing stale notice carries the age. A removal of an item from the library lowers the saved total by the rows it removed.

**Tabs and selection.** A tab shows the sum of the services only when every service has a count. "N selected of M" shows only when every service has a fresh count, otherwise "N selected".

**Words and colours.** Missing uses the missing state colour and icon, cutoff unmet the partial colour and icon (`docs/design/state-colours.md`), always with the words. The noun is the item kind (episodes, movies, albums, books). Both tabs are read by the screen so each tab can name its count; the tab not shown reads one page of the list, which its own view reads again as soon as it is shown.
