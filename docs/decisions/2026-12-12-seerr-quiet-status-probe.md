---
date: 2026-12-12
title: "The Seerr probe reads status without the update check, and again plainly where refused (#619)"
---

Measured on throwaway containers of Seerr 3.5.2, Jellyseerr 2.7.3 and Overseerr 1.35.0 started with `--network none` (removed afterwards), reading `GET /api/v1/status` from inside each container. Bare `status` took 5.2 to 5.3 s on all three, because the server waits for GitHub before it answers. With `checkUpdateAvailable=false` Seerr 3.5.2 answered in 85 ms and left out `updateAvailable` and `commitsBehind`. Jellyseerr 2.7.3 and Overseerr 1.35.0 validate the query against their API description and answer 400 `Unknown query parameter 'checkUpdateAvailable'` in about 85 ms. So an old server does not ignore the parameter; it refuses it.

The probe therefore sends `status?checkUpdateAvailable=false` first. Only a refusal classed as Validation (a 400 or 422 that is not "Invalid Hostname") makes it read bare `status` once. Every other failure (wrong key, wrong path, an HTML page, a closed port, a timeout) is returned as before, with no second read. The allow-list permits `status` bare, or with exactly `checkUpdateAvailable=false`.

- Version table, unchanged: major 0 or 1 is Overseerr (minimum 1.34, tested 1.35.0), 2 is Jellyseerr (2.0, 2.7.3), 3 and later Seerr (3.0, 3.5.2); a development build is accepted. The message of an old server names the minimum of its own product through `ModuleDescriptor.minimumFor`.
- Cost: Jellyseerr and Overseerr, which contact GitHub whatever is asked, get one extra read that fails in about 85 ms. They still wait for GitHub on the plain read; nothing in their API avoids it.
