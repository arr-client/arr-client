library;

import 'package:arr_client/features/statistics/group_chart.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'movie_support.dart';
import 'support.dart';

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target, warnIfMissed: false);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a genre slice opens the library with that genre chosen', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    await harness.pump(tester);

    await _tap(tester, find.bySemanticsLabel('Open 2 series in Drama'));

    expect(harness.location, '/library');
    final request = harness.requested(tester)!;
    expect(request.kind, MediaKind.series);
    expect(request.instanceId, harness.id);
    expect(
      request.filters,
      const LibraryFilters(
        facets: {
          facetGenre: {'Drama'},
        },
      ),
    );
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('each group opens the library with its own filter', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    await harness.pump(tester);
    final instance = harness.id;

    final cases = <String, LibraryFilters>{
      'Open 1 series in Netflix': const LibraryFilters(
        facets: {
          facetNetwork: {'Netflix'},
        },
      ),
      'Open 1 series in kids': LibraryFilters(
        tags: {InstanceOptionId(instance, 7)},
      ),
      'Open 1 series in HD-1080p': LibraryFilters(
        qualityProfiles: {InstanceOptionId(instance, 1)},
      ),
      'Open 1 series in Ended': const LibraryFilters(
        facets: {
          facetStatus: {'ended'},
        },
      ),
      'Open 1 series in Anime': const LibraryFilters(
        facets: {
          facetSeriesType: {'anime'},
        },
      ),
    };
    for (final MapEntry(key: label, value: filters) in cases.entries) {
      await _tap(tester, find.bySemanticsLabel(label).first);
      expect(harness.requested(tester)?.filters, filters, reason: label);
      harness.router.go('/');
      await tester.pumpAndSettle();
    }
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('tapping the ring itself opens the biggest slice', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    await harness.pump(tester);

    final rings = find.byKey(const ValueKey('donut'));
    final genres = rings.last;
    await tester.ensureVisible(genres);
    await tester.pumpAndSettle();
    final box = tester.getRect(genres);
    await tester.tapAt(box.center + Offset(12, -box.height * 0.4));
    await tester.pumpAndSettle();

    expect(harness.location, '/library');
    expect(harness.requested(tester)!.filters.facets, const {
      facetGenre: {'Drama'},
    });
    await harness.stop(tester);
  });

  testWidgets('a tap on the hole of the ring opens nothing', (tester) async {
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    await harness.pump(tester);

    final genres = find.byKey(const ValueKey('donut')).last;
    await tester.ensureVisible(genres);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(genres));
    await tester.pumpAndSettle();

    expect(harness.location, '/');
    expect(harness.requested(tester), isNull);
    await harness.stop(tester);
  });

  testWidgets('the totals open the library, the missing ones the wanted list', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester, wanted: true);
    seedLibrary(harness);
    await harness.pump(tester);

    final series = find.bySemanticsLabel('Series: 2, 2 monitored, 1 complete');
    final node = tester.getSemantics(series);
    expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
    expect(node.hint, 'Open the series library');
    expect(tester.getSize(series).height, greaterThanOrEqualTo(48));
    await _tap(tester, series);
    expect(harness.location, '/library');
    expect(harness.requested(tester)!.filters, const LibraryFilters());

    harness.router.go('/');
    await tester.pumpAndSettle();
    await _tap(tester, find.bySemanticsLabel('Missing: 5, 77% complete'));
    expect(harness.location, '/more/wanted');
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('a service without a wanted list shows Missing as plain text', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    await harness.pump(tester);

    final missing = find.bySemanticsLabel('Missing: 5, 77% complete');
    final node = tester.getSemantics(missing);
    expect(node.getSemanticsData().flagsCollection.isButton, isFalse);
    expect(node.hint, isEmpty);
    await _tap(tester, missing);
    expect(harness.location, '/');
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('a field the library cannot filter by is not tappable', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    harness.server.library.facets = {facetGenre};
    await harness.pump(tester);

    expect(find.bySemanticsLabel('Open 2 series in Drama'), findsOneWidget);
    expect(find.bySemanticsLabel('Open 1 series in Netflix'), findsNothing);
    expect(find.bySemanticsLabel('Open 1 series in Ended'), findsNothing);
    expect(find.bySemanticsLabel('Open 1 series in Anime'), findsOneWidget);
    expect(find.bySemanticsLabel('Netflix: 1 (50%)'), findsOneWidget);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the Other slice and an unknown status open nothing', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester);
    harness.server.library.items = [
      for (var i = 0; i < 10; i++)
        show(
          i,
          network: 'Net $i',
          status: i == 0 ? SeriesStatus.unknown : SeriesStatus.continuing,
        ),
    ];
    await harness.pump(tester);

    expect(find.bySemanticsLabel('Other: 2 (20%)'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Open .* in Other')), findsNothing);
    expect(find.bySemanticsLabel('Unknown: 1 (10%)'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Open 9 series in Continuing'),
      findsOneWidget,
    );
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the legend names every slice with its count and percent', (
    tester,
  ) async {
    final harness = await StatsHarness.start(tester);
    seedLibrary(harness);
    await harness.pump(tester);

    final legend = find.ancestor(
      of: find.text('Netflix'),
      matching: find.byType(SliceRow),
    );
    expect(legend, findsOneWidget);
    expect(
      find.descendant(of: legend, matching: find.text('1 (50%)')),
      findsOneWidget,
    );
    expect(tester.getSize(legend).height, greaterThanOrEqualTo(48));
    await harness.stop(tester);
  });

  testWidgets('the slices of one ring add up to the whole', (tester) async {
    final harness = await StatsHarness.start(tester);
    harness.server.library.items = [
      for (var i = 0; i < 12; i++)
        show(i, network: 'Net ${i % 11}', size: 1024 * (i + 1)),
    ];
    await harness.pump(tester);

    final networks = find.byType(DonutRing).at(3);
    final ring = tester.widget<DonutRing>(networks);
    expect(ring.slices.fold(0, (sum, slice) => sum + slice.count), 12);
    expect(ring.slices, hasLength(9));
    expect(ring.slices.last.label, 'Other');
    expect(ring.slices.last.count, 3);
    await harness.stop(tester);
  });

  testWidgets('the movie genres open the library of films', (tester) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester, movies: true);
    harness.server.library.items = [
      film(1, genres: const ['Drama', 'Crime']),
      film(2, genres: const ['Drama']),
      film(3, studio: 'Pixar'),
    ];
    await harness.pump(tester);

    await _tap(tester, find.bySemanticsLabel('Open 3 movies in Drama'));
    expect(harness.location, '/library');
    final request = harness.requested(tester)!;
    expect(request.kind, MediaKind.movie);
    expect(request.filters.facets, const {
      facetGenre: {'Drama'},
    });
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the movie totals open the right view', (tester) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(
      tester,
      movies: true,
      wanted: true,
    );
    harness.server.library.items = [
      film(1, quality: 'Bluray-1080p', size: gib),
      film(2),
      film(3, queue: QueueEffect.downloading),
      film(4, monitored: false),
    ];
    await harness.pump(tester);

    Future<void> open(String label) async {
      await _tap(tester, find.bySemanticsLabel(label));
    }

    await open('On disk: 1, 25% of all movies');
    expect(harness.requested(tester)!.filters.quick, 'downloaded');
    harness.router.go('/');
    await tester.pumpAndSettle();

    await open('Downloading: 1, in the download queue');
    expect(harness.requested(tester)!.filters.states, {ItemState.downloading});
    harness.router.go('/');
    await tester.pumpAndSettle();

    await open('Unmonitored: 1, no file, not watched for');
    expect(harness.requested(tester)!.filters.states, {ItemState.unmonitored});
    harness.router.go('/');
    await tester.pumpAndSettle();

    await open('Missing: 1, 33% complete');
    expect(harness.location, '/more/wanted');
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('decades and file qualities are bars with no text twin', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatsHarness.start(tester, movies: true);
    harness.server.library.items = [
      film(1, year: 1994, quality: 'Bluray-1080p', size: gib),
      film(2, year: 1999, quality: 'WEBDL-720p', size: gib),
      film(3, year: 2003),
    ];
    await harness.pump(tester);

    expect(find.byType(GroupBars), findsNWidgets(2));
    expect(find.text('1990s'), findsOneWidget);
    expect(find.text('2000s'), findsOneWidget);
    expect(find.text('Bluray-1080p'), findsOneWidget);
    expect(find.bySemanticsLabel('1990s: 2 (66%)'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Open .* in 1990s')), findsNothing);
    semantics.dispose();
    await harness.stop(tester);
  });

  for (final trueBlack in [false, true]) {
    testWidgets('the charts are accessible at 320 dp and 200% text'
        '${trueBlack ? ', in true black' : ''}', (tester) async {
      final semantics = tester.ensureSemantics();
      final harness = await StatsHarness.start(
        tester,
        size: const Size(320, 640),
        wanted: true,
      );
      seedLibrary(harness);
      await harness.pump(tester, textScale: 2, trueBlack: trueBlack);

      expect(tester.takeException(), isNull);
      await expectAccessibleThroughout(tester, pages: 120);
      semantics.dispose();
      await harness.stop(tester);
    });
  }
}
