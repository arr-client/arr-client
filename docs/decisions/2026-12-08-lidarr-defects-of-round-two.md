---
date: 2026-12-08
title: "An album added with a new artist and monitor None keeps the artist monitored; many artist links fold away; Status shows only what the server reports (#450, #451, #453, #454)"
---

**The album and its new artist (#450).** Lidarr 2.0.7.3849 and 3.1.6.5079 turn an artist added with
`addOptions.monitor` `none` into an unmonitored artist, whatever `monitored` says, and then leave the chosen
album out of `wanted/missing`. Checked by hand on throwaway containers of both versions (removed afterwards;
no fixture was recorded, since the app reads nothing new):

- With `albumsToMonitor` set, only that album of the artist ends monitored, for `all`, `future`, `missing`
  and `none` alike (1 of 10 each on 3.1.6.5079). So when the choice is None, the artist is sent with
  `monitor: "future"`, which changes no album and keeps the artist monitored.
- None also sends `monitorNewItems: "none"`, so the now monitored artist does not take later releases.
- Without a `foreignAlbumId` there is nothing to name, and None is sent as chosen.
- An artist added on its own with None is sent as chosen.
- This corrects `2026-12-07-lidarr-new-artist-album-stays-monitored`: the monitor option does not decide
  the other albums of the artist.

**Links (#451).** Up to six links are shown as before. More than six are behind one **Show N links** button,
N being how many there are. Links of one name also show their site, and a number when the site is the
same too.

**Unmapped folders (#453).** A root folder record without `unmappedFolders` has an unknown count, not zero,
and the Status page says nothing about it.

**Package (#454).** A markdown link in the package version or author reads as its text. A target that is
`http` or `https` with a host has an open button, through the same helper as the health help pages; any
other target is not offered.
