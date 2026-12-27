library;

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/discover/discover_page.dart';
import 'package:arr_client/features/search/add/add_screen.dart';
import 'package:arr_client/features/search/search_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'support.dart';

List<Series> _library(String id) => [
  show(id, 1, 'Held By Tmdb', tmdb: 101, added: DateTime(2026, 1, 1)),
  show(id, 2, 'Held By Tvdb', tvdb: 9002, added: DateTime(2026, 2, 1)),
  show(id, 3, 'Newest', tmdb: 103, added: DateTime(2026, 3, 1)),
];

Finder _add(String name) => find.bySemanticsLabel('Add $name to your library');

void main() {
  testWidgets('offers popular and trending shows that are not held', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester, shows: _library);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(101, name: 'In Library By Tmdb'),
      title(201, name: 'Trending Fresh'),
      title(202, name: 'In Library By Tvdb', tvdbId: 9002),
      title(900, name: 'A Film', type: DiscoveryMediaType.movie),
    ]);
    home.seerr!.pages[DiscoveryCategory.popularSeries] = pageOf([
      title(203, name: 'Popular Fresh'),
      title(201, name: 'Trending Fresh'),
    ]);
    await home.pump(tester);

    expect(find.text('Missed it?'), findsOneWidget);
    expect(cardTitle('Trending Fresh'), findsOneWidget);
    expect(cardTitle('Popular Fresh'), findsOneWidget);
    expect(cardTitle('In Library By Tmdb'), findsNothing);
    expect(cardTitle('In Library By Tvdb'), findsNothing);
    expect(cardTitle('A Film'), findsNothing);
    expect(home.lookup.added, 0);
    await home.stop(tester);
  });

  testWidgets('ranks recommendations by how many of your shows point to them', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(
      tester,
      shows: _library,
      size: const Size(400, 3000),
    );
    home.seerr!.related_[103] = pageOf([
      title(301, name: 'Single'),
      title(302, name: 'Double'),
    ]);
    home.seerr!.related_[101] = pageOf([
      title(302, name: 'Double'),
      title(103, name: 'Newest'),
    ]);
    await home.pump(tester);

    expect(find.text('Because you have these'), findsOneWidget);
    expect(find.text('Because you have Newest, Held By Tmdb'), findsOneWidget);
    expect(find.text('Because you have Newest'), findsOneWidget);
    expect(cardTitle('Newest'), findsNothing);
    final double = tester.getTopLeft(cardTitle('Double')).dx;
    final single = tester.getTopLeft(cardTitle('Single')).dx;
    expect(double, lessThan(single));
    expect(home.seerr!.count('related 103'), 1);
    expect(home.seerr!.count('related 101'), 1);
    expect(home.seerr!.count('related 2'), 0);
    await home.stop(tester);
  });

  testWidgets('asks the library for at most five shows to start from', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(
      tester,
      size: const Size(400, 3000),
      shows: (id) => [
        for (var n = 1; n <= 9; n++)
          show(id, n, 'Show $n', tmdb: 100 + n, added: DateTime(2026, 1, n)),
      ],
    );
    await home.pump(tester);

    final asked = home.seerr!.asked.where((ask) => ask.startsWith('related'));
    expect(asked.toSet(), {
      'related 109',
      'related 108',
      'related 107',
      'related 106',
      'related 105',
    });
    await home.stop(tester);
  });

  testWidgets('finds the TMDB id of a library show by title and year', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(
      tester,
      size: const Size(400, 3000),
      shows: (id) => [
        show(id, 1, 'Old Sonarr Show', added: DateTime(2026, 1, 1)),
      ],
    );
    home.seerr!.searches['Old Sonarr Show'] = pageOf([
      title(555, name: 'Old Sonarr Show'),
    ]);
    home.seerr!.related_[555] = pageOf([title(556, name: 'Recommended')]);
    await home.pump(tester);

    expect(cardTitle('Recommended'), findsOneWidget);
    expect(find.text('Because you have Old Sonarr Show'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('shows the new and upcoming shelf apart from the others', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.upcomingSeries] = pageOf([
      title(401, name: 'Coming Soon', year: 2027),
    ]);
    await home.pump(tester);

    expect(find.text('New and upcoming'), findsOneWidget);
    expect(cardTitle('Coming Soon'), findsOneWidget);
    expect(find.text('2027'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('says so when a shelf holds nothing new', (tester) async {
    final home = await DiscoverHarness.start(tester, shows: _library);
    home.seerr!.pages[DiscoveryCategory.upcomingSeries] = pageOf([title(101)]);
    await home.pump(tester);

    expect(
      find.text('Everything on this shelf is already in your library.'),
      findsOneWidget,
    );
    expect(find.text('Nothing to show on this shelf right now.'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('a failed shelf does not take the others with it', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.trending] = const Err(Unreachable());
    home.seerr!.pages[DiscoveryCategory.popularSeries] = const Err(
      Unreachable(),
    );
    home.seerr!.pages[DiscoveryCategory.upcomingSeries] = pageOf([
      title(401, name: 'Still Here'),
    ]);
    await home.pump(tester);

    expect(cardTitle('Still Here'), findsOneWidget);
    expect(find.bySemanticsLabel('Retry Missed it?'), findsOneWidget);

    home.seerr!.pages[DiscoveryCategory.popularSeries] = pageOf([
      title(402, name: 'Back Again'),
    ]);
    await tester.tap(find.bySemanticsLabel('Retry Missed it?'));
    await tester.pumpAndSettle();

    expect(cardTitle('Back Again'), findsOneWidget);
    expect(cardTitle('Still Here'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('loads a shelf only when it is scrolled to', (tester) async {
    final home = await DiscoverHarness.start(
      tester,
      shows: _library,
      size: const Size(400, 300),
    );
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Trending Fresh'),
    ]);
    home.seerr!.pages[DiscoveryCategory.upcomingSeries] = pageOf([
      title(401, name: 'Coming Soon'),
    ]);
    await home.pump(tester);

    expect(home.seerr!.count('trending'), 1);
    expect(
      home.seerr!.asked.where((ask) => ask.startsWith('related')),
      isEmpty,
    );

    await tester.drag(
      find.descendant(
        of: find.byType(DiscoverPage),
        matching: find.byType(CustomScrollView),
      ),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();

    expect(
      home.seerr!.asked.where((ask) => ask.startsWith('related')),
      isNotEmpty,
    );
    await home.stop(tester);
  });

  testWidgets('keeps what it read for a while, then reads again', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester);
    await home.pump(tester, ttl: const Duration(minutes: 10));
    expect(home.seerr!.count('trending'), 1);

    home.router.go(serviceLocation(home.sonarrId));
    await tester.pumpAndSettle();
    home.router.go(serviceDiscoverLocation(home.sonarrId));
    await tester.pumpAndSettle();
    expect(home.seerr!.count('trending'), 1);

    await tester.pump(const Duration(minutes: 11));
    home.router.go(serviceLocation(home.sonarrId));
    await tester.pumpAndSettle();
    home.router.go(serviceDiscoverLocation(home.sonarrId));
    await tester.pumpAndSettle();
    expect(home.seerr!.count('trending'), 2);
    await home.stop(tester);
  });

  testWidgets('does not keep a failed answer', (tester) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.upcomingSeries] = const Err(
      Unreachable(),
    );
    await home.pump(tester);
    expect(home.seerr!.count('upcomingSeries'), 1);

    home.router.go(serviceLocation(home.sonarrId));
    await tester.pumpAndSettle();
    home.router.go(serviceDiscoverLocation(home.sonarrId));
    await tester.pumpAndSettle();

    expect(home.seerr!.count('upcomingSeries'), 2);
    await home.stop(tester);
  });

  testWidgets('without Seerr it offers the library and an invitation and '
      'asks for nothing', (tester) async {
    final home = await DiscoverHarness.start(
      tester,
      withSeerr: false,
      shows: _library,
    );
    await home.pump(tester);

    expect(find.text('Want trending shows and movies too?'), findsOneWidget);
    expect(find.text('Recently added'), findsOneWidget);
    expect(find.textContaining('Discover needs a Seerr service'), findsNothing);
    expect(find.byIcon(Icons.explore_off_outlined), findsNothing);
    expect(find.text('Missed it?'), findsNothing);
    expect(home.lookup.terms, isEmpty);
    await home.stop(tester);
  });

  testWidgets('says so when the library cannot be read', (tester) async {
    final home = await DiscoverHarness.start(tester);
    home.library.failure = const Unreachable();
    await home.pump(tester);

    expect(
      find.textContaining('Your library could not be read'),
      findsOneWidget,
    );
    expect(home.seerr!.asked, isEmpty);

    home.library.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Missed it?'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('Add looks the show up in Sonarr, then opens the add form', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Trending Fresh', tvdbId: 7001),
    ]);
    home.lookup.answers['tvdb:7001'] = () async => const Ok([
      AddCandidate(
        kind: MediaKind.series,
        title: 'Trending Fresh',
        externalIds: ExternalIds(tmdbId: 201, tvdbId: 7001),
      ),
    ]);
    await home.pump(tester);

    await tester.tap(_add('Trending Fresh'));
    await tester.pumpAndSettle();

    expect(home.lookup.terms, ['tvdb:7001']);
    expect(find.byType(AddScreen), findsOneWidget);
    expect(home.lookup.added, 0);
    await home.stop(tester);
  });

  testWidgets('Add falls back to the TMDB id when Sonarr has no TVDB match', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Trending Fresh'),
    ]);
    home.lookup.answers['tmdb:201'] = () async => const Ok([
      AddCandidate(
        kind: MediaKind.series,
        title: 'Trending Fresh',
        externalIds: ExternalIds(tmdbId: 201, tvdbId: 7001),
      ),
    ]);
    await home.pump(tester);

    await tester.tap(_add('Trending Fresh'));
    await tester.pumpAndSettle();

    expect(home.lookup.terms, ['tmdb:201']);
    expect(find.byType(AddScreen), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('Add says so when Sonarr does not know the show', (tester) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Trending Fresh'),
    ]);
    await home.pump(tester);

    await tester.tap(_add('Trending Fresh'));
    await tester.pumpAndSettle();

    expect(find.text('Sonarr could not find Trending Fresh.'), findsOneWidget);
    expect(find.byType(AddScreen), findsNothing);
    expect(home.lookup.added, 0);
    await home.stop(tester);
  });

  testWidgets('Add works on a Sonarr that has no TMDB ids', (tester) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Trending Fresh'),
    ]);
    home.lookup.answers['tmdb:201'] = () async => const Ok([
      AddCandidate(
        kind: MediaKind.series,
        title: 'Trending Fresh (2024)',
        externalIds: ExternalIds(tvdbId: 7001),
      ),
    ]);
    await home.pump(tester);

    await tester.tap(_add('Trending Fresh'));
    await tester.pumpAndSettle();

    expect(find.byType(AddScreen), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('Add hands several matches to the search, never picking one', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Trending Fresh'),
    ]);
    final twins = [
      for (final id in [1, 2])
        AddCandidate(
          kind: MediaKind.series,
          title: 'Trending Fresh',
          year: 2024,
          externalIds: ExternalIds(tvdbId: id),
        ),
    ];
    home.lookup.answers['Trending Fresh'] = () async => Ok(twins);
    await home.pump(tester);

    await tester.tap(_add('Trending Fresh'));
    await tester.pumpAndSettle();

    expect(find.byType(AddScreen), findsNothing);
    expect(find.byType(SearchScreen), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Trending Fresh'), findsOneWidget);
    expect(home.lookup.added, 0);
    await home.stop(tester);
  });

  testWidgets('hides what Seerr has available and marks what is requested', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(
        201,
        name: 'Have It Elsewhere',
        availability: Availability.available,
      ),
      title(202, name: 'Asked For', availability: Availability.pending),
      title(203, name: 'Plain'),
    ]);
    await home.pump(tester);

    expect(cardTitle('Have It Elsewhere'), findsNothing);
    expect(cardTitle('Asked For'), findsOneWidget);
    expect(find.text('Requested'), findsOneWidget);
    expect(cardTitle('Plain'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('hides a held show on a Sonarr without ids by title and year', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(
      tester,
      shows: (id) => [show(id, 1, 'The Held One', added: DateTime(2026, 1, 1))],
    );
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Held One', year: 2024),
      title(202, name: 'Not Held'),
    ]);
    await home.pump(tester);

    expect(cardTitle('Held One'), findsNothing);
    expect(cardTitle('Not Held'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a tap on the card opens the title in Seerr', (tester) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Trending Fresh'),
    ]);
    await home.pump(tester);

    await tester.tap(cardTitle('Trending Fresh'));
    await tester.pumpAndSettle();

    expect(find.textContaining('item title-201'), findsOneWidget);
    expect(home.lookup.terms, isEmpty);
    await home.stop(tester);
  });

  testWidgets('a Request button opens the request screen of the Seerr', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Trending Fresh'),
    ]);
    await home.pump(tester);

    expect(
      find.bySemanticsLabel('Request Trending Fresh from Seerr'),
      findsOneWidget,
    );
    expect(
      tester.getSize(find.widgetWithText(OutlinedButton, 'Request')).height,
      greaterThanOrEqualTo(48),
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Request'));
    await tester.pumpAndSettle();

    expect(find.textContaining('item request-201'), findsOneWidget);
    expect(home.lookup.terms, isEmpty);
    await home.stop(tester);
  });

  testWidgets('offers no Request when the Seerr cannot take requests', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester, withRequests: false);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Trending Fresh'),
    ]);
    await home.pump(tester);

    expect(cardTitle('Trending Fresh'), findsOneWidget);
    expect(find.text('Request'), findsNothing);
    expect(find.text('Add'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('offers no Request for a show already requested', (tester) async {
    final home = await DiscoverHarness.start(tester);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(202, name: 'Asked For', availability: Availability.pending),
      title(203, name: 'Plain'),
    ]);
    await home.pump(tester);

    expect(find.text('Requested'), findsOneWidget);
    expect(find.text('Request'), findsOneWidget);
    expect(find.bySemanticsLabel('Request Asked For from Seerr'), findsNothing);
    expect(find.bySemanticsLabel('Request Plain from Seerr'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('the Sonarr page leads to Discover', (tester) async {
    final home = await DiscoverHarness.start(tester);
    await home.pump(tester, at: serviceLocation(home.sonarrId));

    await tester.tap(find.text('Discover shows'));
    await tester.pumpAndSettle();

    expect(find.byType(DiscoverPage), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('the Sonarr page has no Discover shortcut without a Seerr', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester, withSeerr: false);
    await home.pump(tester, at: serviceLocation(home.sonarrId));

    expect(find.text('Search and add'), findsOneWidget);
    expect(find.text('Discover shows'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a Discover link that is still opened shows the library rails '
      'and the invitation', (tester) async {
    final home = await DiscoverHarness.start(
      tester,
      withSeerr: false,
      shows: _library,
    );
    await home.pump(tester);

    expect(find.text('Want trending shows and movies too?'), findsOneWidget);
    expect(find.text('Add Seerr'), findsOneWidget);
    expect(find.text('Search for a movie or series'), findsNothing);
    expect(find.textContaining('Discover needs a Seerr service'), findsNothing);
    await home.stop(tester);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('is accessible at 320 dp and ${scale * 100}% text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final home = await DiscoverHarness.start(
        tester,
        shows: _library,
        size: const Size(320, 640),
      );
      home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
        title(201, name: 'Trending Fresh With A Rather Long Name Indeed'),
        title(202, name: 'Another One', year: null),
      ]);
      home.seerr!.related_[103] = pageOf([title(301, name: 'Double')]);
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
