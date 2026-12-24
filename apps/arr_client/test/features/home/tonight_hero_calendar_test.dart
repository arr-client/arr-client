library;

import 'package:arr_client/features/home/tonight_pick.dart';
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

String _hero(WidgetTester tester) =>
    tester.widget<TonightHero>(find.byType(TonightHero)).pick.title;

void main() {
  testWidgets('a date-only film of today is featured as coming out today', (
    tester,
  ) async {
    final home = await _open(
      tester,
      kind: MediaKind.movie,
      seed: (home) =>
          home.premiere('Films', 'Today Date Film', DateTime(2026, 11, 26)),
    );

    expect(_hero(tester), 'Today Date Film');
    expect(find.text('Out today, not downloaded yet'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('a date-only film of tomorrow or yesterday is not featured', (
    tester,
  ) async {
    final home = await _open(
      tester,
      kind: MediaKind.movie,
      seed: (home) => home
        ..premiere('Films', 'Tomorrow Date Film', DateTime(2026, 11, 27))
        ..premiere('Films', 'Past Date Film', DateTime(2026, 11, 25), id: 2),
    );

    expect(find.byType(TonightHero), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('a UTC midnight date sits on the day it has on this device', (
    tester,
  ) async {
    final today = DateTime.utc(2026, 11, 26).toLocal();
    final home = await _open(
      tester,
      kind: MediaKind.movie,
      seed: (home) => home.premiere('Films', 'Midnight Film', today),
    );

    final onToday =
        DateTime(today.year, today.month, today.day) == DateTime(2026, 11, 26);
    expect(find.byType(TonightHero), onToday ? findsOneWidget : findsNothing);
    await _finish(tester, home);
  });

  testWidgets('an arrival is today or yesterday by the day on this device', (
    tester,
  ) async {
    final home = await _open(
      tester,
      kind: MediaKind.movie,
      seed: (home) => home
        ..imported('Films', 'Late Film', DateTime(2026, 11, 25, 23, 30), id: 1)
        ..imported('Films', 'Early Film', DateTime(2026, 11, 26, 0, 30), id: 2),
    );

    expect(_hero(tester), 'Early Film');
    expect(find.text('Arrived today'), findsOneWidget);
    expect(find.text('Arrived yesterday'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('an episode that aired this morning is not said to air tonight', (
    tester,
  ) async {
    final home = await _open(
      tester,
      kind: MediaKind.episode,
      seed: (home) =>
          home.airing('Films', 'Early Show', DateTime(2026, 11, 26, 8)),
    );

    expect(_hero(tester), 'Early Show');
    expect(
      find.text('Aired earlier today, not downloaded yet'),
      findsOneWidget,
    );
    expect(find.textContaining('Airs tonight'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('an episode later today still airs tonight, at its time', (
    tester,
  ) async {
    final home = await _open(
      tester,
      kind: MediaKind.episode,
      seed: (home) =>
          home.airing('Films', 'Evening Show', DateTime(2026, 11, 26, 20)),
    );

    expect(find.textContaining('Airs tonight at'), findsOneWidget);
    expect(find.textContaining('Aired earlier'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('an episode being downloaded says so and not that it is queued '
      'for tonight', (tester) async {
    final home = await _open(
      tester,
      kind: MediaKind.episode,
      seed: (home) => home.airing(
        'Films',
        'Coming Show',
        DateTime(2026, 11, 26, 8),
        state: ItemState.downloading,
      ),
    );

    expect(find.text('Still downloading'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('an episode airing late tonight in UTC is tonight here', (
    tester,
  ) async {
    final home = await _open(
      tester,
      kind: MediaKind.episode,
      seed: (home) =>
          home.airing('Films', 'Late Show', DateTime(2026, 11, 26, 23, 30)),
    );

    expect(_hero(tester), 'Late Show');
    expect(find.textContaining('Airs tonight at'), findsOneWidget);
    await _finish(tester, home);
  });
}
