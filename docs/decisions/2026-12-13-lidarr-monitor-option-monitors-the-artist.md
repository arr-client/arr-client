---
date: 2026-12-13
title: "A Lidarr monitor option other than None also monitors the artist, and the sheet says so (#594)"
---

Lidarr's `POST albumstudio` with the option None sets the artist itself to unmonitored, and no other option
changes it. After None, every later option left the artist unmonitored with its albums monitored, so RSS and
"search all missing" never fetched them. Seen on Lidarr 2.0.7.3849 and 3.1.6.5079; the source of both reads
the same.

Decided by the owner: choosing any option but None in the monitor option of the edit sheet sends
`monitored: true` for the artist with the option, which turns the artist monitored again. The sheet says, under
the chosen option and before Apply, "Applying this option also monitors the artist, which is unmonitored now."
when the artist is unmonitored and the option is one of those. None is sent as before.

Checked on both versions over plain HTTP: `monitored: true` in an `artist[]` element is accepted, each of the
six options leaves the artist monitored with it and does what it did, and None still unmonitors the artist
even with it ([record](../release-checks/lidarr-a-monitor-option-monitors-the-artist-594.md#lidarr-a-monitor-option-monitors-the-artist-594)).

The write allow-list of the module now closes the body: `artist` and `monitoringOptions` only, and each
element of `artist` holds an `id` and at most `monitored: true`.

Not chosen: leaving the artist unmonitored and offering a switch in the sheet (two steps for what the owner
wants in one); sending `monitored: true` only after reading that the artist is unmonitored (an extra read, and
for a monitored artist the field changes nothing).

Not changed: the bulk monitoring of a selection of artists, which still sends the option alone, so an
unmonitored artist in a selection stays unmonitored; it has no sheet to say otherwise.
