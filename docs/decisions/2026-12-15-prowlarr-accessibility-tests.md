---
date: 2026-12-15
title: "Prowlarr accessibility tests: search, filter sheet, indexer list and indexer page at 320 dp, 300% text, three themes"
---

Issue #661. Tests only; no write, no new colour, no new wording.

- `packages/modules/prowlarr/test/widget/accessibility_test.dart` runs `expectAccessibleThroughout` (tap target, label, text contrast, colour never alone) in light, dark and true black on a 320 dp screen at 300% text for the Search tab (before and after a search), the filter sheet, the Indexers tab (turned on, paused and turned off indexers) and the page of one indexer, and checks that the tab labels stay whole. The lists are scrolled from top to bottom by naming their list as the scrollable: the default scrollable can be one that does not scroll the list, which made a first version of the indexer test pass with a pale text it should have refused.
- The tests found no cut-off, overflow, small target or low contrast in the Prowlarr screens, so no layout was changed. They did find two false positives of the colour-not-alone check in `packages/ui/lib/testing/accessibility.dart`: an icon in a filter or choice chip (the app's `WrappingChip`) or in a text field's decoration was counted as alone although a label sits in the same chip or field, and the search for that label stopped at 30 levels, too few for a chip. The check now treats `FilterChip`, `ChoiceChip` and `InputDecorator` like the other chips and looks 60 levels down.
- Mutation-proved: a pale text colour in the indexer note (indexer list and indexer page), in a release title (search) and in a filter sheet heading each fail their test with the contrast ratio; with the helper change reverted the filter sheet and indexer list tests fail on icons whose colour is the only meaning.
- Not done: TalkBack on a device (stays on the device checklist), and the History and Setup tabs. The parity row stays Partial.
