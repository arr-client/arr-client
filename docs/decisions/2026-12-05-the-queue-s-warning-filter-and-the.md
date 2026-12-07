---
date: 2026-12-05
title: "The queue's Warning filter and the Activity badge use one rule, `QueueEffect.needsAttention` (#302)"
---

The queue's Warning filter and the Activity badge use one rule, `QueueEffect.needsAttention` (#302): import blocked, failed or failing, or a pending import with a warning or error. A transfer that is downloading is purple whatever its severity, so it is neither in the filter nor in the badge (this drops the old filter match on `status == warning` and on any warning or error severity). The badge turns red when a counted entry has severity error, orange otherwise. The badge counts only instances whose last read succeeded and is hidden when every instance is stale, because a cached count after a failed read can be wrong. A sort picked before the saved order has been read is kept; the saved order is stored under its own key (`queue`) per profile, so no other view's order is overwritten. A collapsed cell of several episodes of one show in the week grid opens the series (by the slot's series id) rather than its first episode
