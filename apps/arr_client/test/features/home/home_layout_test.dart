/// How the sections of Home are laid out in one scroll view.
library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

final noon = DateTime(2026, 11, 26, 12);

void main() {
  testWidgets('has no lazy list of rows whose size it would estimate', (
    tester,
  ) async {
    // What this checks is structure: no lazy list, which estimates the size of
    // the rows it has not built, so that the viewport has no estimate to
    // correct between layout passes (the layout cycles of #194, a hardening,
    // not a proven cause). It fails on the old code only for that. The scroll
    // sweep below passes on the old code as well: no way was found to make the
    // viewport give up here, so it only guards against a regression of its own.
    final home = await HomeHarness.start(
      tester,
      now: noon,
      names: const ['Films', 'Shows', 'Attic'],
      size: const Size(411.4, 681.5),
    );
    for (final name in ['Films', 'Shows', 'Attic']) {
      for (var i = 1; i <= 5; i++) {
        home
          ..release(name, 'Release $i of $name', DateTime(2026, 11, 27), id: i)
          ..imported(name, 'Import $i of $name', noon, id: 10 + i);
      }
    }
    home.server('Attic').failure = const Unreachable();
    await home.pump(tester);

    expect(find.text('Coming up'), findsOneWidget);
    expect(find.byType(SliverList, skipOffstage: false), findsNothing);
    final scrollable = find
        .descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        )
        .first;
    final position = tester.state<ScrollableState>(scrollable).position;
    // The page is as long as it says before any of it is shown, wherever it is
    // scrolled to.
    final length = position.maxScrollExtent;
    for (var offset = 0.0; offset <= length; offset += 97) {
      position.jumpTo(offset);
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(position.maxScrollExtent, length);
    expect(tester.takeException(), isNull);
    await home.stop(tester);
  });
}
