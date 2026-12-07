---
date: 2026-12-07
title: "A module category carries its English label and its link roles in core, so a new category needs no edit in the app (#175)"
---

`ModuleCategory` now holds `label` (English), `isLinkTarget` (movies and series, which a subtitle service can be linked to) and `linksToTargets` (subtitles). The service picker, the links page, the services menu, the profile rules and the backup checks read these instead of naming categories. `categoryLabel` in the app uses a translated string from `app_en.arb` when one exists and falls back to the core label, so a new category shows a readable name until its translation is added; the translation is the only optional app edit. Behaviour for the eight existing categories is unchanged. Places that decide what a movies or series service can do (Home blocks, statistics, discovery, import lists) still name those categories on purpose: they are features of the kind of media, not a list of categories.
