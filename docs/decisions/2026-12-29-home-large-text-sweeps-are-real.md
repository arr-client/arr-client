---
date: 2026-12-29
title: "Large-text sweeps in Home and Discover tests now scale the text for real"
---

Issue #978: the Home test harness wrapped the app in a `MediaQuery` with a text scale of 1, so tests that only set `textScaleFactorTestValue` never scaled anything.

- **Harness.** `HomeHarness.pump` and the Discover harnesses (`DiscoverHarness`, `TabHarness`) take `double? textScale`. With no value they keep the platform scale, so a test that sets `textScaleFactorTestValue` before or after pumping really scales the text; an explicit value still wins. The test helpers of the Home and Discover files that passed their own default of 1 on now pass nothing. A self-test (`harness_text_scale_test.dart`) fails if the scaler stays 1.
- **Guard.** `text_scale_guard_test.dart` reads every test under the app, `packages/ui` and the modules. For each file that sets `textScaleFactorTestValue` it follows the relative imports and fails when a reached harness forces a scale (`textScaler: TextScaler.linear(...)` outside a null check) or a helper defaults `textScale` to 1 without applying it to the platform. Other harnesses in the repo (calendar, wanted, statistics, status, import, module packages) force a scale but no file that reaches them sets the platform value, so they are left as they are; the guard fails the day one does.
- **Real fault found.** The Tonight sheet drew its source and kind chips as plain `ChoiceChip`s with a one-line label, so "From my library" ran wider than the chip from 125% text. They are `WrappingChip.choice` now, so the label wraps.
- **Test changes.** Sweeps that pump a 320 dp window with a fixed height now use a 14000 dp high window, because at real 300% text the page is longer than the old window and later sections were never built. Two Home tests that scrolled down to a section already passed now scroll from the top, and one scrolls the Pick more button fully into view before tapping.
- **Not done.** Nothing was run on a device; the device checklist has one step for Home at the largest font size.
