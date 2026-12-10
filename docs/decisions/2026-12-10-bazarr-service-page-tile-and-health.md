---
date: 2026-12-10
title: "Bazarr service page, Home tile and health (#548)"
---

## Decision

Bazarr offers a health capability that reads `GET system/health` and returns each problem Bazarr lists as a warning with its object and text, shown as plain text, with no disk space. The Home tile and the service page count the movies and episodes without subtitles from the `total` of `GET movies/wanted` and `GET episodes/wanted` with `start=0&length=1`, and name the Sonarr and Radarr versions from `GET system/status` (`sonarr_version`, `radarr_version`; an empty text is read as not connected). No other request is made, no table was added, and the reads go through the same service read notifier as Prowlarr's indexer counts, so a failed read keeps the last counts with their age and an unreadable count is left out.

The counts and companions come through a core capability, `SubtitleOverview`, which the Bazarr provider implements, so the app names no service type. The page links to Wanted, History and Browse by a `tab` query on the Subtitles route and to the providers screen.

## Reasons

- Bazarr reports `system/health` problems as configuration trouble (Sonarr or Radarr not reachable, no language profile); one level is all it gives, so every problem is a warning and the tile turns amber, never red.
- The notification engine offered a health notification to every service with a health capability. Bazarr gives none by design, so it is now offered only for a `SystemReports` provider, which Bazarr is not.
- The versions are on the page and not the tile: a tile counter is a number.
- Health texts could carry a host or path; they are shown as text only, and the redaction of system pages stays with #551.
- The 1.6.2 fixtures `system_health.json` and `system_status_disconnected.json` were recorded from a throwaway Bazarr in a container (no language profile, no Sonarr or Radarr) and sanitised with `tool/sanitize_fixture.dart`.
- Bazarr's `object` (a mapped path) and `issue` (database error text) are tidied before they are shown: control characters become spaces, the shared `SecretRedactor` runs, addresses, IPv4 addresses and everything from the start of a path are replaced by the redaction marker, and the text is cut at 300 characters.
- Bazarr's code (`sonarr/info.py`, `radarr/info.py`, v1.6.2) gives an empty text when the server is disabled and `unknown` when it cannot be reached; both read as not connected. No recording of the `unknown` case was made, as it needs Bazarr's settings changed; the test derives it from the recorded status.
- The notification gate only decides what the settings screen offers. A subscription already stored keeps being checked and shown, and can be turned off; none exists for Bazarr, which had no health reading before.
- The versions stay on the service page, not the tile (owner decision).
- The tidy of health text, `tidyHealthText`, is local to the Bazarr module and is not shared. Only Bazarr sends text that is a mapped path or a database error, and a shared rule would need a decision on what every service's messages may keep; nothing else is filed for it. It cuts the text to 300 characters by rune before any pattern runs, so no pattern can take longer than a fixed bound on hostile input, and every pattern that can start at any letter has a lookbehind. It redacts URLs, emails, IPv4 and IPv6 addresses, host names with a port, absolute and relative paths (a word with two or more slashes or backslashes, or one starting with `./` or `../`, but not a date such as 12/10/2026 or "and/or"), and bare mixed tokens of 24 characters or more. A dotted quad is left alone when a part is over 255 or when it follows the word version or a v.
- Accepted over-redaction in the tidy: a word and a four or five digit port such as `Port:8989`, a double colon such as `a::b`, and a long hyphenated word that holds a digit are redacted though harmless. Showing too little of a health text is chosen over showing an address.
- The address rule fails closed: any run of four dotted groups of one to three digits is redacted wherever it starts (after a word, a dot, a colon, inside an IPv4-mapped IPv6 address), even when a part is over 255 or the run has more than four parts. Only a run directly after the whole word version or v (any case, after the start, a space or a bracket, with an optional colon or full stop) is kept, so a version number reads. The accepted cost is that some harmless numbers are redacted. A grid test of addresses, prefixes and suffixes checks that no three of an address's numbers survive.
