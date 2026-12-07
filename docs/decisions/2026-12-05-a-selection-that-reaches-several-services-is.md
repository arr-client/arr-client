---
date: 2026-12-05
title: "A selection that reaches several services is never reduced silently (#295, #325)"
---

A selection that reaches several services is never reduced silently (#295, #325). Wanted "Monitor selected" and the bulk edit confirm with one line per service (how many items go to which service), list the items of a service that cannot do the action as "not supported by X, not sent" and do not send them, then send one request per service, each through its own capability and allow-list, one after the other and never retried. The result names each service: accepted, failed, or outcome unknown (an unknown outcome reads that service again). Items that were not sent stay selected; items that were sent leave the selection whatever the answer, so the result is the only place that says which service did not accept. Quality profile and tags are service specific ids, so a bulk edit of titles of several services does not offer them. The library still lets the user pick titles of one service only; the several-service path is what the action does if it is handed titles of several services
