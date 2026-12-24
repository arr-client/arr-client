library;

import 'dart:async';

import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:arr_client/features/discover/discover_facet_tiles.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart' show settle;
import '../home/support.dart' show ArtworkSpy;
import 'tab_support.dart';

final _noon = DateTime(2026, 12, 24, 12);

void _seed(TabSeerr seerr) {
  seerr
    ..pages[DiscoveryCategory.trending] = tabPage([
      entry(
        1,
        'Dune Night',
        availability: Availability.available,
        poster: 'dune',
      ),
      entry(
        2,
        'Half Show',
        type: DiscoveryMediaType.series,
        availability: Availability.partial,
      ),
      entry(3, 'Asked Film', requestStatus: RequestStatus.pending),
      entry(4, 'Plain Film', poster: 'plain'),
    ])
    ..pages[DiscoveryCategory.popularMovies] = tabPage([entry(5, 'Big Movie')])
    ..pages[DiscoveryCategory.popularSeries] = tabPage([
      entry(6, 'Big Series', type: DiscoveryMediaType.series),
    ])
    ..pages[DiscoveryCategory.upcomingMovies] = tabPage([
      entry(7, 'Soon Film', releaseDate: DateTime(2026, 12, 25)),
    ])
    ..genreAnswers[DiscoveryMediaType.movie] = const Ok([
      DiscoveryFacet(kind: DiscoveryFacetKind.genre, id: 28, name: 'Action'),
      DiscoveryFacet(kind: DiscoveryFacetKind.genre, id: 35, name: 'Comedy'),
    ])
    ..genreAnswers[DiscoveryMediaType.series] = const Ok([
      DiscoveryFacet(kind: DiscoveryFacetKind.genre, id: 18, name: 'Drama'),
    ]);
}

Future<TabHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3200),
  bool artwork = true,
  ArtworkSpy? spy,
  void Function(TabSeerr seerr)? seed,
  Set<ServicePermission> permissions = TabHarness.browsing,
}) async {
  final home = await TabHarness.start(
    tester,
    size: size,
    permissions: permissions,
    seed: seed ?? _seed,
  );
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(tester, now: _noon, overrides: [?spy?.override]);
  return home;
}

Finder _card(String title) => find
    .ancestor(
      of: find.text(title, skipOffstage: false),
      matching: find.byType(PosterCard, skipOffstage: false),
    )
    .first;

