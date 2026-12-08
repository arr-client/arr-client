library;

import 'package:arr_client/features/statistics/movie_statistics_screen.dart';
import 'package:arr_client/features/statistics/statistics_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'movie_support.dart';
import 'support.dart';

void _seed(StatsHarness harness) {
  harness.server.library
    ..serverOptions = const [
      ServerOption(
        kind: ServerOptionKind.qualityProfile,
        id: 1,
        label: 'HD-1080p',
      ),
      ServerOption(kind: ServerOptionKind.qualityProfile, id: 2, label: 'Any'),
      ServerOption(kind: ServerOptionKind.tag, id: 7, label: 'classics'),
    ]
    ..items = shelf();
}

void main() {
  testWidgets('a movie service gets the movie statistics and no series reads', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester, movies: true);
    _seed(harness);
    await harness.pump(tester);

    expect(find.byType(StatisticsScreen), findsOneWidget);
    expect(find.byType(MovieStatisticsScreen), findsOneWidget);
    expect(harness.server.calendarReads, 0);
    expect(harness.server.historyReads, 0);
    expect(find.text('Statistics'), findsOneWidget);
    expect(find.text('Films'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('shows the totals of the movies, each as one sentence', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester, movies: true);
    _seed(harness);
    await harness.pump(tester);

    expect(find.text('Totals'), findsOneWidget);
    expect(find.bySemanticsLabel('Movies: 7, 6 monitored'), findsOneWidget);
    expect(
      find.bySemanticsLabel('On disk: 3, 42% of all movies'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Missing: 2, 60% complete'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Not out yet: 1, monitored, waiting for release'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Unmonitored: 1, no file, not watched for'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Size on disk: 14.0 GiB, 4.7 GiB per movie file'),
      findsOneWidget,
    );
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('says what the library is made of, in words and numbers', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester, movies: true);
    _seed(harness);
    await harness.pump(tester);

    expect(find.textContaining('Movies by state:'), findsNothing);
    expect(find.text('3 (42%)'), findsOneWidget);
    expect(find.text('2 (28%)'), findsOneWidget);
    expect(find.text('Announced'), findsOneWidget);
    expect(find.text('Released'), findsOneWidget);
    expect(find.text('6 (85%)'), findsWidgets);
    expect(find.text('HD-1080p'), findsOneWidget);
    expect(find.text('Any'), findsOneWidget);
    expect(find.text('classics'), findsOneWidget);
    expect(find.text('Bluray-1080p'), findsWidgets);
    expect(find.text('WEBDL-720p'), findsWidgets);
    expect(find.text('1990s'), findsWidgets);
    expect(find.text('2020s'), findsWidgets);
    expect(find.text('A24'), findsWidgets);
    expect(find.text('Pixar'), findsWidgets);
    expect(find.text('Crime'), findsWidgets);
    expect(find.textContaining('series'), findsNothing);
    expect(find.textContaining('episode'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('counts a movie in the queue as the library does', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester, movies: true);
    harness.server.library.items = [
      film(1, queue: QueueEffect.downloading),
      film(2, queue: QueueEffect.needsAttention),
      film(3),
    ];
    await harness.pump(tester);

    expect(
      find.bySemanticsLabel('Downloading: 1, in the download queue'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Needs attention: 1, a download failed or will not import',
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Missing: 1, 0% complete'), findsOneWidget);
    expect(find.text('1 (33%)'), findsNWidgets(3));
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('decades are listed oldest first', (tester) async {
    final harness = await StatsHarness.start(tester, movies: true);
    _seed(harness);
    await harness.pump(tester);

    final order = [
      for (final label in ['1990s', '2000s', '2010s', '2020s'])
        tester.getTopLeft(find.text(label).first).dy,
    ];
    expect(order, [...order]..sort());
    await harness.stop(tester);
  });

  testWidgets('shows a chart as a table and back', (tester) async {
    final harness = await StatsHarness.start(tester, movies: true);
    _seed(harness);
    await harness.pump(tester);

    final toggle = find.text('Show as table').first;
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    expect(
      tester
          .getSize(
            find.ancestor(of: toggle, matching: find.byType(TextButton)).first,
          )
          .height,
      greaterThanOrEqualTo(48),
    );
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(find.text('Show as chart'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('On disk'), findsWidgets);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('table-header')),
        matching: find.text('Movies'),
      ),
      findsOneWidget,
    );
    expect(find.text('Episodes'), findsNothing);
    await tester.tap(find.text('Show as chart'));
    await tester.pumpAndSettle();
    expect(find.text('Show as chart'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('says so when the library has no movies', (tester) async {
    final harness = await StatsHarness.start(tester, movies: true);
    await harness.pump(tester);

    expect(
      find.text('There are no movies in this library yet.'),
      findsOneWidget,
    );
    expect(find.text('Library'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('says a failed read and reads again on retry', (tester) async {
    final harness = await StatsHarness.start(tester, movies: true);
    _seed(harness);
    harness.server.library.failure = const Unreachable();
    await harness.pump(tester);

    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Movies by state'), findsNothing);
    harness.server.library.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Movies by state'), findsOneWidget);
    expect(find.text('Totals'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('reads the library again from the refresh button', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester, movies: true);
    _seed(harness);
    await harness.pump(tester);
    expect(find.text('Movies by state'), findsOneWidget);

    harness.server.library.items = [film(1, quality: 'SDTV', size: gib)];
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.text('1 (100%)'), findsWidgets);
    expect(find.text('Bluray-1080p'), findsNothing);
    expect(find.text('SDTV'), findsOneWidget);
    await harness.stop(tester);
  });

  for (final (width, scale) in [(320.0, 2.0), (400.0, 2.0), (400.0, 1.0)]) {
    for (final trueBlack in [false, true]) {
      testWidgets('is accessible at ${width.round()} dp and '
          '${(scale * 100).round()}% text'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await StatsHarness.start(
          tester,
          size: Size(width, 640),
          movies: true,
        );
        _seed(harness);
        await harness.pump(tester, textScale: scale, trueBlack: trueBlack);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, pages: 160);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }
}
