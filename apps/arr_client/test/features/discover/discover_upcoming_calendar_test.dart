library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'tab_support.dart';

Future<TabHarness> _open(
  WidgetTester tester,
  DateTime now,
  List<DiscoveryTitle> upcoming,
) async {
  final home = await TabHarness.start(
    tester,
    seed: (seerr) {
      seerr
        ..pages[DiscoveryCategory.upcomingMovies] = tabPage(upcoming)
        ..pages[DiscoveryCategory.trending] = tabPage([
          entry(1, 'Trending Film', year: 2024),
        ]);
    },
  );
  await home.pump(tester, now: now);
  return home;
}

void main() {
  final lateEvening = DateTime(2026, 12, 24, 23, 30);
  final earlyMorning = DateTime(2026, 12, 24, 0, 5);

  testWidgets('a release dated tomorrow reads Tomorrow just before midnight', (
    tester,
  ) async {
    final home = await _open(tester, lateEvening, [
      entry(7, 'Soon Film', releaseDate: DateTime(2026, 12, 25)),
    ]);

    expect(find.text('Movie · Tomorrow'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a release dated today reads Today just after midnight', (
    tester,
  ) async {
    final home = await _open(tester, earlyMorning, [
      entry(7, 'Today Film', releaseDate: DateTime(2026, 12, 24)),
    ]);

    expect(find.text('Movie · Today'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a release dated yesterday is not called today or tomorrow', (
    tester,
  ) async {
    final home = await _open(tester, earlyMorning, [
      entry(7, 'Past Film', releaseDate: DateTime(2026, 12, 23)),
    ]);

    expect(find.text('Movie · Today'), findsNothing);
    expect(find.text('Movie · Tomorrow'), findsNothing);
    expect(find.text('Movie · Yesterday'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a release across the new year names its year', (tester) async {
    final home = await _open(tester, lateEvening, [
      entry(7, 'Next Year Film', releaseDate: DateTime(2027, 1, 2)),
    ]);

    expect(find.textContaining('2027'), findsOneWidget);
    expect(find.text('Movie · Tomorrow'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a title with no release day shows its year, and other rails '
      'show the year', (tester) async {
    final home = await _open(tester, lateEvening, [
      entry(7, 'Undated Film', year: 2026),
    ]);

    expect(find.text('Movie · 2026'), findsOneWidget);
    expect(find.text('Movie · 2024'), findsOneWidget);
    await home.stop(tester);
  });
}
