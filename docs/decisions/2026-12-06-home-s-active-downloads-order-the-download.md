---
date: 2026-12-06
title: "Home's Active downloads order, the download problem notifications and the badge all read `QueueEf..."
---

Home's Active downloads order, the download problem notifications and the badge all read `QueueEffect.of` and `QueueEffect.severityOf` (#364): only entries that need attention rank first or notify, a download the client stalls with messages (status warning) notifies as a warning, a failed or failing one as an error, and a transfer that merely carries a server warning severity (purple on its row) neither ranks first nor notifies. `severityOf` now returns error for a failed or failed-pending tracked state, so such a row reads Error, not Warning. #302 was already fixed by #332 (stale badge hidden, one warning rule, early sort pick kept).
