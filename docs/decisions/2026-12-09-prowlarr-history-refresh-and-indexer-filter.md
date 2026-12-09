---
date: 2026-12-09
title: "Prowlarr history: refresh wins over a late page, indexers apply on Done (#530)"
---

## Decision

A refresh made while older events are being read is no longer overwritten by the older page when it arrives; the refreshed first page stays. The indexers sheet of the history tab no longer starts a fetch at every chip toggle: the choice is applied once, when the sheet is closed, and only if it changed.
