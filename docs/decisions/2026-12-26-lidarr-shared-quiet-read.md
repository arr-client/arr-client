---
date: 2026-12-26
title: "Lidarr uses the shared quiet read widgets (#870)"
---

Lidarr had its own quiet failed-read widgets next to the shared `QuietReadFailure`, `QuietStaleNotice` and `StateScaffold.quietStale` that Readarr uses. Lidarr now uses the shared ones and its own copy is gone.

- **Lead line.** An optional lead stays, as `heading` on `QuietReadFailure` and as `headingOf` on `QuietStaleNotice` (`quietHeadingOf` on `StateScaffold`). Lidarr passes its lead per failure kind: sign-in rejected, account not allowed, local network not allowed, server not reached, and its plain lead for any other failure. Readarr passes none and is unchanged.
- **Icon.** The icon is the shared one by failure kind (cloud off for unreachable, lock for sign-in, block for forbidden, info otherwise); Lidarr no longer always shows a cloud. It stays in the muted colour, with words, and out of the screen reader.
- **Saved-copy text.** It lives in the shared UI strings: the line under the read-at stamp is the shared "Changes and searches wait until this is read again." Lidarr's own saved-copy string is removed.
- **No bar.** While saved data is read again with no failure Lidarr still shows only the stamp and the line, no progress bar, as in the 2026-12-24 decision. The shared notice shows a bar by default (Readarr keeps it); `QuietStaleNotice.rereadBar` and `StateScaffold.quietRereadBar` turn it off and Lidarr does.
- **Device check.** The existing step "Old or failed read on the artist and album pages" in `docs/release-checks/lidarr-screens-device-checklist.md` covers the changed visuals; its wording now names the shared saved-copy line, the icon by kind, Retry at the start edge and the absence of a bar. No box was added or ticked.
- **Retry.** Retry sits at the start edge like Readarr's, 48 dp, with the section labels (Retry albums, Retry tracks, Retry history) kept.
- **Tests.** The Lidarr tests keep every guard (stale stamp, Retry, wording per failure kind, muted colour, live region, 320 dp and 200 and 300% text); they find the lead as part of the one announced text and the icon inside the shared failure widget. Shared tests check `quietHeadingOf` reaches the notice and that `quietRereadBar` and `rereadBar` control the bar; a Lidarr test pins no bar in the notice while saved data is read again with no failure, another that Forbidden shows the forbidden lead and not the sign-in line, another that an unreachable server shows the cloud. Dropping the heading, or turning the bar on for Lidarr, fails them.
- **Not run.** Nothing on a device or with TalkBack.
