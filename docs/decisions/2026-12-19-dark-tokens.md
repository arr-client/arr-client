---
date: 2026-12-19
title: "Cinematic dark tokens and type roles come first, as a theme extension, and the existing dark surfaces move to them (discovery-first slice 3)"
---

The owner asked for a Netflix-like, discovery-first look. The first part that every later slice needs is the colours and type, so they are added once, in `packages/ui`.

- **A theme extension, not new Material colours.** `CinemaColors` holds canvas, raised, raisedHigh, text, textMuted, textDim, accent and scrim, in dark, true black and a derived light. It is registered always, also with dynamic colour, so rails and the hero will not depend on the wallpaper.
- **Existing dark surfaces move.** With dynamic colour off, `ArrTheme.dark` maps the surface and surface container colours to the tokens, so every existing screen gets the darker surfaces. With dynamic colour on, the scheme is the wallpaper's as before. No test needed a new expectation; the existing contrast and true black tests stay as they were.
- **Not changed on purpose.** `primary` and the light scheme (the slice says existing screens look the same except darker surfaces), `ItemStateColors` and `ServiceStatusColors` (red, purple, green and orange stay, and state stays a word and an icon as well as a colour) and the shared accessibility helper.
- **Type roles are helpers, not a changed text theme.** `CinemaText` builds hero title, rail heading, card title, reason and stamp from the Material 3 scale and the tokens, so no existing text changes weight or size. Roboto stays.
- **Contrast.** Text at least 7:1 and the other text and the accent at least 4.5:1 on canvas, raised and raisedHigh in all three sets, tested.
- **Not run.** Nothing was looked at on a device (a release check step is added).
