library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../calendar/search_commands.dart';
import 'services_strip_test.dart' show noon, tapTile;
import 'support.dart';

Future<HomeHarness> _open(
  WidgetTester tester,
  SearchCommands films, {
  void Function(HomeHarness home)? seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    names: const ['Films'],
    size: const Size(400, 3000),
    commands: films,
    offers: const {
      CapabilityKind.calendar,
      CapabilityKind.health,
      CapabilityKind.queue,
      CapabilityKind.command,
    },
  );
  seed?.call(home);
  await home.pump(tester);
  await tapTile(tester, 'Films');
  await tester.pumpAndSettle();
  return home;
}

Finder get _swipeRows => find.byWidgetPredicate(
  (widget) =>
      widget is Dismissible &&
      widget.key is ValueKey<(String, ItemRef, DateTime)>,
);

void main() {
  testWidgets('a missing row of Upcoming swipes to search', (tester) async {
    final films = SearchCommands();
    final home = await _open(
      tester,
      films,
      seed: (home) => home
        ..release('Films', 'A Film', DateTime(2026, 11, 27, 20).toUtc(), id: 9),
    );

    expect(find.text('Coming up'), findsOneWidget);
    expect(_swipeRows, findsOneWidget);
    await tester.drag(find.text('A Film'), const Offset(300, 0));
    await tester.pumpAndSettle();

    expect(films.searched.single.single.item.remoteId, 9);
    expect(find.text('Films accepted a search for A Film.'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a row of Upcoming that cannot be searched has no swipe', (
    tester,
  ) async {
    final films = SearchCommands();
    final home = await _open(
      tester,
      films,
      seed: (home) => home
        ..release('Films', 'A Film', DateTime(2026, 11, 27, 20).toUtc(), id: 9)
        ..premiere(
          'Films',
          'Done Film',
          DateTime(2026, 11, 27, 21).toUtc(),
          id: 10,
          state: ItemState.downloaded,
        ),
    );

    expect(find.text('Done Film'), findsOneWidget);
    expect(_swipeRows, findsOneWidget);
    await home.stop(tester);
  });
}
