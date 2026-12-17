library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../activity/queue/support.dart' show step;
import '../calendar/search_commands.dart';
import 'home_calendar_imports_test.dart' show noon;
import 'support.dart';

void main() {
  testWidgets('a missing row of Coming up searches by long press', (
    tester,
  ) async {
    final commands = SearchCommands();
    final home = await HomeHarness.start(
      tester,
      now: noon,
      names: const ['Films'],
      commands: commands,
      offers: const {
        CapabilityKind.calendar,
        CapabilityKind.health,
        CapabilityKind.queue,
        CapabilityKind.command,
      },
    );
    home
      ..release('Films', 'Film of today', DateTime(2026, 11, 26), id: 5)
      ..premiere(
        'Films',
        'Film done',
        DateTime(2026, 11, 26),
        id: 6,
        state: ItemState.downloaded,
      );
    await home.pump(tester);

    await tester.longPress(find.text('Film of today'));
    await step(tester);
    expect(find.widgetWithText(ListTile, 'Interactive search'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Search'));
    await step(tester);

    expect(commands.searched.single.single.item.remoteId, 5);
    expect(
      find.text('Films accepted a search for Film of today.'),
      findsOneWidget,
    );
    await home.stop(tester);
  });
}
