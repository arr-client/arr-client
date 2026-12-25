## Bazarr against real servers

Verdict of round 1: **no crash, no data lost and no defect of the app's requests on Bazarr 1.6.2 and 1.5.0, the minimum. Two of the app's
documents were wrong and are corrected here, and one gap was filed ([#569](https://github.com/arr-client/arr-client/issues/569)).** Bazarr is
**partly verified**: this round ran the app's adapters against two real Bazarr servers with a local subtitle provider; it opened no screen, used no
phone and reached **no real subtitle provider**. A subtitle was found, downloaded, replaced, synchronized, blacklisted and deleted, but only from the
track that was inside a made-up video, never from a provider's website.

Date: 2026-12-10, from about 13:45 to 14:30 UTC (the container clock). **How it was run**: no emulator and no APK. The app's own code ran in throwaway
Dart tests (not committed): the app's real HTTP client (`InstanceHttpClient`, the `X-API-KEY` header), into the real `probeBazarr`,
`BazarrSubtitleProvider` (`summary`, `browseSeries`, `browseMovies`, `browseEpisodes`, `wanted`, `history`, `blacklist`, `titleHistory`, `forMedia`,
`autoSearch`, `manualSearch`, `download`, `sync`, `delete`, `addToBlacklist`, `removeFromBlacklist`), `BazarrSystemAdapter` (status, scheduled tasks,
jobs, updates, events, health) and the module's own readers of providers and language profiles, with the Browse and Wanted view functions
(`coverageOf`, `wantedKindOf`) applied to what they returned. The requests did not pass the module's allow-list client, which has its own tests; no
screen, no confirmation dialog and no request mark of a title ran. Code under test: main at **f6785d64**. Setting Bazarr up, the upload of a
subtitle (history action 4), the check of what was on the disk, and the recording of fixtures were plain requests and `docker exec`, not the app.

Servers, all throwaway containers:

- **Bazarr 1.6.2** (`lscr.io/linuxserver/bazarr:v1.6.2-ls374`), the tested version, and **Bazarr 1.5.0** (`docker.io/linuxserver/bazarr:1.5.0`,
  package `v1.5.0-ls285`), the minimum. A third, **1.4.5** (`docker.io/linuxserver/bazarr:1.4.5`), only to be refused. No other version was run, and no
  1.5.1 to 1.5.x.
- **Sonarr 4.0.20.3014** and **Radarr 7.0.3.10918** (`7.0.3.10918-ls328`), one of each, linked to both Bazarrs, on one shared media volume.
- Content made for the round, with `ffmpeg` inside the Bazarr container: a series *Pioneer One* with three episodes (two with an English subtitle
  track inside the video, one without), a series *The Simpsons* with 59 episodes in three seasons (all without a subtitle), the films *Night of the
  Living Dead* (an embedded track) and *Metropolis* (none). Each is a 64 by 48 black video with a silent audio track. Bazarr ignored a video with no
  audio track and one of 2 KB, so those were made again.
- **Providers.** The only provider that could work was Bazarr's own `embeddedsubtitles`, which reads the track inside the video; it needs no network.
  "Use embedded subtitles" was turned off so that a video with an English track still counts as missing it. `podnapisi` was turned on as well and could
  not be reached (the containers have no name resolution), which made a throttled provider on 1.5.0. **No real provider was reached and no subtitle
  site was contacted.**
- Language profiles made for the round: *English* (en) and *French and English* (fr; en, hearing impaired). *Pioneer One* and *The Simpsons* have the
  first, *Night of the Living Dead* the second, *Metropolis* none.
- A quirk of the stack, not of the app: Bazarr 1.6.2 wrote `hostname: .inf` into a fresh config, which YAML reads as a number, and refused every
  settings change until the line was edited by hand. 1.5.0 did not.

Containers, volumes, the network and the scratch files were removed afterwards.

### Results

"1.6.2" is Bazarr 1.6.2 and "1.5.0" is Bazarr 1.5.0. **Answer** is how long the app's request took to be answered; **done** is when Bazarr's job
list showed nothing pending (1.6.2) or, on 1.5.0, which has no job list, a wait of 3 seconds that is not a measurement.

| Area | Check | Versions | Result |
|---|---|---|---|
| Connect | `probe`: version, not newer than tested | 1.6.2, 1.5.0 | Pass: 1.6.2 and 1.5.0 accepted |
| Connect | A wrong API key; a closed port; a wrong sub-path (`/bazarr`); Sonarr's port | both | Pass: `AuthFailed`, `Unreachable`, `ProxyInterception` (Bazarr answers any path with its page), and `AuthFailed` for Sonarr (a wrong-service answer was not reached) |
| Connect | Bazarr 1.4.5 with the minimum at 1.5 | 1.4.5 | Pass: `UnsupportedVersion` |
| Home | `summary`: wanted movies and episodes from one-row reads; the versions of Sonarr and Radarr Bazarr reports | both | Pass: 1 movie, 62 episodes on 1.6.2 (60 on 1.5.0, which counted the two tracks inside *Pioneer One* as present); with Sonarr and Radarr stopped, Bazarr reports their versions as `unknown` and the app shows none |
| Browse | Series and movies with their states | both | Pass: *Pioneer One* Missing 3 (1.6.2) or 1 (1.5.0), 3 files; *The Simpsons* Missing 59, 59 files; *Metropolis* No language profile (`hasProfile` false); *Night of the Living Dead* Missing 2 (fr, en hearing impaired); episodes of a series with their missing language |
| Wanted | Totals and paging | both | Pass: 62 episodes (1.6.2) read as a first page of 50 and a second of 12, 60 (1.5.0) as 50 and 10; 1 movie; each row Missing |
| Search | **Automatic** search of one episode with a track Bazarr can extract (`PATCH episodes/subtitles`) | both | Pass: **found, downloaded and written** (`Pioneer One - S01E02.en.srt` appeared). 1.6.2: answer 6 ms, file on disk about 0.8 s later. 1.5.0: answer 448 ms, the work done in the request |
| Search | Automatic search where nothing can be found: an episode with no track, a Simpsons episode, a movie missing French | both | Pass: answered Ok at once (1.6.2: 2 to 4 ms; 1.5.0: 72 to 104 ms) and nothing appeared. **The throwaway has no real provider**, so "nothing found" is not a finding about a provider |
| Search | The answer to a request for a thing Bazarr rejects: a movie it does not hold, a language it does not know (`zz`) | both | **Differs.** 1.5.0: `404` "Movie not found" and `500`, at once. 1.6.2: **`204` as if sent**, and the job then **failed** in Bazarr's queue (`None is not a valid language`). Filed as [#569](https://github.com/arr-client/arr-client/issues/569) |
| Manual search | `providers/episodes` and `providers/movies` | both | Pass: one candidate for an episode with a track (`embeddedsubtitles`, English, score 100, matches `hash`), none for an episode without one; for the movie whose track is not hearing impaired 1.5.0 offered one and 1.6.2 none; 59 to 105 ms |
| Download | One chosen candidate (`POST providers/episodes`) | both | Pass: file written. 1.6.2: answer 3 to 6 ms, done in 0.6 to 0.8 s. 1.5.0: answer 324 to 397 ms |
| Download | The same candidate again, which replaces the file | both | Pass: one file, a second history row. 1.6.2: 4 ms, done in 0.8 s. 1.5.0: 327 ms |
| Download | A candidate whose token Bazarr no longer holds | both | **Differs.** 1.5.0: `500` at once. 1.6.2: `204`, then a failed job (`Subtitle not found in cache (expired or invalid ID)`); nothing was written. See [#569](https://github.com/arr-client/arr-client/issues/569) |
| Sync | `PATCH subtitles?action=sync` of the downloaded file | both | Pass: 1.6.2 answer 4 ms, done in 0.65 s; 1.5.0 answer 177 ms. History row: "synchronization ended with an offset of 0 seconds and a framerate scale factor of 1.00" (a dummy file) |
| Sync, delete | A path Bazarr does not hold | both | `500`, "Subtitles file not found. Path mapping issue?" (sync) and "Subtitles file not found or permission issue." (delete), at once on both |
| Delete | The downloaded file | both | Pass: the file left the disk, a Deleted event; 16 to 18 ms. A second delete of it: `500` as above |
| Blacklist | Add one from a download row | both | Pass: **the file was deleted from the disk**, the entry listed, every download row with the same subtitle id turned Blacklisted (four rows here), a Deleted event added. 1.6.2 answered in 19 ms and finished in 0.65 s, 1.5.0 answered in 91 ms |
| Blacklist | Add the same one again | both | `500` "Subtitles file not found or permission issue."; no second row |
| Blacklist | Add one whose file was removed behind Bazarr | 1.5.0 | **`500`, and the row was written anyway**: the blacklist listed the entry and its rows read Blacklisted, with the file already gone. The app reads the history again after any answer for this reason |
| Blacklist | The same | 1.6.2 | `500`, **nothing written**: the blacklist stayed empty |
| Blacklist | Remove one; remove it again | both | Pass: `204`. The repeat also answered `204` (nothing to remove is not an error); the entry left and the rows read Blacklisted no more |
| History | Events read, with their kinds | both | Pass: Deleted (0), Downloaded (1), Downloaded by hand (2), **Uploaded (4)** and Synchronized (5), each worded by Bazarr's own description; none read as Other. Action 4 came from a subtitle uploaded with a plain request, as the app cannot upload; 3 (upgraded) and 6 (translated) were **not** produced |
| History | A title's own history (the last 10) | both | Pass: only that episode's events |
| Providers | Statuses | both | Pass: `embeddedsubtitles` Good. On 1.5.0 `podnapisi` **Throttled, ConnectionError, "in 9 minutes"**, read as throttled and listed first. On 1.6.2 `podnapisi` never appeared in the list and was never tried (not understood) |
| Profiles | The language profiles | both | Pass: two, with hearing impaired and forced as flags, the cutoff as null |
| System | Status, scheduled tasks (12), updates, events | both | Pass: versions, database and Python; "every 60 minutes", "in 55 minutes"; the updates list (5 on 1.6.2, 6 on 1.5.0, where the installed version is not in Bazarr's list); the log (12 lines on 1.6.2, 6 on 1.5.0), and the warnings and errors filter with Sonarr stopped ("SignalR client for Sonarr connection as been lost") |
| System | Jobs (1.5.0 has none) | both | Pass: 1.6.2 at least 8 jobs with their states (including failed ones); 1.5.0 `system/jobs` answered no jobs, as the app expects |
| Health | `health` | both | Pass: none, also after Sonarr and Radarr were stopped and a health check was asked for (Bazarr reported no problem within the minute waited), so **a row with a health problem was not seen** |
| Secrets | The app's diagnostic log after a wrong-key read and a good one | 1.6.2, 1.5.0 | Pass: one and two entries, holding neither the key, nor the wrong key, nor the address |

Defects of this round, ranked (data loss, wrong data, crash, missing feature, cosmetic): **none in the app's requests.** Two documents were wrong and are
fixed here, and one gap was filed:

1. **Bazarr 1.6.2 does not do the work before it answers.** The wiki, the parity document and the section below said that a search, a download or a
   synchronization is done inside the request and may take minutes. On 1.6.2 every one of them was queued and answered in 2 to 20 ms; the work
   finished within a second. The five-minute limit is still right for 1.5.0 (which does the work inside the request, in 0.1 to 0.5 s here) and as a
   safe limit, but it has not been reached by anything yet. The documents now say what was seen.
2. **A queued job that fails was not shown anywhere in the app**, so on 1.6.2 an accepted request could end as failed without a word
   ([#569](https://github.com/arr-client/arr-client/issues/569), fixed in #571: the Tasks screen lists the last failed and completed jobs). The message "Search request sent to {name}." is true: Bazarr took it.
3. **1.5.0 writes the blacklist row before it deletes the file**, so a refused add (`500`) can leave the entry. The app already reads again after any
   answer; this round saw the row.

### Not run in round 1

- **Every screen, the release build and any device**: this round ran adapters, not widgets. Nothing was looked at: not the Subtitles page and its tabs, the
  Browse and Wanted boards, the title and search screens, the confirmations, the Bazarr service page (its Home tile no longer applies, discovery-first slice 6), the providers and profiles
  screens, nothing at 200% or 300% text, in a dark theme or with TalkBack.
- **A real provider**: no subtitle came from a provider's website. Not run: a search that finds on a real provider, a score that differs from 100, a
  provider's daily limit, a throttle for `TooManyRequests`, an account that fails, an anti-captcha, the wording of a provider's error in a search, and
  the unknown outcome of a search that goes on for minutes.
- **The timings that matter**: whether a search with three or more real providers, a download from a real provider or a sync of a feature-length video
  stays below the limits of 5 and 2 minutes. The figures above are of a local provider and a 2-minute silent video.
- **History actions 3 (upgraded) and 6 (translated)**, and Extracted (7). Upgrading needs a better candidate; translating sends the text to an outside
  service and was not tried.
- **A health problem** in Bazarr's own list, and a throttled provider on 1.6.2.
- **Connect and failures**: HTTPS, a self-signed or changed certificate, basic authentication, a reverse proxy with a sub-path set in Bazarr, a slow or
  cut answer (an answer lost after the work), a restart during a write, a locked database.
- **Versions**: 1.0 to 1.4.4, 1.5.1 onward and anything after 1.6.2. 1.4.5 was only refused.
- **Scale**: hundreds of titles, a wanted list of thousands, and a log of megabytes.
- **Notifications**: Bazarr gives none.
- **What the app does not offer**: Bazarr's settings, providers' accounts, language profiles, translating and extracting, which were done
  by hand or not at all.

What only a person or a device can check (a physical phone, TalkBack, real providers, the release-key update path) is, as for the other services, not
claimed by anything in this section ([the list](sonarr-against-real-servers-t082.md#sonarr-what-is-left-for-the-owner)).
