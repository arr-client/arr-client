library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'services_strip_test.dart' show noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
};

Future<HomeHarness> _open(
  WidgetTester tester, {
  required MediaKind kind,
  required void Function(HomeHarness home) seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: const Size(400, 3600),
    offers: _offers,
    itemKind: kind,
    names: const ['Films'],
  );
  seed(home);
  await home.pump(tester);
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  return home;
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;

DateTime _dateOnly(int year, int month, int day) => DateTime(year, month, day);

void main() {
  testWidgets('a date-only release lands on its own day in every zone', (
    tester,
  ) async {
    final home = await _open(
      tester,
      kind: MediaKind.movie,
      seed: (home) => home
        ..premiere('Films', 'Today Date Film', _dateOnly(2026, 11, 26))
        ..premiere(
          'Films',
          'Tomorrow Date Film',
          _dateOnly(2026, 11, 27),
          id: 2,
        )
        ..premiere('Films', 'Later Date Film', _dateOnly(2026, 12, 25), id: 3)
        ..premiere('Films', 'Past Date Film', _dateOnly(2026, 11, 25), id: 4),
    );

    final tonight = _top(tester, 'Tonight');
    final coming = _top(tester, 'Coming soon');
    expect(_top(tester, 'Today Date Film'), greaterThan(tonight));
    expect(_top(tester, 'Today Date Film'), lessThan(coming));
    expect(_top(tester, 'Tomorrow Date Film'), greaterThan(coming));
    expect(_top(tester, 'Later Date Film'), greaterThan(coming));
    expect(find.text('Past Date Film'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('a UTC midnight date sits on the day it has on this device', (
    tester,
  ) async {
    final utcMidnight = DateTime.utc(2026, 11, 27);
    final onToday = utcMidnight.toLocal().day == 26;
    final home = await _open(
      tester,
      kind: MediaKind.movie,
      seed: (home) =>
          home.premiere('Films', 'Midnight Film', utcMidnight, id: 7),
    );

    final heading = onToday ? 'Tonight' : 'Coming soon';
    expect(find.text('Midnight Film'), findsWidgets);
    expect(_top(tester, 'Midnight Film'), greaterThan(_top(tester, heading)));
    if (onToday) {
      expect(find.text('Coming soon'), findsNothing);
    } else {
      expect(find.text('Tonight'), findsNothing);
    }
    await _finish(tester, home);
  });

  testWidgets('Music coming soon holds today and the next 13 days', (
    tester,
  ) async {
    final home = await _open(
      tester,
      kind: MediaKind.album,
      seed: (home) => home
        ..premiere('Films', 'Album Today', _dateOnly(2026, 11, 26))
        ..premiere('Films', 'Album Day 13', _dateOnly(2026, 12, 9), id: 2)
        ..premiere('Films', 'Album Day 14', _dateOnly(2026, 12, 10), id: 3)
        ..premiere('Films', 'Album Yesterday', _dateOnly(2026, 11, 25), id: 4),
    );

    expect(find.text('Music coming soon'), findsOneWidget);
    expect(find.text('Album Today'), findsWidgets);
    expect(find.text('Album Day 13'), findsWidgets);
    expect(find.text('Album Day 14'), findsNothing);
    expect(find.text('Album Yesterday'), findsNothing);
    expect(find.text('Coming soon'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('New music holds the last 7 days to the minute', (tester) async {
    final home = await _open(
      tester,
      kind: MediaKind.album,
      seed: (home) => home
        ..imported(
          'Films',
          'Album Seven Days',
          noon.subtract(const Duration(days: 7)),
        )
        ..imported(
          'Films',
          'Album Just Over',
          noon.subtract(const Duration(days: 7, minutes: 1)),
          id: 2,
        )
        ..imported('Films', 'Album Fresh', noon, id: 3),
    );

    expect(find.text('New music'), findsOneWidget);
    expect(find.text('Album Seven Days'), findsWidgets);
    expect(find.text('Album Fresh'), findsWidgets);
    expect(find.text('Album Just Over'), findsNothing);
    expect(find.text('Recently added'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('Recently added holds the last 14 days to the minute', (
    tester,
  ) async {
    final home = await _open(
      tester,
      kind: MediaKind.movie,
      seed: (home) => home
        ..imported(
          'Films',
          'Film Fourteen Days',
          noon.subtract(const Duration(days: 14)),
        )
        ..imported(
          'Films',
          'Film Just Over',
          noon.subtract(const Duration(days: 14, minutes: 1)),
          id: 2,
        )
        ..imported('Films', 'Film Fresh', noon, id: 3),
    );

    expect(find.text('Recently added'), findsOneWidget);
    expect(find.text('Film Fourteen Days'), findsWidgets);
    expect(find.text('Film Fresh'), findsWidgets);
    expect(find.text('Film Just Over'), findsNothing);
    await _finish(tester, home);
  });
}
