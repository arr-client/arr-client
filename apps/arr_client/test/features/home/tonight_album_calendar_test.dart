library;

import 'package:arr_client/features/home/tonight_pick.dart';
import 'package:arr_client/features/home/tonight_sheet.dart';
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
  WidgetTester tester,
  void Function(HomeHarness home) seed,
) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: const Size(400, 3600),
    offers: _offers,
    names: const ['Music'],
    category: ModuleCategory.music,
    itemKind: MediaKind.album,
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

void _release(HomeHarness home, DateTime date, {int id = 1}) => home.premiere(
  'Music',
  'Artist - Album $id',
  date,
  id: id,
  kind: CalendarDateKind.releaseDate,
  state: ItemState.downloaded,
);

List<String> _titles(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(TonightHero), matching: find.byType(Text)),
  ))
    ?text.data,
];

void main() {
  testWidgets('a date-only release of today counts on its own day', (
    tester,
  ) async {
    final home = await _open(
      tester,
      (home) => _release(home, DateTime(2026, 11, 26)),
    );

    expect(find.byType(TonightHero), findsOneWidget);
    expect(_titles(tester), contains('Out this week, all tracks downloaded'));
    await _finish(tester, home);
  });

  testWidgets('a date-only release of yesterday is not offered', (
    tester,
  ) async {
    final home = await _open(
      tester,
      (home) => _release(home, DateTime(2026, 11, 25)),
    );

    expect(find.byType(TonightHero), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('the week ends after six days ahead, in every zone', (
    tester,
  ) async {
    final home = await _open(tester, (home) {
      _release(home, DateTime(2026, 12, 2));
      _release(home, DateTime(2026, 12, 3), id: 2);
    });

    expect(find.byType(TonightHero), findsOneWidget);
    expect(
      tester.widget<TonightHero>(find.byType(TonightHero)).pick.title,
      'Artist - Album 1',
    );
    await tester.tap(find.text('More picks'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(TonightSheet),
        matching: find.text('Artist - Album 2'),
      ),
      findsNothing,
    );
    await _finish(tester, home);
  });

  testWidgets('a UTC midnight release sits on the day it has on this '
      'device', (tester) async {
    final today = DateTime.utc(2026, 11, 26).toLocal();
    final home = await _open(tester, (home) => _release(home, today));

    final onOrAfterToday = !DateTime(
      today.year,
      today.month,
      today.day,
    ).isBefore(DateTime(2026, 11, 26));
    expect(
      find.byType(TonightHero),
      onOrAfterToday ? findsOneWidget : findsNothing,
    );
    await _finish(tester, home);
  });

  testWidgets('an album imported late yesterday arrived yesterday here, one '
      'just after midnight arrived today', (tester) async {
    final home = await _open(
      tester,
      (home) => home
        ..imported(
          'Music',
          'Late - Album',
          DateTime(2026, 11, 25, 23, 30),
          id: 1,
        )
        ..imported(
          'Music',
          'Early - Album',
          DateTime(2026, 11, 26, 0, 30),
          id: 2,
        ),
    );

    expect(
      tester.widget<TonightHero>(find.byType(TonightHero)).pick.title,
      'Early - Album',
    );
    expect(_titles(tester), contains('Arrived today'));
    expect(_titles(tester), isNot(contains('Arrived yesterday')));
    await tester.tap(find.text('More picks'));
    await tester.pumpAndSettle();
    expect(find.text('Arrived yesterday'), findsOneWidget);
    await _finish(tester, home);
  });
}
