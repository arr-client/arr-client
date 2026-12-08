library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../text_fits.dart';
import 'support.dart';

const _gib = 1024 * 1024 * 1024;

void main() {
  testWidgets('shows the totals of the library', (tester) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    await harness.pump(tester);

    expect(find.text('Totals'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Series: 2, 2 monitored, 1 complete'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Seasons: 3, 2 complete'), findsOneWidget);
    expect(find.bySemanticsLabel('Episodes: 28, 22 monitored'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Episode files: 17, 60% downloaded'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Missing: 5, 77% complete'), findsOneWidget);
    expect(find.text('4.0 GiB'), findsOneWidget);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('says what the library is made of, in words and numbers', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    await harness.pump(tester);

    expect(find.textContaining('Series by status:'), findsNothing);
    expect(find.textContaining('Episodes by state:'), findsNothing);
    expect(find.byKey(const ValueKey('donut')), findsNWidgets(6));
    expect(find.text('Continuing'), findsOneWidget);
    expect(find.text('Ended'), findsOneWidget);
    expect(find.text('Unaired or unmonitored'), findsOneWidget);
    expect(find.text('HD-1080p'), findsOneWidget);
    expect(find.text('kids'), findsOneWidget);
    expect(find.text('1 (100%)'), findsOneWidget);
    expect(find.text('HBO'), findsOneWidget);
    expect(find.text('Netflix'), findsOneWidget);
    expect(find.text('Drama'), findsOneWidget);
    expect(find.text('2 (66%)'), findsOneWidget);
    expect(find.text('1 (33%)'), findsOneWidget);
    expect(find.text('Anime'), findsNWidgets(2));
    await harness.stop(tester);
  });

  testWidgets('shows a chart as a table and back', (tester) async {
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    await harness.pump(tester);

    final toggle = find.text('Show as table').at(2);
    expect(
      tester
          .getSize(
            find.ancestor(of: toggle, matching: find.byType(TextButton)).first,
          )
          .height,
      greaterThanOrEqualTo(48),
    );
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('Show as chart'), findsOneWidget);
    expect(find.byKey(const ValueKey('donut')), findsNWidgets(5));

    await tester.tap(find.text('Show as chart'));
    await tester.pumpAndSettle();
    expect(find.text('Name'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('counts what aired and what was downloaded per period', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    harness.server.aired.addAll([
      aired(DateTime(2026, 11, 25, 20), hasFile: true),
      aired(DateTime(2026, 11, 25, 21), id: 2, hasFile: true),
      aired(DateTime(2026, 11, 20, 20), id: 3),
      aired(DateTime(2026, 11, 26, 20), id: 4),
      aired(DateTime(2026, 10, 20, 20), id: 5, hasFile: true),
    ]);
    harness.server.history.addAll([
      imported(DateTime(2026, 11, 25, 22), size: '${2 * _gib}'),
      imported(DateTime(2026, 11, 25, 23), id: 2, size: '${_gib ~/ 2}'),
      imported(DateTime(2026, 11, 20, 8), id: 3),
      HistoryEvent(
        id: 4,
        eventType: HistoryEventType.grabbed,
        date: DateTime(2026, 11, 25, 9).toUtc(),
        sourceTitle: 'Grab',
        details: {'size': '$_gib'},
      ),
    ]);
    await harness.pump(tester);

    expect(
      find.text(
        'Downloaded 2 of 3 episodes that aired in the last 30 days, 66%.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('2.5 GiB downloaded in the last 30 days, 3 files imported.'),
      findsOneWidget,
    );

    await tester.tap(find.text('7 days'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Downloaded 2 of 3 episodes that aired in the last 7 days, 66%.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('90 days'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Downloaded 3 of 4 episodes that aired in the last 90 days, 75%.',
      ),
      findsOneWidget,
    );

    expect(harness.server.calendarReads, 1);
    expect(harness.server.historyReads, 1);
    expect(harness.server.library.listed, 1);
    expect(harness.server.calendarFrom, DateTime(2026, 8, 29));
    expect(harness.server.calendarTo, DateTime(2026, 11, 27));
    expect(harness.server.historySince, DateTime(2026, 8, 29));
    await harness.stop(tester);
  });

  testWidgets('lists the periods in a table', (tester) async {
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    harness.server.aired.add(aired(DateTime(2026, 11, 25, 20), hasFile: true));
    harness.server.history.add(
      imported(DateTime(2026, 11, 25, 22), size: '$_gib'),
    );
    await harness.pump(tester);

    await tester.tap(find.text('7 days'));
    await tester.pumpAndSettle();
    final toggle = find.text('Show as table').first;
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(find.text('Period'), findsOneWidget);
    expect(find.text('Aired'), findsOneWidget);
    expect(find.textContaining('Nov 25'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('says when the server gave no sizes', (tester) async {
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    harness.server.history.add(imported(DateTime(2026, 11, 25, 22)));
    await harness.pump(tester);

    expect(
      find.text(
        '1 files were imported in the last 30 days. '
        'Sonarr did not report their sizes.',
      ),
      findsOneWidget,
    );
    await harness.stop(tester);
  });

  testWidgets('keeps the library when the activity cannot be read', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    harness.server.calendarFailure = const Unreachable();
    harness.server.historyFailure = const Unreachable();
    await harness.pump(tester);

    expect(find.text('Totals'), findsOneWidget);
    expect(find.text('Activity over time'), findsNothing);
    expect(find.text('Retry'), findsWidgets);
    await harness.stop(tester);
  });

  testWidgets('says that the networks are the top eight and the rest', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester);
    harness.server.library.items = [
      for (var i = 0; i < 10; i++)
        show(i, network: 'Net $i', size: 1024 * (10 + i)),
    ];
    await harness.pump(tester);

    expect(find.text('The 8 biggest, and the rest as Other.'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);
    expect(find.text('2 (20%)'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('an empty library says so', (tester) async {
    final harness = await StatsHarness.start(tester);
    await harness.pump(tester);

    expect(
      find.text('There are no series in this library yet.'),
      findsOneWidget,
    );
    expect(find.text('Series by status'), findsNothing);
    expect(find.byKey(const ValueKey('donut')), findsNothing);
    await harness.stop(tester);
  });

  for (final width in [320.0, 400.0]) {
    testWidgets('is accessible at ${width.round()} dp and 200% text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final harness = await StatsHarness.start(tester, size: Size(width, 640));
      seedLibrary(harness);
      harness.server.aired.add(
        aired(DateTime(2026, 11, 25, 20), hasFile: true),
      );
      harness.server.history.add(
        imported(DateTime(2026, 11, 25, 22), size: '$_gib'),
      );
      await harness.pump(tester, textScale: 2);

      expect(tester.takeException(), isNull);
      await expectAccessibleThroughout(tester, pages: 120);
      semantics.dispose();
      await harness.stop(tester);
    });
  }

  testWidgets('the range chips show whole labels at large text', (
    tester,
  ) async {
    final harness = await StatsHarness.start(
      tester,
      size: const Size(320, 20000),
    );
    seedLibrary(harness);
    await harness.pump(tester, textScale: 3);

    expectChipLabelsFit(['7 days', '30 days']);
    await harness.stop(tester);
  });
}
