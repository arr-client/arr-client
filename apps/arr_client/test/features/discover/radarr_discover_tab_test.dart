library;

import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:arr_client/app/navigation/destinations.dart';
import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:arr_client/features/search/add/add_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';
import '../../text_fits.dart';
import '../home/support.dart' show ArtworkSpy;
import 'music_support.dart';
import 'support.dart' show FakeSonarrLookup;
import 'tab_support.dart';

class _Lookup extends FakeSonarrLookup implements ImportListMovies {
  _Lookup() {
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

class _PlainLookup extends FakeSonarrLookup {
  _PlainLookup() {
    kinds = const {MediaKind.movie};
  }
}

class _Radarr extends FakeModule {
  _Radarr(this.lookups)
    : super(
        'radarr',
        offers: const {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.movies,
        itemKind: MediaKind.movie,
      );

  final Map<String, FakeSonarrLookup> lookups;
  final films = FakeLibrary(itemKind: MediaKind.movie);

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LookupProvider) => lookups[context.instance.name],
      const (LibraryProvider) => films,
      _ => null,
    };
    return found as T?;
  }
}

class _Lidarr extends FakeModule {
  _Lidarr()
    : super(
        'lidarr',
        offers: const {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.music,
        itemKind: MediaKind.artist,
      );

  final artists = MusicDiscoverLibrary();

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LibraryProvider) => artists,
      _ => null,
    };
    return found as T?;
  }
}

AddCandidate _movie(
  int tmdbId,
  String name, {
  bool poster = false,
  MovieStatus status = MovieStatus.inCinemas,
}) => AddCandidate(
  kind: MediaKind.movie,
  title: name,
  externalIds: ExternalIds(tmdbId: tmdbId),
  year: 2026,
  images: [
    if (poster)
      MediaImage(
        type: MediaImageType.poster,
        remoteUrl: Uri.parse('https://images.invalid/$tmdbId.jpg'),
      ),
  ],
  facts: CandidateFacts(movieStatus: status, rating: 6.6),
);

Result<ImportListMovieShelf, ServiceFailure> _shelf(
  List<AddCandidate> movies,
) => Ok(ImportListMovieShelf(movies: movies, inLibrary: 0));

Finder _destination(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Future<TabHarness> _open(
  WidgetTester tester, {
  FakeSonarrLookup? lookup,
  FakeSonarrLookup? second,
  bool withRadarr = true,
  bool withSeerr = false,
  bool withMusic = false,
  Size size = const Size(400, 1400),
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  List<Override> overrides = const [],
}) async {
  final module = _Radarr({'Films': lookup ?? _Lookup(), 'More Films': ?second});
  final music = _Lidarr();
  final home = await TabHarness.start(
    tester,
    size: size,
    extra: [module, if (withMusic) music],
  );
  if (!withSeerr) {
    await home.app.services.profiles.deleteInstance(home.instanceId);
  }
  if (withRadarr) await home.app.add(module, 'Films');
  if (second != null) await home.app.add(module, 'More Films');
  if (withMusic) await home.app.add(music, 'Lidarr');
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    overrides: overrides,
  );
  return home;
}

bool _isSelected(WidgetTester tester, String label) =>
    tester
        .getSemantics(find.text(label))
        .getSemanticsData()
        .flagsCollection
        .isSelected ==
    Tristate.isTrue;

Navigation _navigation(TabHarness home) =>
    Navigation.of(home.app.services.registry.scope);

