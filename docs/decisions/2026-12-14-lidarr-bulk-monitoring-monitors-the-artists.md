---
date: 2026-12-14
title: "Bulk monitoring of Lidarr artists also monitors the unmonitored ones, and the sheet says so (#648)"
---

Lidarr's `POST albumstudio` with the option None sets every artist in the request to unmonitored, and no other
option changes that. The bulk monitoring of a selection of artists sent the option alone, so an unmonitored
artist in the selection stayed unmonitored while its albums read monitored, the same defect that
[#594](2026-12-13-lidarr-monitor-option-monitors-the-artist.md) closed for one artist.

Decided by the owner: the bulk monitoring follows the same rule as the single-artist sheet. Any option but None
sends `monitored: true` in each `artist` element, which turns every selected artist monitored; None is sent as
before. When at least one selected artist is unmonitored, the sheet says under the chosen option, and the
confirmation says again before the request is sent, "Applying this option also monitors N unmonitored
artists." (singular for one). Nothing is said when every selected artist is monitored, or for None.

Checked on Lidarr 2.0.7.3849 and 3.1.6.5079 over plain HTTP with three artists, one monitored and two not:
without the field the two stay unmonitored, with it all three read monitored, the monitored one is not
harmed, each option gives the albums it says, and None still unmonitors all three
([record](../release-checks/lidarr-bulk-monitoring-monitors-the-artists-648.md#lidarr-bulk-monitoring-monitors-the-artists-648)). The write allow-list of #594
(`id` and at most `monitored: true` per artist element) already covers the body.

The count is of the selected artists that the app holds as unmonitored; it is taken from the library the
selection was made in, so an artist changed on the server since is not counted, and the request still
monitors it.

Not chosen: leaving the unmonitored artists unmonitored (the albums would read monitored while nothing is
fetched); sending the field only for the unmonitored artists (a different body per artist for no gain, as the
field changes nothing for a monitored one).
