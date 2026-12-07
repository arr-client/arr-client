---
date: 2026-12-07
title: "Overlapping sign-ins keep the newer failure, and a queued write after an edit to an API key is unreachable"
---

Session sign-in edge cases after overlapping sign-ins (#58). The failed-sign-in record stays one per instance in `SharedSignIns`, but each entry now carries an order number, and a sign-in that ends neither removes nor overwrites a record of other settings that was written after it began, so a late old-address sign-in cannot clear the hold on a newer failed one (a record of the same settings, or an older one, is still replaced as before). A sign-in found on the send path after an edit to an API key or no authentication returns `Unreachable` instead of throwing `StateError`; a direct `login()` still throws.
