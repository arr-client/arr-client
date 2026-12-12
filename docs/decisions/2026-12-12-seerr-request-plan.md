---
date: 2026-12-12
title: "The Seerr request form (#605) says what the account's rights do, and says that Radarr or Sonarr gets the request only if one is set up"
---

Seerr approves a request when it is made if the account is an administrator or has MANAGE_REQUESTS or the matching auto-approve right (AUTO_APPROVE, AUTO_APPROVE_MOVIE or AUTO_APPROVE_TV, and the 4K versions). The bit values and the rule are the same in Overseerr 1.35.0, Jellyseerr 2.7.3 and Seerr 3.5.2.

- The form shows one of two sentences before sending: "Approved at once. Seerr passes it on to Radarr if one is set up." (Sonarr for a series; the 4K request uses the same words), or "Waits for a manager to approve it. Nothing is sent to Radarr or Sonarr until then."
- Why "if one is set up": Seerr sets the status from the account's rights alone. The app does not read the server list (`settings/radarr`, `settings/sonarr` are configuration and are not allow-listed), so it cannot know whether a default Radarr, Sonarr or 4K server exists. A claim that the request is sent would be false on a Seerr without one.
- After sending, the message is worded from the status of the 201 answer: pending, approved, approved with the title being processed, or any other status ("The server did not say whether it is approved"). The app never says approved unless the server did.
- The auto-approve rights are four new permissions (`autoApproveMovies`, `autoApproveSeries`, `autoApprove4kMovies`, `autoApprove4kSeries`), derived from the bits and from administrator and MANAGE_REQUESTS. They do not depend on whether 4K is enabled on the server.
- Verified on a throwaway Seerr 3.5.2 with Jellyfin and one Radarr: an administrator's request came back with status 2 and the movie was added to Radarr; a member's came back with status 1 and Radarr had nothing. Recorded as `request_created_admin.json` and `request_created_user.json`.
- Not run: Sonarr, 4K, Overseerr and Jellyseerr. Series and 4K are covered by tests on edited copies of recorded answers, labelled so in their names.
