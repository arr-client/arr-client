---
date: 2026-12-12
title: "Seerr Approve and Retry ask first and say what the server answered (#606)"
---

## Decision

- Approve and Retry ask before they send. The dialog names the title, 4K, the season set of a series and the requester, and says the request is sent to Radarr (a film) or Sonarr (a series) now, which will add the title and search for it. Retry also says the request failed before; the request list does not say why, so the app does not.
- Decline and Delete keep their dialogs. Approve and Retry are not styled as destructive.
- Before sending, the app reads the request list again. If the request is no longer waiting (or, for Retry, no longer failed), is gone, or the list cannot be read, nothing is sent and the app says which.
- The answer of approve, decline and retry is read for its status. "Approved ... Seerr is sending it to Radarr" is said only for the approved status, "Declined" only for the declined status; any other status is shown as the server gave it. The recorded 3.5.2 retry answer carries the failed status, so a retry that fails at once is shown as failed.
- A 409 says the request is no longer waiting for approval, a 404 that it is gone, a 401 or 403 that the account may not do this, and the list is read again. After a 409 or an unknown outcome the status found in that read is named. An unknown outcome is never repeated by the app.
- A second tap while the dialog is open or the write is on its way does nothing.

## Not done here

- The quality profile and server name of a request are not shown: no recorded answer carries `profileName`, and fixtures are never hand-written. Nothing is said where the server does not say it.
- The recheck before sending is the list read, not `GET request/{id}`, which is not on the allow-list. The server's own 409 is the last guard.
- The recheck re-reads only the pages already loaded, so a request that moved to a later page after new requests arrived may read as gone. That fails safe: nothing is sent, the message may be wrong, and the user refreshes the list.
- Nothing was run against a real Seerr in this change; the fixtures are the existing 3.5.2 recordings.