void main() {
  testWidgets('Discover is a bottom destination and opens on rails', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(find.text('Discover'), findsWidgets);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(DiscoverBrowse), findsOneWidget);
    expect(find.text('Trending'), findsWidgets);
    expect(find.text('Popular movies'), findsOneWidget);
    expect(find.text('Popular series'), findsOneWidget);
    expect(find.text('Upcoming movies'), findsOneWidget);
    expect(find.text('Upcoming series'), findsOneWidget);
    expect(find.text('Search for a movie or series'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('says availability and requests in words on the poster', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(
      find.descendant(
        of: _card('Dune Night'),
        matching: find.text('Available'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _card('Half Show'),
        matching: find.text('Partly available'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _card('Asked Film'),
        matching: find.text('Requested'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _card('Plain Film'),
        matching: find.byIcon(Icons.check_circle),
      ),
      findsNothing,
    );
    expect(
      find.bySemanticsLabel(RegExp('^Dune Night, Available')),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('a poster opens the title page of its service', (tester) async {
    final home = await _open(tester);

    await tester.tap(_card('Big Movie'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item title-5'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('See all opens the full list of that category', (tester) async {
    final home = await _open(tester);

    await tester.tap(find.bySemanticsLabel('See all Popular series'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item category-popularSeries'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('genres, studios and networks open their list', (tester) async {
    final home = await _open(tester);

    await tester.scrollUntilVisible(
      find.text('Action'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(DiscoverBrowse),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Comedy'), findsOneWidget);
    expect(find.text('Drama'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Pixar'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(DiscoverBrowse),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Netflix', skipOffstage: false), findsOneWidget);
    await tester.tap(find.text('Pixar'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item facet-movie-studio-3'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a rail that fails says so and retries alone', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.pages[DiscoveryCategory.trending] = const Err(Unreachable());
      },
    );

    expect(find.text('Could not read Trending'), findsOneWidget);
    expect(find.text('Big Movie'), findsWidgets);
    home.seerr.pages[DiscoveryCategory.trending] = tabPage([
      entry(1, 'Back Again'),
    ]);
    await tester.tap(find.bySemanticsLabel('Retry Trending'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Could not read Trending'), findsNothing);
    expect(find.text('Back Again'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('a rail that is still loading says Loading and shows blocks', (
    tester,
  ) async {
    final gate = Completer<void>();
    final home = await TabHarness.start(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.gate = gate;
      },
    );
    await home.pump(tester, now: _noon);

    expect(find.bySemanticsLabel('Loading Trending'), findsOneWidget);
    expect(find.byType(PosterCard), findsNothing);
    gate.complete();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.bySemanticsLabel('Loading Trending'), findsNothing);
    expect(find.text('Big Movie'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('keeps the posters and stamps the rail when a later read '
      'fails', (tester) async {
    final home = await _open(tester);
    expect(find.byType(ReadStamp), findsNothing);

    home.seerr.pages[DiscoveryCategory.trending] = const Err(Unreachable());
    unawaited(
      tester
          .state<RefreshIndicatorState>(
            find.descendant(
              of: find.byType(DiscoverBrowse),
              matching: find.byType(RefreshIndicator),
            ),
          )
          .show(),
    );
    await tester.pump();
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(home.seerr.count(DiscoveryCategory.trending), 2);
    expect(find.text('Dune Night'), findsWidgets);
    expect(find.byType(ReadStamp), findsOneWidget);
    expect(find.textContaining('Read at'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a rail with no titles says so', (tester) async {
    final home = await _open(tester);

    expect(
      find.text('Nothing to show in Upcoming series right now.'),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('rails below the fold are not built and not read until near', (
    tester,
  ) async {
    final home = await _open(tester, size: const Size(400, 700));

    expect(find.text('Trending', skipOffstage: false), findsWidgets);
    expect(find.text('Upcoming series', skipOffstage: false), findsNothing);
    expect(find.text('Action', skipOffstage: false), findsNothing);
    expect(home.seerr.count(DiscoveryCategory.upcomingSeries), 0);
    expect(home.seerr.count(DiscoveryCategory.trending), 1);
    expect(home.seerr.genreAsks, isEmpty);

    await tester.scrollUntilVisible(
      find.text('Action', skipOffstage: false),
      400,
      scrollable: find
          .descendant(
            of: find.byType(DiscoverBrowse),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await settle(tester);

    expect(home.seerr.count(DiscoveryCategory.upcomingSeries), 1);
    expect(home.seerr.genreAsks, isNotEmpty);
    await home.stop(tester);
  });

  testWidgets('asks for a poster only when third-party artwork is on', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy);

    expect(spy.served, contains(Uri.parse('https://images.invalid/dune.jpg')));
    await home.stop(tester);
  });

  testWidgets('with artwork off every poster is a typographic tile and no '
      'picture is requested', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy, artwork: false);

    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    expect(
      find.descendant(
        of: _card('Dune Night'),
        matching: find.byType(ArtworkPlaceholder),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('every target is at least 48 dp tall', (tester) async {
    final home = await _open(tester);

    for (final finder in [
      find.byType(FacetTile, skipOffstage: false),
      find.bySemanticsLabel('Search for a movie or series'),
    ]) {
      for (final element in finder.evaluate()) {
        final size = (element.renderObject! as RenderBox).size;
        expect(size.height, greaterThanOrEqualTo(48));
      }
    }
    await home.stop(tester);
  });
}
