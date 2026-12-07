---
date: 2026-12-06
title: "Answer size is limited in the shared client (#229)"
---

Answer size is limited in the shared client (#229). `InstanceHttpClient` reads the body as a stream and counts the bytes as they arrive (after decompression, chunked or not), refuses at once a `Content-Length` over the limit, and stops the download as soon as the count passes it. The limit is `ServiceRequest.maxBytes`: 64 MiB for API answers (`ResponseLimit.api`; several thousand library items with seasons and images come to tens of MB, so this blocks no real library but not a hostile server), 20 MiB for artwork (`ResponseLimit.artwork`, the limit the public-artwork client already had) and 512 MiB for files such as logs, backups and exports (`ResponseLimit.file`; nothing uses it yet). Over the limit a read fails as `MalformedResponse` (an unreadable answer, the existing label) and a write as `OutcomeUnknown` (it may have been done); it is not retried. A limit is exact: a body of that many bytes passes
