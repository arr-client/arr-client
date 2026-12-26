library;

import 'dart:async';

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/search/add/add_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../home/support.dart' show ArtworkSpy;
import 'support.dart';

class _Radarr extends FakeSonarrLookup implements ImportListMovies {
  _Radarr() {
    kinds = const {MediaKind.movie};
  }

  Result<ImportListMovieShelf, ServiceFailure> answer = const Ok(
    ImportListMovieShelf(movies: [], inLibrary: 0),
  );
  var reads = 0;
  Completer<void>? gate;

  @override
  ServiceResult<ImportListMovieShelf> importListMovies() async {
    reads++;
    await gate?.future;
    return answer;
  }
}

AddCandidate _movie(
  int tmdbId,
  String name, {
  int? year = 2026,
  double? rating = 6.6,
  MovieStatus status = MovieStatus.inCinemas,
  bool poster = false,
}) => AddCandidate(
  kind: MediaKind.movie,
  title: name,
  externalIds: ExternalIds(tmdbId: tmdbId),
  year: year,
  images: [
    if (poster)
      MediaImage(
        type: MediaImageType.poster,
        remoteUrl: Uri.parse('https://images.invalid/$tmdbId.jpg'),
      ),
  ],
  facts: CandidateFacts(movieStatus: status, rating: rating),
);

Result<ImportListMovieShelf, ServiceFailure> _shelf(
  List<AddCandidate> movies, {
  int inLibrary = 0,
}) => Ok(ImportListMovieShelf(movies: movies, inLibrary: inLibrary));

Finder _add(String name) => find.bySemanticsLabel('Add $name to your library');

Future<DiscoverHarness> _start(
  WidgetTester tester,
  _Radarr radarr, {
  bool withSeerr = false,
  Size size = const Size(400, 1400),
}) => DiscoverHarness.start(
  tester,
  movies: true,
  withSeerr: withSeerr,
  lookup: radarr,
  size: size,
);

