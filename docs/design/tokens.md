# Cinema tokens and type roles

Slice 3 of the discovery-first direction (the design is in the pull request that adds
`docs/design/discovery-first.md`; section 6 there is the source of the values below). This file says what was built, so later slices
use the tokens and not their own colours.

## What exists

`CinemaColors` (`packages/ui/lib/src/theme/cinema_colors.dart`) is a theme extension registered by `ArrTheme.light`, `ArrTheme.dark`
and `ArrTheme.dark(trueBlack: true)`. Read it with `CinemaColors.of(context)`.

| Token | Dark | True black | Role |
|---|---|---|---|
| `canvas` | `#0E0E11` | `#000000` | Screen, behind rails |
| `raised` | `#17171C` | `#0E0E11` | Cards, sheets |
| `raisedHigh` | `#212128` | `#17171C` | Chips, focused card |
| `text` | `#F2F2F5` | same | Titles |
| `textMuted` | `#A3A3AD` | same | Reason lines, facts |
| `textDim` | `#8A8A94` | same | The "read at" stamp |
| `accent` | `#FFD23F` | same | Focus ring, the hero button, the selected tab |
| `scrim` | black at 85% | same | Under text on artwork; `scrimGradient` goes from clear to it |

Light is derived (`#F7F7FA`, `#FFFFFF`, `#EDEDF2`, text `#16161B`, `#45454F`, `#5C5C66`, accent `#6B5500`), so a screen built on the
tokens works in all three themes.

`CinemaText` (`cinema_text.dart`) gives the type roles over the Material 3 scale and the tokens: `heroTitle` (displaySmall, 700),
`railHeading` (titleLarge, 600), `cardTitle` (titleSmall), `reason` (bodyMedium, `textMuted`) and `stamp` (labelSmall, `textDim`).
Roboto stays; there is no new font.

## What changed in existing screens

When dynamic colour is off, `ArrTheme.dark` maps `surface`, `surfaceDim`, `surfaceContainerLow`, `surfaceContainer`,
`surfaceContainerHigh` and `surfaceContainerHighest` to the tokens (true black shifts each one step down). Existing screens
therefore get darker, bluer-neutral surfaces. With dynamic colour on, the Material scheme is the wallpaper's as before; only the
extension is cinematic. `primary` is not changed in this slice (the hero button takes `CinemaColors.accent` in the slice that builds it),
and the light scheme is not changed.

The state colours (`ItemStateColors`) are untouched: red, purple, green, orange stay, and state is still a word and an icon as
well as a colour.

## Contrast

Tests compute WCAG contrast for `text`, `textMuted`, `textDim` and `accent` on `canvas`, `raised` and `raisedHigh` in all three
sets (text at least 7:1, the others at least 4.5:1), and for text over the 85% end of the scrim on a white picture. The type roles are
built at 320 dp with text scales 1.0, 1.5, 2.0 and 3.0 in light, dark and true black.
