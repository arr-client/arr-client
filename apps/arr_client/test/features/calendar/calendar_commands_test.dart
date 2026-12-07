library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../server_commands/support.dart';
import 'calendar_screen_test.dart' show noon;
import 'support.dart';

void main() {
  testWidgets('offers the server commands of the services it shows', (
    tester,
  ) async {
    final shows = FakeLibraryCommands();
    final films = FakeLibraryCommands();
    final calendar = await CalendarHarness.start(
      tester,
      now: noon,
      commands: {'Shows': shows, 'Films': films},
    );
    await calendar.pump(tester);

    await tester.tap(find.byTooltip('Server commands'));
    await tester.pumpAndSettle();

    expect(find.text('Update all'), findsNWidgets(2));
    expect(find.text('On Shows'), findsOneWidget);
    expect(find.text('On Films'), findsOneWidget);
    expect(shows.started, isEmpty);
    expect(films.started, isEmpty);
    await calendar.stop(tester);
  });

  testWidgets('asks before it searches for what is missing', (tester) async {
    final shows = FakeLibraryCommands()..missing = 12;
    final calendar = await CalendarHarness.start(
      tester,
      now: noon,
      names: const ['Shows'],
      commands: {'Shows': shows},
    );
    await calendar.pump(tester);

    await tester.tap(find.byTooltip('Server commands'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search all missing'));
    await tester.pumpAndSettle();

    expect(find.textContaining('12 missing monitored'), findsOneWidget);
    expect(shows.started, isEmpty);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(shows.started, isEmpty);

    await tester.tap(find.text('Search all missing'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Search all missing'));
    await tester.pumpAndSettle();
    expect(shows.started, [LibraryCommand.searchMissing]);
    await calendar.stop(tester);
  });

  testWidgets('has no such action where no service can run them', (
    tester,
  ) async {
    final calendar = await CalendarHarness.start(tester, now: noon);
    await calendar.pump(tester);

    expect(find.byTooltip('Server commands'), findsNothing);
    await calendar.stop(tester);
  });

  for (final (scale, trueBlack) in [(1.0, false), (2.0, false), (2.0, true)]) {
    testWidgets('is accessible at $scale text, true black $trueBlack', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final calendar = await CalendarHarness.start(
        tester,
        now: noon,
        size: const Size(320, 640),
        commands: {'Shows': FakeLibraryCommands()},
      );
      await calendar.pump(tester, textScale: scale, trueBlack: trueBlack);

      final button = tester.getSemantics(find.byTooltip('Server commands'));
      expect(button.rect.width, greaterThanOrEqualTo(48));
      expect(button.rect.height, greaterThanOrEqualTo(48));
      await expectAccessibleThroughout(tester);
      semantics.dispose();
      await calendar.stop(tester);
    });
  }
}
