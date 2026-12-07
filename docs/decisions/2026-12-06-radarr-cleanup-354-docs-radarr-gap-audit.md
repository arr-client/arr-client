---
date: 2026-12-06
title: "Radarr cleanup (#354)"
---

Radarr cleanup (#354): `docs/radarr-gap-audit.md` (taken at e73e34e, stale) is replaced by `docs/product/radarr-parity.md`, one row per feature with Done, Partial, Missing or Out of scope, each Done located in code and test. The Radarr module accessibility test no longer passes `bothThemes: false`: the app under test gets `theme` and `darkTheme`, so `expectAccessible` checks light, dark and true black. The other uses of `bothThemes: false` in `apps/arr_client/test` are two true black tests and three series tests: `library_movie_parity_test.dart` and `library_progress_test.dart` force dark mode with true black (the check refuses to compare a forced theme with itself: "The theme is dark in both runs"), and `library_overview_test.dart`, `library_facet_filters_test.dart` and `new_episodes_test.dart` are series widgets. The header test `movie_header_test.dart` (lines 515 and 534) keeps `bothThemes: false` inside a loop over `ArrTheme.light()` and `ArrTheme.dark()`, so it checks light and dark and does not check true black. The Radarr release checks gain a device checklist for the screens built after round 1, all boxes unchecked
