---
date: 2026-12-10
title: "Bazarr language profiles: read only, and each title's profile named from the profile number already loaded"
---

Issue #550. Which languages is Bazarr meant to fetch for a title, and which profile asked for them.

- One read: `GET api/system/languages/profiles`, no query. Bazarr answers a bare list (not wrapped in `data`), one
  entry per profile. Only the profile number, the name, the language items (language code, `forced`, `hi`,
  `audio_exclude`, item `id`) and the cutoff are read. The word lists (`mustContain`, `mustNotContain`), `tag`,
  `originalFormat` and any other field are dropped when the answer is decoded, so nothing beyond those fields can reach
  the model, a screen, the log or a cache. The allow-list permits exactly this read: `system/languages` is not read,
  and every write to `system/languages/profiles` is refused.
- Flags are Bazarr's Python booleans, the texts `True` and `False`; anything else counts as false. A language code is
  shown only when it has a plain code shape, otherwise the entry reads "Unknown language". A damaged list (not a list,
  an entry with no number, or with no language list) fails as a malformed answer.
- The cutoff is the `id` of one of the items, and `65535` means any of them. The screen words it: "Cutoff: Bazarr stops
  looking once en is found", "stops once any one of these languages is found", or "No cutoff: Bazarr keeps looking for
  every language". This follows how Bazarr tests the cutoff (`get_profile_cutoff`, v1.6.2); the 65535 reading comes from
  that code, not from a run of a profile with that cutoff.
- A Language profiles screen opens from a button on the Subtitles page. Each profile is a card: its name, its languages
  (forced and hearing impaired in words and icons, and "Skipped when the audio is already in this language"), the cutoff,
  and how many movies and series use it. The counts are made from the first page of titles that Browse already reads
  (50 at a time) and say so when more exist ("Counted among the 50 movies and 3 series loaded, not all of them"); no
  extra request per profile or per title.
- Each title's profile is named from the `profileId` that `GET series` and `GET movies` already send, and one read of
  the profiles: on a Browse row (a "Language profile: name" fact, spoken with the row), on the title screen of a movie,
  and on a series and, through its series, on an episode (Bazarr's episode records carry no profile). If the profiles
  cannot be read, the title says "Profile 3" instead of a name. A title with no profile still reads, in orange with an
  icon, "No language profile: Bazarr does not search this title".
- Read only, as the product owner's reading of the scope in the Bazarr parity audit: no profile is created, edited or
  assigned. Changing a title's profile is a Bazarr configuration change (constitution principle I, FR-019, and own
  choice), so it stays in Bazarr.
- `profileId` is added to the title record and to the kept Browse list (a list kept before this change has none and
  simply names no profile). No new database table.
- The fixture is a recording of Bazarr 1.6.2 (a throwaway container, two profiles saved through Bazarr's settings
  call), sanitised by the fixture sanitiser: profile names are redacted, and its closed allow-list gained the
  `audio_exclude` flag. The answer of 1.5.x was not seen.