Finder _scrollable() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _pull(WidgetTester tester) async {
  await tester.fling(
    find.byType(CustomScrollView).first,
    const Offset(0, 400),
    1000,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a Radarr with no Seerr gets a Discover tab of the import list '
      'rail', (tester) async {
    final lookup = _Lookup()
      ..answer = _shelf([_movie(1, 'First Film'), _movie(2, 'Second Film')]);
    final home = await _open(tester, lookup: lookup);

    expect(_navigation(home).discoverTabs, [DiscoverTab.browse]);
    expect(_destination('Discover'), findsOneWidget);
    expect(find.byType(DiscoverBrowse), findsOneWidget);
    expect(find.text('From your import lists'), findsOneWidget);
    expect(find.byType(PosterCard), findsNWidgets(2));
    expect(find.text('In cinemas'), findsNWidgets(2));
    expect(find.textContaining('needs a Seerr'), findsNothing);
    expect(lookup.reads, 1);
    expect(lookup.added, 0);
    await home.stop(tester);
  });

  testWidgets('a Radarr that cannot read import lists gets no Discover tab', (
    tester,
  ) async {
    final home = await _open(tester, lookup: _PlainLookup());

    expect(_navigation(home).discoverTabs, isEmpty);
    expect(_destination('Discover'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('with Seerr the tab stays the Seerr rails and shows no import '
      'list rail', (tester) async {
    final lookup = _Lookup()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _open(tester, lookup: lookup, withSeerr: true);

    expect(find.byType(DiscoverBrowse), findsOneWidget);
    expect(find.text('From your import lists'), findsNothing);
    expect(find.text('Search for a movie or series'), findsOneWidget);
    expect(lookup.reads, 0);
    await home.stop(tester);
  });

  testWidgets('Add opens the add form and nothing is added', (tester) async {
    final lookup = _Lookup()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _open(tester, lookup: lookup);

    await tester.tap(find.bySemanticsLabel('Add First Film to your library'));
    await tester.pumpAndSettle();

    expect(find.byType(AddScreen), findsOneWidget);
    expect(lookup.added, 0);
    await home.stop(tester);
  });

  testWidgets('a failed read gives the reason and Retry reads again', (
    tester,
  ) async {
    final lookup = _Lookup()..answer = const Err(Unreachable());
    final home = await _open(tester, lookup: lookup);

    expect(find.text('Could not read From your import lists'), findsOneWidget);
    expect(find.byType(PosterCard), findsNothing);
    lookup.answer = _shelf([_movie(1, 'First Film')]);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(lookup.reads, 2);
    expect(find.byType(PosterCard), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('pulling down reads the lists again', (tester) async {
    final lookup = _Lookup()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _open(tester, lookup: lookup);
    expect(lookup.reads, 1);

    lookup.answer = _shelf([_movie(1, 'First Film'), _movie(2, 'New Film')]);
    await _pull(tester);

    expect(lookup.reads, 2);
    expect(find.byType(PosterCard), findsNWidgets(2));
    await home.stop(tester);
  });

  testWidgets('an old read keeps the posters, says so and switches Add off', (
    tester,
  ) async {
    final lookup = _Lookup()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _open(tester, lookup: lookup);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Add'))
          .onPressed,
      isNotNull,
    );

    lookup.answer = const Err(Unreachable());
    await _pull(tester);

    expect(find.byType(PosterCard), findsOneWidget);
    expect(find.byType(ReadStamp), findsOneWidget);
    expect(find.textContaining('This list is old'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Add'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byType(PosterCard), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(AddScreen), findsNothing);
    await home.stop(tester);
  });

  testWidgets('while reading the heading stays with a placeholder', (
    tester,
  ) async {
    final lookup = _Lookup()..gate = Completer<void>();
    final home = await _open(tester, lookup: lookup);

    expect(find.text('From your import lists'), findsOneWidget);
    expect(find.byType(PosterCard), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Loading')), findsWidgets);
    lookup.gate!.complete();
    await home.stop(tester);
  });

  testWidgets('with no import list it says so and offers Open import lists', (
    tester,
  ) async {
    final home = await _open(tester, lookup: _Lookup());

    expect(find.textContaining('has no import lists yet'), findsOneWidget);
    expect(find.text('Open import lists'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('with artwork off no image is asked for and none is built', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final lookup = _Lookup()
      ..answer = _shelf([_movie(1, 'First Film', poster: true)]);
    final home = await _open(
      tester,
      lookup: lookup,
      artwork: false,
      overrides: [spy.override],
    );

    expect(find.byType(PosterCard), findsOneWidget);
    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('with artwork on the loader is asked for the poster', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final lookup = _Lookup()
      ..answer = _shelf([_movie(1, 'First Film', poster: true)]);
    final home = await _open(tester, lookup: lookup, overrides: [spy.override]);

    expect(spy.served, contains(Uri.parse('https://images.invalid/1.jpg')));
    await tester.pump(const Duration(seconds: 11));
    await home.stop(tester);
  });

  testWidgets('a long rail in the tab builds only the cards near the screen', (
    tester,
  ) async {
    final lookup = _Lookup()
      ..answer = _shelf([
        for (var n = 0; n < 60; n++) _movie(100 + n, 'Long Film $n'),
      ]);
    final home = await _open(
      tester,
      lookup: lookup,
      size: const Size(320, 640),
    );

    final built = find.byType(PosterCard, skipOffstage: false);
    expect(built, findsWidgets);
    expect(built.evaluate().length, lessThan(15));
    expect(find.text('Long Film 39', skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('the first poster is on screen at 320 x 640', (tester) async {
    final lookup = _Lookup()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _open(
      tester,
      lookup: lookup,
      size: const Size(320, 640),
    );

    final card = tester.getRect(find.byType(PosterCard).first);
    expect(card.bottom, lessThanOrEqualTo(640));
    expect(card.left, greaterThanOrEqualTo(0));
    await home.stop(tester);
  });

  testWidgets('with a Lidarr as well a Movies and Music choice shows one set '
      'of rails at a time', (tester) async {
    final lookup = _Lookup()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _open(tester, lookup: lookup, withMusic: true);

    expect(find.text('Movies'), findsOneWidget);
    expect(find.text('Music'), findsOneWidget);
    expect(find.text('From your import lists'), findsOneWidget);
    expect(find.text('Search for an artist to add'), findsNothing);

    await tester.tap(find.text('Music'));
    await tester.pumpAndSettle();

    expect(find.text('Search for an artist to add'), findsOneWidget);
    expect(find.text('From your import lists'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('the choice opens on Movies, switches to Music and back and '
      'says which is selected', (tester) async {
    final semantics = tester.ensureSemantics();
    final lookup = _Lookup()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _open(tester, lookup: lookup, withMusic: true);

    expect(_isSelected(tester, 'Movies'), isTrue);
    expect(_isSelected(tester, 'Music'), isFalse);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.byIcon(Icons.library_music_outlined), findsOneWidget);
    expect(find.text('From your import lists'), findsOneWidget);

    await tester.tap(find.text('Music'));
    await tester.pumpAndSettle();
    expect(_isSelected(tester, 'Movies'), isFalse);
    expect(_isSelected(tester, 'Music'), isTrue);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.byIcon(Icons.movie_outlined), findsOneWidget);
    expect(find.text('Search for an artist to add'), findsOneWidget);
    expect(find.text('From your import lists'), findsNothing);

    await tester.tap(find.text('Movies'));
    await tester.pumpAndSettle();
    expect(_isSelected(tester, 'Movies'), isTrue);
    expect(_isSelected(tester, 'Music'), isFalse);
    expect(find.text('From your import lists'), findsOneWidget);
    expect(find.text('Search for an artist to add'), findsNothing);
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('the Movies and Music buttons are at least 48 dp high', (
    tester,
  ) async {
    final lookup = _Lookup()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _open(
      tester,
      lookup: lookup,
      withMusic: true,
      size: const Size(320, 640),
    );

    for (final label in ['Movies', 'Music']) {
      final button = find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate(
          (widget) => widget is ButtonStyleButton,
        ),
      );
      expect(tester.getSize(button.first).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(button.first).width, greaterThanOrEqualTo(48));
    }
    await home.stop(tester);
  });

  testWidgets('a Radarr alone has no choice and no Music', (tester) async {
    final lookup = _Lookup()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _open(tester, lookup: lookup);

    expect(find.byIcon(Icons.library_music_outlined), findsNothing);
    expect(find.byIcon(Icons.movie_outlined), findsNothing);
    expect(find.text('Music'), findsNothing);
    expect(find.text('From your import lists'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a Lidarr alone with no Seerr has the music rails and no '
      'choice', (tester) async {
    final home = await _open(tester, withRadarr: false, withMusic: true);

    expect(_navigation(home).discoverTabs, [DiscoverTab.browse]);
    expect(find.text('Search for an artist to add'), findsOneWidget);
    expect(find.byIcon(Icons.movie_outlined), findsNothing);
    expect(find.text('From your import lists'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('with two Radarr services the tab shows the first in the '
      'order of the profile', (tester) async {
    final first = _Lookup()
      ..answer = _shelf([_movie(1, 'First Services Film')]);
    final second = _Lookup()
      ..answer = _shelf([_movie(2, 'Second Services Film')]);
    final home = await _open(tester, lookup: first, second: second);

    expect(find.text('First Services Film'), findsWidgets);
    expect(find.text('Second Services Film'), findsNothing);
    expect(first.reads, 1);
    expect(second.reads, 0);
    await home.stop(tester);
  });

  testWidgets('the choice starts again on Movies when the profile changes', (
    tester,
  ) async {
    final lookup = _Lookup()..answer = _shelf([_movie(1, 'First Film')]);
    final home = await _open(tester, lookup: lookup, withMusic: true);
    await tester.tap(find.text('Music'));
    await tester.pumpAndSettle();
    expect(find.text('Search for an artist to add'), findsOneWidget);

    final profiles = home.app.services.profiles;
    final lidarr = home.app.services.registry.scope!
        .providers(CapabilityKind.library)
        .map((entry) => entry.$1)
        .firstWhere(
          (active) => active.module.descriptor.category == ModuleCategory.music,
        );
    await profiles.deleteInstance(lidarr.instance.id);
    await tester.pumpAndSettle();
    expect(find.text('From your import lists'), findsOneWidget);
    expect(find.byIcon(Icons.library_music_outlined), findsNothing);

    await home.app.add(_Lidarr(), 'Lidarr again');
    await tester.pumpAndSettle();
    expect(_isSelected(tester, 'Movies'), isTrue);
    expect(find.text('From your import lists'), findsOneWidget);
    await home.stop(tester);
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('the Movies and Music choice fits 320 x 640 from 100% to 300% '
        'text and is accessible in both views, $name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final lookup = _Lookup()
        ..answer = _shelf([
          _movie(1, 'A Rather Long Film Name Indeed'),
          _movie(2, 'Another One', status: MovieStatus.tba),
        ]);
      final home = await _open(
        tester,
        lookup: lookup,
        withMusic: true,
        size: const Size(320, 640),
        trueBlack: black,
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        for (final label in ['Movies', 'Music']) {
          final button = find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate(
              (widget) => widget is ButtonStyleButton,
            ),
          );
          expect(tester.getRect(button.first).left, greaterThanOrEqualTo(0));
          expect(tester.getRect(button.first).right, lessThanOrEqualTo(320));
          expect(tester.getSize(button.first).height, greaterThanOrEqualTo(48));
          expectTextFits(find.text(label));
        }
      }
      await expectAccessibleThroughout(
        tester,
        scrollable: _scrollable(),
        bothThemes: false,
      );

      await tester.tap(find.text('Music'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectAccessibleThroughout(
        tester,
        scrollable: _scrollable(),
        bothThemes: false,
      );
      semantics.dispose();
      await home.stop(tester);
    });
  }

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('the tab fits 320 dp from 100% to 300% text and is '
        'accessible, $name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final lookup = _Lookup()
        ..answer = _shelf([
          _movie(1, 'A Rather Long Film Name Indeed'),
          _movie(2, 'Another One', status: MovieStatus.tba),
        ]);
      final home = await _open(
        tester,
        lookup: lookup,
        size: const Size(320, 640),
        trueBlack: black,
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(find.text('From your import lists'));
      }
      await expectAccessibleThroughout(
        tester,
        scrollable: _scrollable(),
        bothThemes: false,
      );
      await home.stop(tester);
    });
  }

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets('a failed rail in the tab at ${scale * 100}% text is '
        'accessible', (tester) async {
      final lookup = _Lookup()..answer = const Err(Unreachable());
      final home = await _open(
        tester,
        lookup: lookup,
        size: const Size(320, 640),
        textScale: scale,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Retry'), findsOneWidget);
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      await home.stop(tester);
    });
  }
}
