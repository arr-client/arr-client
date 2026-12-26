library;

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/discover/discover_page.dart';
import 'package:arr_client/features/search/add/add_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'support.dart';

const _movie = DiscoveryMediaType.movie;

List<Movie> _library(String id) => [
  film(id, 1, 'Held By Tmdb', tmdb: 101, added: DateTime(2026, 1, 1)),
  film(id, 2, 'Held By Title', year: 1995, added: DateTime(2026, 2, 1)),
  film(id, 3, 'Newest', tmdb: 103, added: DateTime(2026, 3, 1)),
];

Finder _add(String name) => find.bySemanticsLabel('Add $name to your library');

void main() {
  testWidgets('offers popular and trending movies that are not held', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(
      tester,
      movies: true,
      films: _library,
    );
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(101, name: 'In Library', type: _movie),
      title(201, name: 'Trending Fresh', type: _movie),
      title(900, name: 'A Series'),
    ]);
    home.seerr!.pages[DiscoveryCategory.popularMovies] = pageOf([
      title(203, name: 'Popular Fresh', type: _movie),
      title(201, name: 'Trending Fresh', type: _movie),
    ]);
    home.seerr!.pages[DiscoveryCategory.popularSeries] = pageOf([
      title(777, name: 'Wrong Shelf'),
    ]);
    await home.pump(tester);

    expect(find.text('Discover movies'), findsOneWidget);
    expect(find.text('Missed it?'), findsOneWidget);
    expect(
      find.text('Popular and trending movies that are not in your library.'),
      findsOneWidget,
    );
    expect(cardTitle('Trending Fresh'), findsOneWidget);
    expect(cardTitle('Popular Fresh'), findsOneWidget);
    expect(cardTitle('In Library'), findsNothing);
    expect(find.text('A Series'), findsNothing);
    expect(find.text('Wrong Shelf'), findsNothing);
    expect(home.seerr!.count('popularSeries'), 0);
    expect(home.lookup.added, 0);
    await home.stop(tester);
  });

  testWidgets('shows upcoming movies on their own shelf', (tester) async {
    final home = await DiscoverHarness.start(tester, movies: true);
    home.seerr!.pages[DiscoveryCategory.upcomingMovies] = pageOf([
      title(301, name: 'Coming Soon', type: _movie),
    ]);
    home.seerr!.pages[DiscoveryCategory.upcomingSeries] = pageOf([
      title(302, name: 'Coming Show'),
    ]);
    await home.pump(tester);

    expect(find.text('New and upcoming'), findsOneWidget);
    expect(
      find.text('Movies that have just come out or come out soon.'),
      findsOneWidget,
    );
    expect(cardTitle('Coming Soon'), findsOneWidget);
    expect(find.text('Coming Show'), findsNothing);
    expect(home.seerr!.count('upcomingSeries'), 0);
    await home.stop(tester);
  });

  testWidgets('recommends movies from the movies of the library', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(
      tester,
      movies: true,
      films: _library,
      size: const Size(400, 3000),
    );
    home.seerr!.related_[103] = pageOf([
      title(301, name: 'Single', type: _movie),
      title(302, name: 'Double', type: _movie),
    ]);
    home.seerr!.related_[101] = pageOf([
      title(302, name: 'Double', type: _movie),
    ]);
    await home.pump(tester);

    expect(find.text('Because you have these'), findsOneWidget);
    expect(
      find.text(
        'Movies that resemble ones in your library, the most recommended first.',
      ),
      findsOneWidget,
    );
    expect(find.text('Because you have Newest, Held By Tmdb'), findsOneWidget);
    expect(home.seerr!.count('related 103'), 1);
    expect(home.seerr!.count('related 101'), 1);
    await home.stop(tester);
  });

  testWidgets('hides a held movie without ids by title and year', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(
      tester,
      movies: true,
      films: _library,
    );
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(501, name: 'Held By Title', year: 1995, type: _movie),
      title(502, name: 'Held By Title', year: 2020, type: _movie),
    ]);
    await home.pump(tester);

    expect(cardTitle('Held By Title'), findsOneWidget);
    expect(find.text('2020'), findsOneWidget);
    expect(find.text('1995'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('hides available movies and marks the requested ones', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester, movies: true);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(
        201,
        name: 'Have It Elsewhere',
        type: _movie,
        availability: Availability.available,
      ),
      title(
        202,
        name: 'Asked For',
        type: _movie,
        availability: Availability.pending,
      ),
      title(
        204,
        name: 'Downloading',
        type: _movie,
        availability: Availability.processing,
      ),
      title(203, name: 'Plain', type: _movie),
    ]);
    await home.pump(tester);

    expect(cardTitle('Have It Elsewhere'), findsNothing);
    expect(cardTitle('Asked For'), findsOneWidget);
    expect(cardTitle('Downloading'), findsOneWidget);
    expect(find.text('Requested'), findsNWidgets(2));
    expect(cardTitle('Plain'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('Add looks the movie up in Radarr by TMDB id', (tester) async {
    final home = await DiscoverHarness.start(tester, movies: true);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Trending Fresh', type: _movie),
    ]);
    home.lookup.answers['tmdb:201'] = () async => const Ok([
      AddCandidate(
        kind: MediaKind.movie,
        title: 'Trending Fresh',
        externalIds: ExternalIds(tmdbId: 201),
      ),
    ]);
    await home.pump(tester);

    await tester.tap(_add('Trending Fresh'));
    await tester.pumpAndSettle();

    expect(home.lookup.terms, ['tmdb:201']);
    expect(find.byType(AddScreen), findsOneWidget);
    expect(home.lookup.added, 0);
    await home.stop(tester);
  });

  testWidgets('Add says so when Radarr does not know the movie', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester, movies: true);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Trending Fresh', type: _movie),
    ]);
    await home.pump(tester);

    await tester.tap(_add('Trending Fresh'));
    await tester.pumpAndSettle();

    expect(find.text('Radarr could not find Trending Fresh.'), findsOneWidget);
    expect(find.byType(AddScreen), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a Request button opens the request screen of the Seerr', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester, movies: true);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Trending Fresh', type: _movie),
    ]);
    await home.pump(tester);

    expect(
      find.bySemanticsLabel('Request Trending Fresh from Seerr'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Request'));
    await tester.pumpAndSettle();

    expect(find.textContaining('item request-201'), findsOneWidget);
    expect(home.lookup.terms, isEmpty);
    await home.stop(tester);
  });

  testWidgets('offers no Request for a movie already requested', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester, movies: true);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(
        202,
        name: 'Asked For',
        type: _movie,
        availability: Availability.pending,
      ),
      title(203, name: 'Plain', type: _movie),
    ]);
    await home.pump(tester);

    expect(find.bySemanticsLabel('Request Asked For from Seerr'), findsNothing);
    expect(find.bySemanticsLabel('Request Plain from Seerr'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('says so when the movie library cannot be read', (tester) async {
    final home = await DiscoverHarness.start(tester, movies: true);
    home.library.failure = const Unreachable();
    await home.pump(tester);

    expect(
      find.text(
        'Your library could not be read, so Discover cannot tell which movies you already have.',
      ),
      findsOneWidget,
    );
    expect(home.seerr!.asked, isEmpty);
    await home.stop(tester);
  });

  testWidgets('the Radarr page leads to Discover movies', (tester) async {
    final home = await DiscoverHarness.start(tester, movies: true);
    await home.pump(tester, at: serviceLocation(home.sonarrId));

    await tester.tap(find.text('Discover movies'));
    await tester.pumpAndSettle();

    expect(find.byType(DiscoverPage), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('the Radarr page has no Discover shortcut without a Seerr', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(
      tester,
      movies: true,
      withSeerr: false,
    );
    await home.pump(tester, at: serviceLocation(home.sonarrId));

    expect(find.text('Search and add'), findsOneWidget);
    expect(find.text('Discover movies'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a movie Discover link without a Seerr says what is needed', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(
      tester,
      movies: true,
      withSeerr: false,
    );
    await home.pump(tester);

    expect(
      find.textContaining('popular, trending and upcoming movies'),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('movies are accessible at 320 dp and ${scale * 100}% text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final home = await DiscoverHarness.start(
        tester,
        movies: true,
        films: _library,
        size: const Size(320, 640),
      );
      home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
        title(
          201,
          name: 'Trending Fresh With A Rather Long Name Indeed',
          type: _movie,
        ),
        title(
          202,
          name: 'Asked For',
          type: _movie,
          availability: Availability.pending,
        ),
        title(203, name: 'Another One', year: null, type: _movie),
      ]);
      home.seerr!.related_[103] = pageOf([
        title(301, name: 'Double', type: _movie),
      ]);
      await home.pump(tester, textScale: scale);

      expect(tester.takeException(), isNull);
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Trending Fresh With A Rather Long Name Indeed, 2024'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .getSemantics(
              find.bySemanticsLabel(
                RegExp(r'^Trending Fresh With A Rather Long Name Indeed, 2024'),
              ),
            )
            .hint,
        'Not in library',
      );
      expect(
        find.bySemanticsLabel('Add Another One to your library'),
        findsOneWidget,
      );
      await expectAccessibleThroughout(
        tester,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      semantics.dispose();
      await home.stop(tester);
    });
  }
}
