library;

import 'dart:async';

import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart' show settle;
import '../../text_fits.dart';
import '../home/support.dart' show ArtworkSpy;
import 'support.dart' show film, show;
import 'tab_support.dart';

final _noon = DateTime(2026, 12, 24, 12);

const _title = 'Because you have these movies';

const _seriesTitle = 'Because you have these series';

TabLibrary _radarr(FakeLibrary library) =>
    (name: 'Radarr', category: ModuleCategory.movies, library: library);

TabLibrary _sonarr(FakeLibrary library) =>
    (name: 'Sonarr', category: ModuleCategory.series, library: library);

void _seed(TabSeerr seerr) {
  seerr
    ..pages[DiscoveryCategory.trending] = tabPage([
      entry(1, 'Rated Film', rating: 7.2),
      entry(2, 'Unrated Film'),
    ])
    ..related_[100] = tabPage([
      entry(10, 'Only From One', rating: 6.1),
      entry(11, 'From Both', rating: 8.4, poster: 'both'),
      entry(12, 'Already Owned'),
    ])
    ..related_[101] = tabPage([
      entry(11, 'From Both', rating: 8.4, poster: 'both'),
      entry(13, 'Asked For', requestStatus: RequestStatus.pending),
    ]);
}

Future<(TabHarness, FakeLibrary)> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3200),
  void Function(TabSeerr seerr)? seed,
  void Function(FakeLibrary library)? prepare,
  bool artwork = true,
  ArtworkSpy? spy,
  bool pump = true,
  bool trueBlack = false,
}) async {
  final library = FakeLibrary();
  final home = await TabHarness.start(
    tester,
    size: size,
    seed: seed ?? _seed,
    libraries: [_radarr(library)],
  );
  library.items = [
    film(home.libraryIds['Radarr']!, 1, 'Owned One', tmdb: 100, year: 2020),
    film(home.libraryIds['Radarr']!, 2, 'Owned Two', tmdb: 101, year: 2021),
    film(home.libraryIds['Radarr']!, 3, 'Already Owned', tmdb: 12, year: 2019),
  ];
  prepare?.call(library);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  if (pump) {
    await home.pump(
      tester,
      now: _noon,
      trueBlack: trueBlack,
      overrides: [?spy?.override],
    );
  }
  return (home, library);
}

Finder _card(String title) => find
    .ancestor(
      of: find.text(title, skipOffstage: false),
      matching: find.byType(PosterCard, skipOffstage: false),
    )
    .first;

Finder _scrollable() => find
    .descendant(
      of: find.byType(DiscoverBrowse),
      matching: find.byType(Scrollable),
    )
    .first;

