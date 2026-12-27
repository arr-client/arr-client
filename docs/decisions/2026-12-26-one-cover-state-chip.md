---
date: 2026-12-26
title: "One shared state chip over cover art for library tiles, book covers and album covers"
---

The three copies of the dark-scrim state chip (library tile corner chip, book cover chip, album badge) are one widget, CoverStateChip in packages/ui (#889). A fix to the chip now reaches all three.

- **What it is.** A scrim (the dark cinema scrim) with the state icon in the state's dark accent and, unless asked otherwise, the state word. State is never colour alone: the icon and the word (or, for the icon-only forms, the word as a tooltip and, where the chip speaks, as its semantics label) always carry it.
- **Parameters.** state, word, limit (the widest the chip may be), withWord, circle, fit, tooltip, speaks.
- **Forms in use.** Library tiles: pill, word wraps to two lines and the chip stacks icon over word when the limit plus 8 dp is under 112 dp; never shrunk. Book covers: pill whose limit is 60 percent of the cover width, scaled down to fit on one line (fit scaleDown), word dropped from 130 percent text (the tile writes it under the cover instead). Album covers: 28 dp circle holding only the icon.
- **Text.** The word is label-small, never scaled by the system text scale (the chip is a badge over a fixed-size image), never below 10 sp, never clipped: the stacked and row forms ellipsize at two lines, the scale-down form shrinks the whole chip to fit its limit.
- **Semantics, one decision.** The chip is excluded from semantics by default, because every tile that carries one already speaks its state in the tile label. A chip placed where nothing else speaks the state sets speaks: it is then one node labelled with the word and nothing under it. A chip never speaks twice. All three current uses keep the default.
- **Tooltip.** The tooltip carries the word for sighted long-press use; the chip around it is already silent or labelled once, so the tooltip never adds a second reading. Book covers and album covers keep it. Library tiles switch it off (tooltip false), as before: the tile's own long press selects or opens its menu and the chip must not take that gesture.
- **Not tappable.** The chip is not a tap target, so the 48 dp minimum does not apply to it; the tile around it stays the target.
- **Not done.** No artwork is loaded by the chip, so artwork-off needs nothing here. The existing bordered state chips and state lines (StateChip, ItemStateLine, StateBadge) stay, since they sit on a surface, not over art.
