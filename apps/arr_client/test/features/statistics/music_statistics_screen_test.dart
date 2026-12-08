library;

import 'package:arr_client/features/statistics/music_statistics_screen.dart';
import 'package:arr_client/features/statistics/statistics_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../text_fits.dart';
import 'music_support.dart';
import 'support.dart';

void _seed(StatsHarness harness, {List<Artist>? artists}) {
  harness.server.library
    ..serverOptions = const [
      ServerOption(
        kind: ServerOptionKind.qualityProfile,
        id: 1,
        label: 'Lossless',
      ),
      ServerOption(
        kind: ServerOptionKind.qualityProfile,
        id: 2,
        label: 'Standard',
      ),
      ServerOption(kind: ServerOptionKind.tag, id: 7, label: 'vinyl'),
    ]
    ..items = artists ?? collection();
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target, warnIfMissed: false);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a music service gets the music statistics and no other reads', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester, music: true);
    _seed(harness);
    await harness.pump(tester);

    expect(find.byType(StatisticsScreen), findsOneWidget);
    expect(find.byType(MusicStatisticsScreen), findsOneWidget);
    expect(harness.server.calendarReads, 0);
    expect(harness.server.historyReads, 0);
    expect(find.text('Statistics'), findsOneWidget);
    expect(find.text('Tunes'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('shows the totals of the music, each as one sentence', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester, music: true);
    _seed(harness);
    await harness.pump(tester);

    expect(find.bySemanticsLabel('Artists: 4, in the library'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Monitored: 3, 75% of all artists'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Albums: 7, 66 tracks in monitored albums'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Tracks on disk: 44, 66% of all tracks'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Missing tracks: 22, in monitored albums'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('^Size on disk: 9.0 GiB')), findsOne);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('says what the music is made of, in words and numbers', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester, music: true);
    _seed(harness);
    await harness.pump(tester);

    expect(find.text('Tracks on disk and missing'), findsOneWidget);
    expect(find.text('44 (66%)'), findsOneWidget);
    expect(find.text('22 (33%)'), findsOneWidget);
    expect(find.text('Artists by quality profile'), findsOneWidget);
    expect(find.text('Lossless'), findsOneWidget);
    expect(find.text('Standard'), findsOneWidget);
    expect(find.text('Size by artist, top ten'), findsOneWidget);
    expect(find.text('6.0 GiB (66%)'), findsOneWidget);
    expect(find.text('Artists by type'), findsOneWidget);
    expect(find.text('Person'), findsOneWidget);
    expect(find.text('Group'), findsOneWidget);
    expect(find.text('Artists by tag'), findsOneWidget);
    expect(find.text('vinyl'), findsOneWidget);
    expect(find.textContaining('series'), findsNothing);
    expect(find.textContaining('movie'), findsNothing);
    expect(find.textContaining('episode'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('ranks the ten biggest artists by size, biggest first', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester, music: true);
    _seed(
      harness,
      artists: [
        for (var id = 1; id <= 12; id++)
          singer(id, albums: 1, files: id, tracks: id, size: id * gib),
        singer(13, albums: 1, tracks: 5),
      ],
    );
    await harness.pump(tester);

    expect(find.text('Artist 12'), findsOneWidget);
    expect(find.text('Artist 3'), findsOneWidget);
    expect(find.text('Artist 2'), findsNothing);
    expect(find.text('Artist 13'), findsNothing);
    final order = [
      for (final id in [12, 11, 10, 3])
        tester.getTopLeft(find.text('Artist $id')).dy,
    ];
    expect(order, [...order]..sort());
    await harness.stop(tester);
  });

  testWidgets('shows a chart as a table and back', (tester) async {
    final harness = await StatsHarness.start(tester, music: true);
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
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('table-header')),
        matching: find.text('Tracks'),
      ),
      findsOneWidget,
    );
    expect(find.text('Episodes'), findsNothing);
    await tester.tap(find.text('Show as chart'));
    await tester.pumpAndSettle();
    expect(find.text('Show as chart'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('the size chart has a table with tracks and size', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester, music: true);
    _seed(harness);
    await harness.pump(tester);

    final toggle = find.text('Show as table').at(2);
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(find.text('Tracks'), findsOneWidget);
    expect(find.text('Size'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('each figure opens the library filtered to it', (tester) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester, music: true);
    _seed(harness);
    await harness.pump(tester);
    final instance = harness.id;

    final cases = <String, LibraryFilters>{
      'Artists: 4, in the library': const LibraryFilters(),
      'Monitored: 3, 75% of all artists': const LibraryFilters(monitored: true),
      'Missing tracks: 22, in monitored albums': const LibraryFilters(
        quick: 'missing',
      ),
      'Tracks on disk: 44, 66% of all tracks': const LibraryFilters(
        states: {ItemState.downloaded, ItemState.partial},
      ),
      'Open 2 artists in Lossless': LibraryFilters(
        qualityProfiles: {InstanceOptionId(instance, 1)},
      ),
      'Open 1 artist in vinyl': LibraryFilters(
        tags: {InstanceOptionId(instance, 7)},
      ),
      'Open 1 artist in Group': const LibraryFilters(
        facets: {
          facetArtistType: {'Group'},
        },
      ),
      'Open the artists with 44 tracks on disk': const LibraryFilters(
        states: {ItemState.downloaded, ItemState.partial},
      ),
      'Open the artists with 22 missing tracks': const LibraryFilters(
        quick: 'missing',
      ),
    };
    for (final MapEntry(key: label, value: filters) in cases.entries) {
      await _tap(tester, find.bySemanticsLabel(label).first);
      expect(harness.location, '/library', reason: label);
      final request = harness.requested(tester)!;
      expect(request.kind, MediaKind.artist, reason: label);
      expect(request.instanceId, instance, reason: label);
      expect(request.filters, filters, reason: label);
      harness.router.go('/');
      await tester.pumpAndSettle();
    }
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('says so when the library has no artists', (tester) async {
    final harness = await StatsHarness.start(tester, music: true);
    await harness.pump(tester);

    expect(
      find.text('There are no artists in this library yet.'),
      findsOneWidget,
    );
    expect(find.text('Tracks on disk and missing'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('says a failed read and reads again on retry', (tester) async {
    final harness = await StatsHarness.start(tester, music: true);
    _seed(harness);
    harness.server.library.failure = const Unreachable();
    await harness.pump(tester);

    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Tracks on disk and missing'), findsNothing);
    harness.server.library.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Tracks on disk and missing'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('keeps long artist names inside their rows', (tester) async {
    final harness = await StatsHarness.start(
      tester,
      size: const Size(320, 640),
      music: true,
    );
    const long = 'Long Named Philharmonic Orchestra';
    _seed(
      harness,
      artists: [
        singer(1, title: long, albums: 1, files: 3, tracks: 3, size: gib),
      ],
    );
    await harness.pump(tester, textScale: 2);

    expectTextFits(find.textContaining('Philharmonic'));
    expect(tester.takeException(), isNull);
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
          size: Size(width, width == 400 && scale == 1 ? 4000 : 640),
          music: true,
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
