# Chart colours

`ChartPalette` (a `ThemeExtension` set by `ArrTheme`, `packages/ui/lib/src/theme/chart_palette.dart`) is the
one set of colours for the slices and bars of the statistics charts. It sits next to `ItemStateColors` and
means the opposite: a state colour says what a thing is (red missing, purple downloading, green downloaded,
amber partial, orange needs attention, blue-grey unreleased, grey unmonitored, yellow on air), a chart colour
says nothing, it only tells one slice from the next. So the two never share a hue meaning:

- A chart about a state (Episodes by state, Movies by state) paints each part with its `ItemStateColors`
  tone, because the part is that state.
- A chart about a group (genre, network, tag, quality profile, studio, series status, series type, release
  status) paints its slices with `ChartPalette.at(index)`, in the order of the legend, and the rest as
  `ChartPalette.other` (neutral grey). Red, green and purple are left out of the eight on purpose, so a
  slice is never mistaken for Missing, Downloaded or Downloading. The amber, orange and blue-grey of the
  states are avoided too: the palette uses blue, teal, magenta, ochre, indigo, olive, sienna and slate.
- Bars of an ordered chart (decade, file quality) are one colour, `ChartPalette.at(0)`, because the order
  and the length carry the meaning.

Eight colours and Other: a ring has at most the eight biggest slices and one Other, and the legend gives
each slice a word, a count and a percent, so colour never carries the meaning alone. Slices are also
separated by a line in the page colour.

The colours are fixed, not taken from the dynamic colour scheme. Each is at least 3:1 on the page surface in
light, dark and true black (the test `packages/ui/test/theme/chart_palette_test.dart` pins this for every
slice and for Other, that all nine are different, and that none is a state accent). True black reuses the
dark set.

| Slot | Light | Dark and true black |
|---|---|---|
| 1 blue | `#0B5FA5` | `#6FB1F0` |
| 2 teal | `#00796B` | `#4DD0BE` |
| 3 magenta | `#B3266F` | `#F58AC0` |
| 4 ochre | `#8A6100` | `#E6B84A` |
| 5 indigo | `#4A5BC4` | `#9DA9FF` |
| 6 olive | `#5C7000` | `#BCD04A` |
| 7 sienna | `#8D4B2F` | `#E39A7A` |
| 8 slate | `#546E7A` | `#9FB4BF` |
| Other | `#6B6B6B` | `#A8A8A8` |

Adjacent slices are told apart by their position in the legend and the separator, not by a 3:1 difference
between neighbours: eight hues cannot all be 3:1 from each other, and the legend carries the identity.

## Drawing

The rings and bars are drawn with `CustomPainter` (`group_chart.dart`); the repository has no charting
package and none was added. The ring's own tap target can be smaller than 48 dp for a thin slice, so every
slice also has a legend row of at least 48 dp that does the same, and the legend row is the target a screen
reader finds.
