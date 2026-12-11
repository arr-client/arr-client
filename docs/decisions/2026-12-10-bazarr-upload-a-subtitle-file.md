---
date: 2026-12-10
title: "Bazarr: upload one subtitle file from the phone, after a confirmation, sent once; translate and extract stay out"
---

Issue #553. Owner decision: the app may **upload** a subtitle file. It does not translate and does not extract an embedded
track. Translate sends the subtitle text to an outside translation service chosen in Bazarr, with its own cost and
privacy; the owner did not accept that, so `PATCH subtitles` with `action=translate` or `action=extract` stays unlisted
and refused by the allow-list (a test says so). The in-place edits of `PATCH subtitles` stay out as before.

What Bazarr does, read in its source (public, untrusted, not run, v1.6.2 and v1.5.0) and checked on a throwaway Bazarr
1.6.2 and 1.5.0, each with one episode and one film made for the round:

- `POST {episodes,movies}/subtitles` takes the ids in the query (`seriesid` and `episodeid`, or `radarrid`) and a multipart
  form of `language` (the code), `forced`, `hi` and `file`. **`forced` and `hi` are compared with the lower-case text
  `true`**: `True` is read as false without a word (checked: a request with `True` saved an unflagged file). The app sends
  `true` and `false` and the allow-list accepts nothing else for this request. The other writes of the module keep the
  capital form their own endpoints take.
- Bazarr takes a file whose name ends in `.srt`, `.sub`, `.smi`, `.txt`, `.ssa`, `.ass`, `.mpl` or `.vtt` in any case
  (checked with `.SRT`). Any other ending answers `500` with `{"message": "Internal Server Error"}` on both versions
  (checked with `.exe`), so the app never sends one.
- The file is written next to the video and named by Bazarr from the video, the language and the flags (`name.nl.srt`,
  `name.fr.forced.srt`). When forced and hearing impaired are both set, forced wins in the name (checked on both
  versions). An existing file of the same name is **replaced** (checked: `en.srt` took the new text). With Bazarr's
  single-language setting a file of the same language may be replaced under another name, and Bazarr may also name a file
  `.hi` when its content looks hearing impaired (checked on 1.6.2: a file of random bytes saved with `.en.hi.srt`). So the
  confirmation says "replaces" only for a file of the same language and flags that the list shows, and the known gap
  stays: no question is not a guarantee.
- **The content is not checked by the app and not reliably by Bazarr.** 1.6.2 saved a file of random bytes with a valid
  ending and answered `204`; 1.5.0 answered `204` and saved nothing. The confirmation says that Bazarr can answer yes and
  save nothing and asks to check the list of files afterwards.
- 1.6.2 queues an upload as a job (`Uploading <file name>`), answers `204` in 8 to 82 ms and finishes within about a
  second; 1.5.0 does the work inside the request (83 to 101 ms). A language Bazarr does not know (`zz`, or empty) answers `204`
  on 1.6.2 and the job then fails (`None is not a valid language`), as in #569; on 1.5.0 it answers `500`
  `{"message": "Internal Server Error"}`. A video that is not at the path Bazarr holds answers `500` with the text `Episode file
  not found. Path mapping issue?` (`Movie file ...` for a film) on both versions; an unknown id answers `404` with
  `Episode not found` or `Movie not found`. The `409` with `Unable to save subtitles file. Permission or path mapping issue?`
  is in the source of both versions; **it could not be provoked**: with the folder made read-only both versions answered
  `204` and saved nothing, so its text is known from the source only and no recording of it exists.

The app:

- A button **Upload subtitle file** is on the title screen of a movie and of an episode (not of a whole series), under the
  files, with one line saying that Bazarr saves the file next to the video and that the app does not keep it. It is off
  while a request to that title is under way or the title is shown from old data, as the other writes are.
