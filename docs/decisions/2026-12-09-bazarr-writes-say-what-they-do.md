---
date: 2026-12-09
title: "Bazarr writes say what they do to files and provider limits (#542)"
---

## Decision

- Synchronize says that the subtitle file is changed in place on the server, that no copy is kept and that it cannot be undone. Once taken, the app says "requested", never "done".
- Download of a chosen candidate asks first when a file of the same language, forced and hearing-impaired flags is listed, or when the list of files is not known, and says it may replace the file. With no such file there is no extra step.
- The title screen carries one line saying that every provider is asked, that some providers limit searches and downloads per day, and that the app searches only when asked, once. Search and download, and Search providers, stay one tap, as they replace nothing.
- Every write stays one-shot: an unknown outcome is never repeated by the app.

## Not done here

The timeout of these writes is story #543. Nothing was run against a real server; the tests use the recorded fixtures and fakes.
