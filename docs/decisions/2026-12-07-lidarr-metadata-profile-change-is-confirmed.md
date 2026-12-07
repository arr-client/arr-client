---
date: 2026-12-07
title: "Changing the metadata profile of an artist asks first, naming what Lidarr removes (#427)"
---

Lidarr 2.0.7.3849 and 3.1.6.5079 remove, at once, the albums without files that a new metadata profile does not
allow (the built-in "None" keeps only albums with files). Changing the profile back does not restore them, and a
refresh brings them back with default monitoring, not the monitoring they had. This is Lidarr's behaviour; the
defect was that the edit sheet sent the change without saying so.

- "None" stays offered: it is a profile the person made or kept on the server, and hiding a server's profile
  would be the app deciding for them. The profile list is not read for which album types it allows, so the
  warning is for every change of the metadata profile of an artist, not only for "None".
- Saving an artist edit that changes the metadata profile first shows "Change the metadata profile?" with the
  consequence (albums the profile does not include are removed unless they have files; changing back does not
  bring them back; their monitoring is lost) and the name of the new profile. "Keep editing" returns to the
  sheet with nothing sent; "Change profile" sends the edit.
- An edit that does not change the metadata profile, and the edit of an author, ask nothing.
- The request is unchanged.
