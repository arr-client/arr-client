## Bazarr: how long the writes take (#543)

The app waits up to 5 minutes for `PATCH {movies,episodes}/subtitles`, `POST providers/*` and `PATCH subtitles`, and 2 minutes for the manual
provider read. Those limits came from reading Bazarr's source.

**Measured on 2026-12-10 (UTC), with a local provider only** (the round above: Bazarr's `embeddedsubtitles`, a 2-minute silent video, no network).
**Bazarr 1.6.2 does not do the work inside the request**: it queues a job and answers `204` in 2 to 20 ms, and the job was done within 0.4 to 0.9 s.
**Bazarr 1.5.0 does the work inside the request.** So only 1.5.0 can reach the limits, and nothing here is near them:

| Request | 1.6.2 answer | 1.6.2 job done | 1.5.0 answer |
|---|---|---|---|
| Automatic search that finds (one episode) | 6 ms | about 0.8 s | 448 ms |
| Automatic search that finds nothing | 2 to 4 ms | 0.2 to 0.6 s | 72 to 104 ms |
| Download of one candidate; again, replacing | 3 to 6 ms | 0.6 to 0.85 s | 324 to 397 ms |
| Synchronization of a subtitle file | 4 ms | 0.65 s | 177 ms |
| Blacklist add (deletes the file); delete of a file | 16 to 19 ms | 0.02 to 0.65 s | 18 to 91 ms |
| Manual search (a read) | 59 to 106 ms | | 61 to 79 ms |

**Not measured, because no real provider was reachable**: the unticked lines below. A real provider's search, with three or more providers, and a
sync of a feature-length video are what can come near a limit; write the seconds beside each line, with the Bazarr version and the date. Raise a limit
if one run reaches 80% of it.

- [ ] **Automatic search of one movie and one episode** with three or more real providers: seconds [ ].
- [ ] **Download of one chosen candidate** from the manual search of a real provider: seconds [ ].
- [ ] **Synchronization of a subtitle file** of a feature-length video: seconds [ ].
- [ ] **Leaving the screen while it waits.** Start a search, go back at once, return after a minute:
  the item shows the request as sent or as with no answer, and nothing was sent twice (Bazarr's
  History shows one search).
- [ ] **A request that outlasts its limit** (stop Bazarr's network or block the provider): the message
  says there was no answer, that the request may still be running and was not sent again, and
  **Refresh** shows the real state. TalkBack reads the waiting text: [ ].
