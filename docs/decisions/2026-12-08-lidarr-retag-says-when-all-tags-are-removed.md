---
date: 2026-12-08
title: "The Lidarr retag confirmation says when the server removes every tag first (#506)"
---

With `scrubAudioTags` on, `RetagFiles` removes all tags of a file before writing Lidarr's own. Tried on throwaway containers of 2.0.7.3849 and 3.1.6.5079 with generated FLAC and MP3 files carrying a comment, a composer and a tag of their own (removed afterwards): with the setting off all three stayed, with it on all three were gone, and `GET retag` listed none of them in either case. The retag is still offered, because it is what the server is set to do, but the confirmation says so. The app reads `GET config/metadataprovider` before the confirmation of a retag and only reads it: `true` adds the warning, `false` adds nothing, and a failed read or an answer without that boolean says that the app could not tell. It is read again after the answer, and if it now calls for a warning that was not shown, the app asks again before sending. This applies to the retag preview of an artist and of an album, the only place the app sends a retag.