void main() {
  testWidgets('a poster shows the rating that was read, in words and a star', (
    tester,
  ) async {
    final (home, _) = await _open(tester);

    expect(
      find.descendant(of: _card('Rated Film'), matching: find.text('7.2')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _card('Rated Film'),
        matching: find.byIcon(Icons.star),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^Rated Film.*Rated 7.2 out of 10')),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('a title nobody voted on shows no star and no number', (
    tester,
  ) async {
    final (home, _) = await _open(tester);

    expect(
      find.descendant(
        of: _card('Unrated Film'),
        matching: find.byIcon(Icons.star),
      ),
      findsNothing,
    );
    expect(find.bySemanticsLabel(RegExp('^Unrated Film.*Rated')), findsNothing);
    await home.stop(tester);
  });

  testWidgets('the Because you have rail follows the first rail', (
    tester,
  ) async {
    final (home, _) = await _open(tester);

    expect(find.text(_title), findsOneWidget);
    expect(find.text(_seriesTitle), findsNothing);
    expect(
      find.text(
        'Movies that resemble ones in your library, the most '
        'recommended first.',
      ),
      findsOneWidget,
    );
    final heading = tester.getTopLeft(find.text(_title)).dy;
    expect(heading, greaterThan(tester.getTopLeft(find.text('Trending')).dy));
    expect(
      heading,
      lessThan(tester.getTopLeft(find.text('Popular movies')).dy),
    );
    await home.stop(tester);
  });

  testWidgets('recommendations come from the titles the library has, the '
      'most recommended first, without what is already held', (tester) async {
    final (home, _) = await _open(tester);

    expect(home.seerr.relatedAsks, unorderedEquals([100, 101, 12]));
    final names = [
      for (final card in tester.widgetList<PosterCard>(
        find.descendant(
          of: find.byType(PosterRail).at(1),
          matching: find.byType(PosterCard),
        ),
      ))
        card.title,
    ];
    expect(names, ['From Both', 'Only From One', 'Asked For']);
    expect(find.text('Already Owned', skipOffstage: false), findsNothing);
    expect(
      find.descendant(
        of: _card('From Both'),
        matching: find.text('Because you have Owned One, Owned Two'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card('From Both'), matching: find.text('8.4')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card('Asked For'), matching: find.text('Requested')),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('a recommendation opens its title page', (tester) async {
    final (home, _) = await _open(tester);

    await tester.tap(_card('Only From One'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item title-10'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('series come from the Sonarr library and are named so', (
    tester,
  ) async {
    final radarr = FakeLibrary();
    final sonarr = FakeLibrary(itemKind: MediaKind.series);
    final home = await TabHarness.start(
      tester,
      size: const Size(400, 3200),
      seed: (seerr) {
        _seed(seerr);
        seerr.related_[200] = tabPage([
          entry(20, 'Kin Show', type: DiscoveryMediaType.series, rating: 9.1),
        ]);
      },
      libraries: [_radarr(radarr), _sonarr(sonarr)],
    );
    sonarr.items = [
      show(home.libraryIds['Sonarr']!, 1, 'Held Show', tmdb: 200, tvdb: 5),
    ];
    await home.pump(tester, now: _noon);

    expect(find.text(_seriesTitle), findsOneWidget);
    expect(
      find.descendant(of: _card('Kin Show'), matching: find.text('9.1')),
      findsOneWidget,
    );
    expect(find.text(_title), findsNothing);
    expect(home.seerr.relatedAsks, [200]);
    await home.stop(tester);
  });

  testWidgets('without a Radarr or Sonarr there is no such rail and nothing '
      'is asked', (tester) async {
    final home = await TabHarness.start(tester, seed: _seed);
    await home.pump(tester, now: _noon);

    expect(find.text(_title), findsNothing);
    expect(find.text(_seriesTitle), findsNothing);
    expect(home.seerr.relatedAsks, isEmpty);
    await home.stop(tester);
  });

  testWidgets('an empty library and a library that already holds every '
      'recommendation leave no empty rail', (tester) async {
    final (empty, library) = await _open(
      tester,
      prepare: (library) => library.items = const [],
    );
    expect(find.text(_title), findsNothing);
    expect(empty.seerr.relatedAsks, isEmpty);
    expect(library.listed, greaterThan(0));
    await empty.stop(tester);

    final (held, _) = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr
          ..related_[100] = tabPage([entry(12, 'Already Owned')])
          ..related_[101] = tabPage(const []);
      },
    );
    expect(find.text(_title), findsNothing);
    expect(find.text('Trending'), findsWidgets);
    await held.stop(tester);
  });

  testWidgets('a library that cannot be read says so and retries alone', (
    tester,
  ) async {
    final (home, library) = await _open(
      tester,
      prepare: (library) => library.failure = const Unreachable(),
    );

    expect(find.text('Could not read $_title'), findsOneWidget);
    expect(find.text('Rated Film'), findsWidgets);
    library.failure = null;
    await tester.tap(find.bySemanticsLabel('Retry $_title'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Could not read $_title'), findsNothing);
    expect(find.text('From Both'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('a recommendation that cannot be read for one title still '
      'shows the others, and for all says so', (tester) async {
    final (home, _) = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.related_[101] = const Err(Unreachable());
      },
    );
    expect(find.text('From Both'), findsWidgets);
    expect(find.text('Could not read $_title'), findsNothing);
    await home.stop(tester);

    final (lost, _) = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr
          ..related_[100] = const Err(Unreachable())
          ..related_[101] = const Err(Unreachable())
          ..related_[12] = const Err(Unreachable());
      },
    );
    expect(find.text('Could not read $_title'), findsOneWidget);
    expect(find.text('From Both', skipOffstage: false), findsNothing);
    await lost.stop(tester);
  });

  testWidgets('while the library is read the rail says Loading and shows '
      'blocks', (tester) async {
    final gate = Completer<void>();
    final (home, _) = await _open(
      tester,
      prepare: (library) => library.gate = gate,
    );

    expect(find.bySemanticsLabel('Loading $_title'), findsOneWidget);
    expect(find.text('From Both', skipOffstage: false), findsNothing);
    gate.complete();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.bySemanticsLabel('Loading $_title'), findsNothing);
    expect(find.text('From Both'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('keeps the posters and stamps the rail when a later read '
      'fails', (tester) async {
    final (home, library) = await _open(tester);
    expect(find.byType(ReadStamp), findsNothing);

    library.failure = const Unreachable();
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

    expect(find.text('From Both'), findsWidgets);
    expect(find.text('Could not read $_title'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(PosterRail).at(1),
        matching: find.byType(ReadStamp),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('with artwork off no picture is requested and the tile has the '
      'title and the rating', (tester) async {
    final spy = ArtworkSpy();
    final (home, _) = await _open(tester, spy: spy, artwork: false);

    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    expect(
      find.descendant(
        of: _card('From Both'),
        matching: find.byType(ArtworkPlaceholder),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card('From Both'), matching: find.text('8.4')),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('with artwork on the recommendation asks for its poster', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final (home, _) = await _open(tester, spy: spy);

    expect(spy.served, contains(Uri.parse('https://images.invalid/both.jpg')));
    await home.stop(tester);
  });

  testWidgets('a long rail builds only the cards near the screen', (
    tester,
  ) async {
    final (home, _) = await _open(
      tester,
      size: const Size(320, 3200),
      seed: (seerr) {
        _seed(seerr);
        seerr.related_[100] = tabPage([
          for (var n = 0; n < 40; n++)
            entry(300 + n, 'Many Film $n', rating: 5 + n / 10),
        ]);
      },
    );

    final rail = find.byType(PosterRail).at(1);
    final built = find.descendant(
      of: rail,
      matching: find.byType(PosterCard, skipOffstage: false),
    );
    expect(built, findsWidgets);
    expect(built.evaluate().length, lessThan(12));
    expect(find.text('Many Film 19', skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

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
      final (home, _) = await _open(
        tester,
        size: const Size(320, 2400),
        trueBlack: black,
        seed: (seerr) {
          _seed(seerr);
          seerr.related_[100] = tabPage([
            entry(
              10,
              'A Very Long Recommended Title That Must Wrap Over Lines',
              rating: 9.9,
              availability: Availability.partial,
            ),
          ]);
        },
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(find.text(_title));
        expectTextFits(find.textContaining('A Very Long Recommended'));
        expect(find.text('9.9'), findsOneWidget);
        expect(find.byIcon(Icons.star), findsWidgets);
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      await home.stop(tester);
    });
  }
}
