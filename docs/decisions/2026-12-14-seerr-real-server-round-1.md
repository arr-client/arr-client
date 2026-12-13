---
date: 2026-12-14
title: "Seerr and Jellyseerr are partly verified after one adapter-level round on real servers; Overseerr stays unverified (#607)"
---

Round 1 ran the app's own adapters (sign-in, probe, discovery, destinations, request form plan, requests, board, health, notification engine) against throwaway containers of Seerr 3.5.2 and Jellyseerr 2.7.3, each linked to a Jellyfin 10.11.11, two Radarr (one as the 4K server) and a Sonarr, with TMDB reachable. The harness is committed under `packages/modules/seerr/test/real_server` and is skipped unless `SEERR_ROUND` names a configuration file, so CI never needs a server. The results are in `docs/release-checks.md` (Seerr against real servers).

- Seerr 3.5.2 and Jellyseerr 2.7.3 move from Unverified to Partly verified in the matrix, the supported versions and the README. Partly, because no screen, phone or TalkBack was run, nothing was downloaded, and a stopped Radarr was not reported as unreachable by either server within the run.
- Overseerr 1.35.0 stays Unverified: its setup needs a Plex account, so only its probe ran, and its version table was run against a stand-in. The decision to treat it as best effort is unchanged.
- No defect of the app was found and no issue was filed. Jellyseerr 2.7.3 differs from Seerr 3.5.2 (it answers `200` to a repeated or reversed approve or decline and to a retry of a request that has not failed, and lets a member delete requests Seerr refuses). The app already names the status the server returned and reads the list again, so no change was made; the contract tests now record both behaviours from real recordings.
- Recorded fixtures: 44 of Jellyseerr 2.7.3 and 7 of Seerr 3.5.2, made with `tool/sanitize_fixture.dart`. Two fixed Seerr texts (`Only failed requests can be retried.`, `Issue not found.`) were added to the closed allow list, with a test; every other message is still replaced.
- The device checklist for Seerr in `docs/release-checks.md` is left unticked for the owner. Release notes come with the release.
