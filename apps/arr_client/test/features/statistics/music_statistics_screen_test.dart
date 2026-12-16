library;

import 'dart:async';

import 'package:arr_client/features/statistics/chart_card.dart';
import 'package:arr_client/features/statistics/music_composition_block.dart';
import 'package:arr_client/features/statistics/music_statistics_screen.dart';
import 'package:arr_client/features/statistics/statistics_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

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
        singer(13, albums: 1, files: 5, tracks: 5),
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

    final toggle = find.text('Show as table').at(3);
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

  group('albums by type', () {
    const counts = [
      AlbumTypeCount(type: 'Single', count: 16),
      AlbumTypeCount(type: 'Album', count: 2),
      AlbumTypeCount(type: 'EP', count: 12),
      AlbumTypeCount(type: 'Broadcast', count: 1),
      AlbumTypeCount(type: 'Soundtrack', count: 1),
    ];

    Future<StatsHarness> start(
      WidgetTester tester, {
      Size size = const Size(400, 4000),
      AlbumTypeLibrary? library,
      List<AlbumTypeCount> given = counts,
    }) async {
      final fake = library ?? AlbumTypeLibrary();
      fake.counts = given;
      final harness = await StatsHarness.start(
        tester,
        size: size,
        music: true,
        library: fake,
      );
      _seed(harness);
      return harness;
    }

    testWidgets('names each type in words, the biggest first', (tester) async {
      final harness = await start(tester);
      await harness.pump(tester);

      expect(find.text('All albums by type'), findsOneWidget);
      final order = [
        for (final name in ['Single', 'EP', 'Album', 'Broadcast', 'Soundtrack'])
          tester.getTopLeft(find.text(name).last).dy,
      ];
      expect(order, [...order]..sort());
      await harness.stop(tester);
    });

    testWidgets('has a table with the albums of each type', (tester) async {
      final harness = await start(tester);
      await harness.pump(tester);

      final toggle = find.text('Show as table').at(5);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('table-header')),
          matching: find.text('Albums'),
        ),
        findsOneWidget,
      );
      expect(find.text('Soundtrack'), findsWidgets);
      expect(find.text('16'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      await harness.stop(tester);
    });

    testWidgets('is left out when the server has no album', (tester) async {
      final harness = await start(tester, given: const []);
      await harness.pump(tester);

      expect(find.text('All albums by type'), findsNothing);
      expect(find.text('Artists by type'), findsOneWidget);
      await harness.stop(tester);
    });

    testWidgets('is not asked of a library that does not offer it', (
      tester,
    ) async {
      final harness = await StatsHarness.start(tester, music: true);
      _seed(harness);
      await harness.pump(tester);

      expect(find.text('All albums by type'), findsNothing);
      expect(find.text('Artists by type'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await harness.stop(tester);
    });

    testWidgets('says a failed read, keeps the rest and reads again', (
      tester,
    ) async {
      final library = AlbumTypeLibrary()..countsFailure = const Unreachable();
      final harness = await start(tester, library: library);
      await harness.pump(tester);

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('All albums by type'), findsNothing);
      expect(find.text('Tracks on disk and missing'), findsOneWidget);
      expect(find.text('Artists by type'), findsOneWidget);
      library.countsFailure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsNothing);
      expect(find.text('All albums by type'), findsOneWidget);
      expect(library.countsRead, 2);
      await harness.stop(tester);
    });

    testWidgets('refresh reads the albums again', (tester) async {
      final library = AlbumTypeLibrary();
      final harness = await start(tester, library: library);
      await harness.pump(tester);
      expect(library.countsRead, 1);

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(library.countsRead, 2);
      await harness.stop(tester);
    });

    testWidgets('says plainly that a library is too large, with Retry only', (
      tester,
    ) async {
      final library = AlbumTypeLibrary()
        ..countsFailure = const MalformedResponse(tooLarge: true);
      final harness = await start(tester, library: library);
      await harness.pump(tester);

      expect(
        find.textContaining('too large to count its album types'),
        findsOneWidget,
      );
      expect(find.textContaining('other figures are fine'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlbumTypesFailure),
          matching: find.byIcon(Icons.error_outline),
        ),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('All albums by type'), findsNothing);
      expect(find.text('Tracks on disk and missing'), findsOneWidget);
      expect(find.textContaining('reply could not be read'), findsNothing);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(minutes: 5));
      await tester.pumpAndSettle();
      expect(library.countsRead, 1);

      library.countsFailure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(library.countsRead, 2);
      expect(find.text('All albums by type'), findsOneWidget);
      expect(find.textContaining('too large'), findsNothing);
      await harness.stop(tester);
    });

    testWidgets('another failure does not claim the library is too large', (
      tester,
    ) async {
      final library = AlbumTypeLibrary()..countsFailure = const Unreachable();
      final harness = await start(tester, library: library);
      await harness.pump(tester);

      expect(
        find.descendant(
          of: find.byType(AlbumTypesFailure),
          matching: find.byIcon(Icons.error_outline),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('too large'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      await harness.stop(tester);
    });

    testWidgets('has its own progress bar while the albums are read', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final library = AlbumTypeLibrary()..countsGate = Completer<void>();
      final harness = await start(tester, library: library);
      await harness.pump(tester, settled: false);

      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.bySemanticsLabel('Loading from Tunes'), findsOneWidget);
      expect(find.text('Tracks on disk and missing'), findsOneWidget);
      expect(find.text('All albums by type'), findsNothing);
      expect(library.countsRead, 1);

      library.countsGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.text('All albums by type'), findsOneWidget);
      expect(library.countsRead, 1);
      semantics.dispose();
      await harness.stop(tester);
    });

    testWidgets(
      'keeps the figures it had, marked as saved, when a read fails',
      (tester) async {
        final library = AlbumTypeLibrary();
        final harness = await start(tester, library: library);
        await harness.pump(tester);
        expect(find.textContaining('Saved data'), findsNothing);

        library.countsFailure = const Unreachable();
        await tester.tap(find.byTooltip('Refresh'));
        await tester.pumpAndSettle();

        expect(find.text('All albums by type'), findsOneWidget);
        expect(find.text('Single'), findsWidgets);
        expect(find.textContaining('Saved data'), findsWidgets);
        expect(find.text('Retry'), findsWidgets);
        expect(library.countsRead, 2);
        await harness.stop(tester);
      },
    );

    testWidgets('is not read again by a rebuild or by coming back to the app', (
      tester,
    ) async {
      final library = AlbumTypeLibrary();
      final harness = await start(tester, library: library);
      await harness.pump(tester);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(library.countsRead, 1);
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
      await harness.stop(tester);
    });

    testWidgets('keeps a long type name inside its row', (tester) async {
      final harness = await start(
        tester,
        size: const Size(320, 640),
        given: const [
          AlbumTypeCount(type: 'Compilation of Live Studio Sessions', count: 4),
          AlbumTypeCount(type: 'Album', count: 3),
        ],
      );
      await harness.pump(tester, textScale: 3);

      expectTextFits(find.textContaining('Compilation'));
      expect(tester.takeException(), isNull);
      await harness.stop(tester);
    });

    for (final (width, scale) in [(320.0, 2.0), (320.0, 3.0), (400.0, 1.0)]) {
      testWidgets('is accessible in three themes at ${width.round()} dp and '
          '${(scale * 100).round()}% text', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await start(
          tester,
          size: Size(width, width == 400 ? 4000 : 640),
        );
        await harness.pump(tester, textScale: scale);

        expect(find.text('All albums by type'), findsWidgets);
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, pages: 200);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  });

  group('most missing', () {
    List<Artist> gaps() => [
      ...collection(),
      singer(5, title: 'Wide', tracks: 40, files: 10),
      singer(6, title: 'Gone', tracks: 30, monitored: false),
    ];

    Future<StatsHarness> start(
      WidgetTester tester, {
      List<Artist>? artists,
      Size size = const Size(400, 4000),
      double textScale = 1,
      bool trueBlack = false,
    }) async {
      final harness = await StatsHarness.start(tester, size: size, music: true);
      harness.server.library.route = (ref) => ModuleRoute(
        instanceId: ref.instanceId,
        path: 'artist/${ref.remoteId}',
      );
      _seed(harness, artists: artists ?? gaps());
      await harness.pump(tester, textScale: textScale, trueBlack: trueBlack);
      return harness;
    }

    testWidgets('lists the artists by missing tracks, worst first', (
      tester,
    ) async {
      final harness = await start(tester);

      expect(find.text('Most missing'), findsOneWidget);
      final wide = tester.getTopLeft(find.text('Wide 5')).dy;
      final three = tester.getTopLeft(find.text('Artist 3').first).dy;
      final two = tester.getTopLeft(find.text('Artist 2').first).dy;
      expect(wide, lessThan(three));
      expect(three, lessThan(two));
      expect(find.text('30 tracks missing'), findsOneWidget);
      expect(find.text('12 tracks missing'), findsOneWidget);
      expect(find.text('10 tracks missing'), findsOneWidget);
      expect(find.text('75% of its tracks'), findsOneWidget);
      expect(find.text('Gone 6'), findsNothing);
      expect(find.byIcon(ItemState.missing.stateIcon), findsWidgets);
      expect(
        find.text(
          'Only monitored artists are listed. 30 missing tracks belong to '
          'unmonitored artists.',
        ),
        findsOneWidget,
      );
      await harness.stop(tester);
    });

    testWidgets('names each row for a screen reader and opens the artist', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final harness = await start(tester);

      expect(
        find.bySemanticsLabel('Wide 5, 30 tracks missing, opens the artist'),
        findsOneWidget,
      );
      await _tap(
        tester,
        find.bySemanticsLabel('Artist 3, 12 tracks missing, opens the artist'),
      );
      expect(
        harness.router.routerDelegate.currentConfiguration.last.matchedLocation,
        '/instances/x/artist/3',
      );
      semantics.dispose();
      await harness.stop(tester);
    });

    testWidgets('shows the same figures as a table', (tester) async {
      final harness = await start(tester);

      final card = find.ancestor(
        of: find.text('Most missing'),
        matching: find.byType(ChartCard),
      );
      final toggle = find.descendant(
        of: card,
        matching: find.text('Show as table'),
      );
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: card, matching: find.text('Missing tracks')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('Wide 5')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('75%')),
        findsOneWidget,
      );
      await harness.stop(tester);
    });

    testWidgets('keeps ten rows and a footer without unmonitored gaps', (
      tester,
    ) async {
      final harness = await start(
        tester,
        artists: [for (var id = 1; id <= 13; id++) singer(id, tracks: id + 20)],
      );

      expect(find.textContaining('tracks missing'), findsNWidgets(10));
      expect(find.text('Only monitored artists are listed.'), findsOneWidget);
      await harness.stop(tester);
    });

    testWidgets('has no card when no monitored artist has a gap', (
      tester,
    ) async {
      final harness = await start(
        tester,
        artists: [
          singer(1, tracks: 5, files: 5),
          singer(2, tracks: 9, monitored: false),
        ],
      );

      expect(find.text('Most missing'), findsNothing);
      await harness.stop(tester);
    });

    for (final (width, scale) in [(320.0, 2.0), (320.0, 3.0), (400.0, 1.0)]) {
      testWidgets('is accessible in three themes at ${width.round()} dp and '
          '${(scale * 100).round()}% text', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await start(
          tester,
          size: Size(width, width == 400 ? 4000 : 640),
          textScale: scale,
        );

        expect(find.text('Most missing'), findsWidgets);
        expect(tester.takeException(), isNull);
        expectColourNotAlone(tester);
        await expectAccessibleThroughout(tester, pages: 200);
        semantics.dispose();
        await harness.stop(tester);
      });
    }

    testWidgets('keeps a long artist name inside its row at 300% text', (
      tester,
    ) async {
      final harness = await start(
        tester,
        size: const Size(320, 640),
        textScale: 3,
        artists: [
          singer(
            1,
            title: 'The Extraordinarily Long Philharmonic Orchestra Name',
            tracks: 30,
          ),
        ],
      );

      expectTextFits(find.textContaining('Philharmonic'));
      expect(tester.takeException(), isNull);
      await harness.stop(tester);
    });

    for (final trueBlack in [false, true]) {
      testWidgets(
        'is dark in the dark theme${trueBlack ? ', true black' : ''}',
        (tester) async {
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          final harness = await start(tester, trueBlack: trueBlack);

          final theme = Theme.of(tester.element(find.text('Most missing')));
          expect(theme.brightness, Brightness.dark);
          final background = theme.scaffoldBackgroundColor;
          expect(background.computeLuminance(), lessThan(0.05));
          if (trueBlack) expect(background, const Color(0xFF000000));
          await harness.stop(tester);
        },
      );
    }
  });
}
