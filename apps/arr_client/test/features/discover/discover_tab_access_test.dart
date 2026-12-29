library;

import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../text_fits.dart';
import 'tab_support.dart';

const _long = 'A Very Long Title That Must Wrap Over Several Lines Of A Card';

void _seed(TabSeerr seerr) {
  seerr
    ..pages[DiscoveryCategory.trending] = tabPage([
      entry(1, _long, availability: Availability.available),
      entry(
        2,
        'Half Show',
        type: DiscoveryMediaType.series,
        availability: Availability.partial,
      ),
      entry(3, 'Asked Film', requestStatus: RequestStatus.pending),
    ])
    ..pages[DiscoveryCategory.popularMovies] = tabPage([entry(5, 'Big Movie')])
    ..pages[DiscoveryCategory.popularSeries] = const Err(Unreachable())
    ..pages[DiscoveryCategory.upcomingMovies] = tabPage([
      entry(7, 'Soon Film', releaseDate: DateTime(2026, 12, 25)),
    ])
    ..genreAnswers[DiscoveryMediaType.movie] = const Ok([
      DiscoveryFacet(kind: DiscoveryFacetKind.genre, id: 28, name: 'Action'),
      DiscoveryFacet(
        kind: DiscoveryFacetKind.genre,
        id: 35,
        name: 'Science Fiction And Fantasy',
      ),
    ])
    ..genreAnswers[DiscoveryMediaType.series] = const Ok([
      DiscoveryFacet(kind: DiscoveryFacetKind.genre, id: 18, name: 'Drama'),
    ]);
}

Finder _scrollable() => find
    .descendant(
      of: find.byType(DiscoverBrowse),
      matching: find.byType(Scrollable),
    )
    .first;

void main() {
  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('fits 320 dp from 100% to 300% text and is accessible, '
        '$name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final home = await TabHarness.start(
        tester,
        size: const Size(320, 14000),
        permissions: TabHarness.managing,
        seed: (seerr) {
          _seed(seerr);
          seerr.waiting = const RequestBoard(
            counts: RequestCounts(
              pending: 2,
              processing: 0,
              available: 0,
              declined: 0,
              failed: 0,
            ),
            scope: RequestScope.everyone,
          );
        },
      );
      await home.pump(tester, trueBlack: black, now: DateTime(2026, 12, 24));

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(find.textContaining('A Very Long Title'));
        expectTextFits(find.text('Trending'));
        expectTextFits(find.text('Could not read Popular series'));
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      await home.stop(tester);
    });
  }

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('the failed approval check fits 320 dp at 100% and 300% '
        'text, is a live region and has a 48 dp Retry, $name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final home = await TabHarness.start(
        tester,
        size: const Size(320, 2400),
        permissions: TabHarness.managing,
        seed: (seerr) {
          _seed(seerr);
          seerr.boardFails = true;
        },
      );
      await home.pump(tester, trueBlack: black, now: DateTime(2026, 12, 24));

      const note = 'Could not check for requests waiting for approval';
      for (final scale in [1.0, 3.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(find.text(note));
        final retry = find.widgetWithText(TextButton, 'Retry').first;
        expectTextFits(
          find.descendant(of: retry, matching: find.text('Retry')),
        );
        final size = tester.getSize(retry);
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(
          tester.getSemantics(find.bySemanticsLabel(note)),
          isSemantics(isLiveRegion: true),
        );
      }
      await home.stop(tester);
    });
  }

  testWidgets('every poster reads as title, state and position', (
    tester,
  ) async {
    final home = await TabHarness.start(tester, seed: _seed);
    await home.pump(tester, now: DateTime(2026, 12, 24));

    expect(
      find.bySemanticsLabel(RegExp('^Half Show, Partly available, Series')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^Asked Film, Requested, Movie')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Trending, 3 titles'), findsOneWidget);
    await home.stop(tester);
  });
}