void main() {
  testWidgets(
    'without a Seerr the page offers the movies of the import lists',
    (tester) async {
      final radarr = _Radarr()
        ..answer = _shelf([
          _movie(1, 'First Film'),
          _movie(2, 'Second Film', status: MovieStatus.released, year: null),
          _movie(3, 'Third Film', rating: null, status: MovieStatus.announced),
        ]);
      final home = await _start(tester, radarr);
      await home.pump(tester);

      expect(find.text('Discover movies'), findsOneWidget);
      expect(find.text('From your import lists'), findsOneWidget);
      expect(find.textContaining('needs a Seerr'), findsNothing);
      expect(find.byType(PosterCard), findsNWidgets(3));
      expect(find.text('2026, rated 6.6'), findsOneWidget);
      expect(find.text('Rated 6.6'), findsOneWidget);
      expect(find.text('2026'), findsOneWidget);
      expect(find.text('In cinemas'), findsOneWidget);
      expect(find.text('Released'), findsOneWidget);
      expect(find.text('Announced'), findsOneWidget);
      expect(find.byIcon(Icons.theaters_outlined), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Add'), findsNWidgets(3));
      expect(
        tester.getSize(find.widgetWithText(FilledButton, 'Add').first).height,
        greaterThanOrEqualTo(48),
      );
      expect(radarr.reads, 1);
      expect(radarr.added, 0);
      await home.stop(tester);
    },
  );

  testWidgets('Add opens the add form with the movie, and nothing is added', (
    tester,
  ) async {
    final radarr = _Radarr()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _start(tester, radarr);
    await home.pump(tester);

    await tester.tap(_add('First Film'));
    await tester.pumpAndSettle();

    expect(find.byType(AddScreen), findsOneWidget);
    expect(radarr.added, 0);
    expect(radarr.terms, isEmpty);
    await home.stop(tester);
  });

  testWidgets('movies already in the library are not shown', (tester) async {
    final radarr = _Radarr()
      ..answer = _shelf([_movie(1, 'First Film')], inLibrary: 4);
    final home = await _start(tester, radarr);
    await home.pump(tester);

    expect(find.byType(PosterCard), findsOneWidget);
    expect(find.textContaining('already in your library'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('when every movie is in the library it says so', (tester) async {
    final radarr = _Radarr()..answer = _shelf(const [], inLibrary: 3);
    final home = await _start(tester, radarr);
    await home.pump(tester);

    expect(
      find.text(
        'Every movie your import lists suggest is already in your library.',
      ),
      findsOneWidget,
    );
    expect(find.byType(PosterCard), findsNothing);
    await home.stop(tester);
  });

  testWidgets('with no import list it says so and opens the Import lists', (
    tester,
  ) async {
    final radarr = _Radarr();
    final home = await _start(tester, radarr);
    await home.pump(tester);

    expect(find.textContaining('has no import lists yet'), findsOneWidget);
    expect(find.text('Open import lists'), findsOneWidget);
    expect(radarr.listReads, 1);
    await tester.tap(find.text('Open import lists'));
    await tester.pumpAndSettle();
    expect(find.text('Import lists'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('with lists that have not filled it says to look later', (
    tester,
  ) async {
    final radarr = _Radarr()
      ..lists = [
        const ImportList(
          id: 1,
          name: 'Popular',
          kind: ImportListKind.tmdb,
          addsAutomatically: false,
          searchesForMissing: false,
        ),
      ];
    final home = await _start(tester, radarr);
    await home.pump(tester);

    expect(
      find.textContaining('have not brought in any movies'),
      findsOneWidget,
    );
    expect(find.text('Open import lists'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('with the lists unreadable the empty line still says something', (
    tester,
  ) async {
    final radarr = _Radarr()..listFailure = const Unreachable();
    final home = await _start(tester, radarr);
    await home.pump(tester);

    expect(
      find.textContaining('no movies from its import lists'),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('a failed read gives the reason and Retry reads again', (
    tester,
  ) async {
    final radarr = _Radarr()..answer = const Err(Unreachable());
    final home = await _start(tester, radarr);
    await home.pump(tester);

    expect(find.text('From your import lists'), findsOneWidget);
    expect(find.text('Could not read From your import lists'), findsOneWidget);
    expect(find.byType(PosterCard), findsNothing);
    radarr.answer = _shelf([_movie(1, 'First Film')]);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(radarr.reads, 2);
    expect(find.byType(PosterCard), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('while loading the heading stays with a placeholder', (
    tester,
  ) async {
    final radarr = _Radarr()..gate = Completer<void>();
    final home = await _start(tester, radarr);
    await home.pump(tester);

    expect(find.text('From your import lists'), findsOneWidget);
    expect(find.byType(PosterCard), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Loading')), findsWidgets);
    radarr.gate!.complete();
    await home.stop(tester);
  });

  testWidgets('an old list keeps its movies, says so and switches Add off', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final radarr = _Radarr()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _start(tester, radarr);
    await home.pump(tester);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Add'))
          .onPressed,
      isNotNull,
    );

    radarr.answer = const Err(Unreachable());
    await tester.tap(find.byIcon(Icons.refresh).last);
    await tester.pumpAndSettle();

    expect(find.byType(PosterCard), findsOneWidget);
    expect(find.byType(ReadStamp), findsOneWidget);
    expect(find.textContaining('This list is old'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Add'))
          .onPressed,
      isNull,
    );
    expect(
      find.bySemanticsLabel(RegExp('Add is off while this list is old')),
      findsOneWidget,
    );
    await tester.tap(find.byType(PosterCard), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(AddScreen), findsNothing);

    radarr.answer = _shelf([_movie(1, 'First Film')]);
    await tester.tap(find.byIcon(Icons.refresh).last);
    await tester.pumpAndSettle();
    expect(find.byType(ReadStamp), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Add'))
          .onPressed,
      isNotNull,
    );
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('coming back from the add form reads the lists again', (
    tester,
  ) async {
    final radarr = _Radarr()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _start(tester, radarr);
    await home.pump(tester);
    expect(radarr.reads, 1);

    await tester.tap(_add('First Film'));
    await tester.pumpAndSettle();
    radarr.answer = _shelf(const [], inLibrary: 1);
    home.router.pop();
    await tester.pumpAndSettle();

    expect(radarr.reads, 2);
    expect(find.byType(PosterCard), findsNothing);
    await home.stop(tester);
  });

  testWidgets('with a Seerr the rail comes first and the shelves stay', (
    tester,
  ) async {
    final radarr = _Radarr()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _start(tester, radarr, withSeerr: true);
    home.seerr!.pages[DiscoveryCategory.trending] = pageOf([
      title(201, name: 'Trending Fresh', type: DiscoveryMediaType.movie),
    ]);
    await home.pump(tester);

    expect(find.text('From your import lists'), findsOneWidget);
    expect(find.text('Missed it?'), findsOneWidget);
    expect(cardTitle('First Film'), findsOneWidget);
    expect(cardTitle('Trending Fresh'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('From your import lists')).dy,
      lessThan(tester.getTopLeft(find.text('Missed it?')).dy),
    );
    await home.stop(tester);
  });

  testWidgets('the service page offers Discover movies without a Seerr', (
    tester,
  ) async {
    final radarr = _Radarr();
    final home = await _start(tester, radarr);
    await home.pump(tester, at: serviceLocation(home.sonarrId));

    expect(find.text('Discover movies'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('with artwork off no image is asked for and none is built', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final radarr = _Radarr()
      ..answer = _shelf([_movie(1, 'First Film', poster: true)]);
    final home = await _start(tester, radarr);
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
    await home.pump(tester, overrides: [spy.override]);

    expect(find.byType(PosterCard), findsOneWidget);
    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('with artwork on the loader is asked for the poster', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final radarr = _Radarr()
      ..answer = _shelf([_movie(1, 'First Film', poster: true)]);
    final home = await _start(tester, radarr);
    await home.pump(tester, overrides: [spy.override]);

    expect(spy.served, contains(Uri.parse('https://images.invalid/1.jpg')));
    await tester.pump(const Duration(seconds: 11));
    await home.stop(tester);
  });

  testWidgets('a long rail builds only the cards near the screen', (
    tester,
  ) async {
    final radarr = _Radarr()
      ..answer = _shelf([
        for (var n = 0; n < 60; n++) _movie(100 + n, 'Long Film $n'),
      ]);
    final home = await _start(tester, radarr, size: const Size(320, 640));
    await home.pump(tester);

    final built = find.byType(PosterCard, skipOffstage: false);
    expect(built, findsWidgets);
    expect(built.evaluate().length, lessThan(15));
    expect(find.text('Long Film 39', skipOffstage: false), findsNothing);
    expect(find.text('Long Film 59', skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('the rail shows at most 40 movies', (tester) async {
    final radarr = _Radarr()
      ..answer = _shelf([
        for (var n = 0; n < 60; n++) _movie(100 + n, 'Long Film $n'),
      ]);
    final home = await _start(tester, radarr);
    await home.pump(tester);

    final rail = tester.widget<PosterRail>(find.byType(PosterRail));
    expect(rail.itemCount, 40);
    await home.stop(tester);
  });

  for (final scale in [1.0, 3.0]) {
    testWidgets('an empty rail at ${scale * 100}% text is accessible', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final radarr = _Radarr();
      final home = await _start(tester, radarr, size: const Size(320, 640));
      await home.pump(tester, textScale: scale);

      expect(tester.takeException(), isNull);
      expect(find.text('Open import lists'), findsOneWidget);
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

  for (final scale in [1.0, 1.5, 2.0, 3.0]) {
    for (final mode in ['light and dark', 'true black']) {
      testWidgets('320 dp at ${scale * 100}% text in $mode is accessible', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final radarr = _Radarr()
          ..answer = _shelf([
            _movie(1, 'A Rather Long Film Name Indeed', year: null),
            _movie(2, 'Another One', status: MovieStatus.tba),
          ]);
        final home = await _start(tester, radarr, size: const Size(320, 640));
        await home.pump(
          tester,
          textScale: scale,
          trueBlack: mode == 'true black',
        );

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(
          tester,
          scrollable: find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
          bothThemes: mode != 'true black',
        );
        semantics.dispose();
        await home.stop(tester);
      });

      testWidgets(
        'a failed rail at ${scale * 100}% text in $mode is accessible',
        (tester) async {
          final semantics = tester.ensureSemantics();
          final radarr = _Radarr()..answer = const Err(Unreachable());
          final home = await _start(tester, radarr, size: const Size(320, 640));
          await home.pump(
            tester,
            textScale: scale,
            trueBlack: mode == 'true black',
          );

          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(
            tester,
            scrollable: find
                .descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
            bothThemes: mode != 'true black',
          );
          semantics.dispose();
          await home.stop(tester);
        },
      );
    }
  }
}
