---
date: 2026-12-09
title: "Bazarr writes say what they do to files and provider limits (#542)"
---

## Decision

- Synchronize says that the subtitle file is changed in place on the server, that no copy is kept and that it cannot be undone. Once taken, the app says "requested", never "done".
- Download of a chosen candidate asks first when a file of the same language, forced and hearing-impaired flags is listed, or when the list of files is not known (not read, failed or old), and says it may replace the file. When the list is not known the dialog says it could not check, and never claims a file exists. With no such file listed there is no extra step.
- The title screen carries one line saying that every provider is asked, that some providers limit searches and downloads per day, and that the app searches only when asked, once. Search and download, and Search providers, stay one tap, as they replace nothing.
- Every write stays one-shot: an unknown outcome is never repeated by the app.

**Note, 2026-12-10 (the real-server round of #554).** "As they replace nothing" is too strong for a search. In the round an automatic search for a language with no file wrote a new subtitle file. The round did not try a search for a language that already has a file, so it did not show whether a search can replace one; the wording stays "may" and the app asks only before a download.

## Known gap

The check is the app's own, on the languages Bazarr listed. Bazarr identifies a file by name, where forced wins over hearing-impaired, so a candidate that Bazarr detects as hearing-impaired can be saved as `.hi`, and with Bazarr's single-language setting a download replaces the one file. So "no extra step" is not a guarantee that nothing is replaced, and the wording stays "may".

## Not done here

The timeout of these writes is story #543. Nothing was run against a real server; the tests use the recorded fixtures and fakes.