- A file picker, limited to the endings above, opens first. The app cannot rely on Android to filter by ending (few of
  these endings have a registered type), so the picker offers the endings, the types Android knows for them and the plain
  `application/octet-stream` and `text/*`, and the app checks the name again after the choice: another ending is refused
  with a message, nothing is sent. An empty file and a file above 10 MB (far more than any subtitle; Bazarr states no limit)
  are refused the same way.
- Then a dialog asks for the language, from the languages Bazarr has turned on (`GET system/languages`, a new read; only
  the entries with `enabled` true are used; nothing is chosen for the person) with two check boxes, Forced and Hearing
  impaired. If the languages cannot be read the dialog says so and can read them again; if none is on it says so.
- The confirmation names the file, the language with its flags, the video (series and episode, or film, with year) and the
  size, says that Bazarr saves it next to the video, that the app does not keep the file, that the request is sent once and
  not repeated, and one of three lines: a file of that language and flags **is listed and Bazarr replaces it, which cannot
  be undone**; none is listed, so nothing listed is replaced; or the list could not be read and **if there is a file Bazarr
  replaces it**. The confirm button says Upload, or Upload and replace in the first and third case. It is not the red one.
- The write is one-shot, through the same request mark of the title as the others: while it is under way a second
  tap opens nothing; an answer of `204` is worded as taken ("Upload requested from Home" and the note that taking the
  request does not mean it worked, with **Check Tasks** and Refresh); no answer says that there was no answer in time, that
  the request may still be running and was not sent again; a refusal says Bazarr refused. A `409` and a `500` show Bazarr's
  own text, redacted and cut like every server text (the client now carries a bare JSON string of a `400`, `409` or `422`
  answer as its message, as it already did for `500`; before, it was lost and the message was generic).
- The file lives only in memory during the flow. The app side copies nothing: `file_selector` hands over a cache copy on
  Android, which is read and then deleted at once, whatever the outcome. Nothing is written to the database, the cache or
  the diagnostic log; the text form of the file, the upload and the request body hold neither the name nor the content.

Pieces and why:

- **Multipart in core.** `RequestBody` gains `MultipartBody` (fields and one file part), encoded by the client with a
  random boundary that is checked against the bytes of the file; the file name is stripped of quotes, backslashes and
  control characters. Only Bazarr uses it; no other service changes. `BodyRule.multipart` permits it in the allow-list
  with exact fields and a file name that ends in a listed ending.
- **The picker is the app's.** A module may depend on `core` and `ui` only, so core declares a small `FileChooser` (it
  returns the name and the bytes of a file, or says it was too large) and hands it to a module in its `InstanceContext`; the
  app implements it with `file_selector`, which the app already depends on for the certificate file. A module without one
  shows no button. **No dependency was added** and the rule on dependencies (docs/standards/coding-standards.md) is met.
  The alternative `file_picker` is a larger plugin and was not needed.
- The new `SubtitleProvider.upload` takes the media and a `SubtitleUpload` (name, bytes, language) so a module other than
  Bazarr could implement it.

Allow-list, closed: `POST {episodes,movies}/subtitles` with the two ids of its kind in the query and a multipart body of
exactly `language` (not blank), `forced` and `hi` (`true` or `false`, lower case) and one `file` part that has bytes and a
name ending in one of the eight endings; and the read `GET system/languages` with no query. Tests refuse a form body, no
body, the file under another name, an empty or misnamed file, `True`, a missing or blank field, an extra field, the file as
a text field, missing, swapped or extra ids, other methods and paths, and `translate` and `extract`.

Wait: the upload shares the five-minute limit of the other inline writes ([2026-12-09](2026-12-09-bazarr-inline-writes-wait-five-minutes.md)),
which also covers a slow send of the file over a mobile network.

Not done and not claimed: translate and extract (owner decision, above); any check of what is inside the file; a file
picker run on a phone (the endings the Android picker shows, and whether `.srt` files are visible in it, are device
checklist steps); an upload on a real provider-fed Bazarr (the round used none); a `409` recording (see above); and Bazarr
versions other than 1.6.2 and 1.5.0.
