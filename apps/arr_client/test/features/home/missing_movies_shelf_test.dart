library;

import 'dart:async';

import 'package:arr_client/features/artwork/row_thumbnail.dart';
import 'package:arr_client/features/home/dashboard/dashboard_card.dart';
import 'package:arr_client/features/home/dashboard/dashboard_logic.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import 'services_strip_test.dart' show location, noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.command,
  CapabilityKind.library,
};

Movie _movie(
  int id,
  DateTime? released, {
  String? title,
  int? year = 2024,
  ItemState state = ItemState.missing,
  bool monitored = true,
  String? instanceId,
  List<MediaImage> images = const [],
  DateTime? physical,
  DateTime? cinemas,
}) => Movie(
  ref: ItemRef(
    instanceId: instanceId ?? 'x',
    kind: MediaKind.movie,
    remoteId: id,
  ),
  title: title ?? 'Movie $id',
  sortTitle: title ?? 'Movie $id',
  monitored: monitored,
  state: state,
  year: year,
  digitalRelease: released,
  physicalRelease: physical,
  inCinemas: cinemas,
  images: images,
);

List<MediaImage> _art(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  void Function(HomeHarness home, FakeServer server)? seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    names: const ['Movies'],
    size: size,
    offers: _offers,
  );
  final server = home.server('Movies');
  seed?.call(home, server);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    overrides: [?spy?.override],
  );
  await tester.tap(find.text('Movies').first);
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  await openServiceDetails(tester);
  return home;
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.stop(tester);
}

List<Movie> _seed(HomeHarness home, int count, {bool art = true}) => [
  for (var i = 1; i <= count; i++)
    _movie(
      i,
      DateTime(2026, 11, 25).subtract(Duration(days: i)),
      instanceId: home.ids['Movies'],
      images: art ? _art('movie$i') : const [],
    ),
];

Finder _card(String title) => find.ancestor(
  of: find.text(title, skipOffstage: false),
  matching: find.byType(DashboardCard, skipOffstage: false),
);

Finder get _search => find.widgetWithText(FilledButton, 'Search');

Finder _searchOf(String title) => find.descendant(
  of: find.ancestor(of: _card(title), matching: find.byType(Column)).first,
  matching: _search,
);

void main() {
  group('the shelf logic', () {
    final now = DateTime(2026, 11, 26, 12);

    test('is empty with nothing missing', () {
      expect(missingShelf(const [], now), isEmpty);
    });

    test('keeps one', () {
      final one = _movie(1, DateTime(2026, 11, 25));
      expect(missingShelf([one], now), [one]);
    });

    test('keeps the newest eight of nine, newest first', () {
      final nine = [
        for (var i = 1; i <= 9; i++) _movie(i, DateTime(2026, 11, i)),
      ];
      expect(missingShelf(nine, now).map((m) => m.ref.remoteId), [
        9,
        8,
        7,
        6,
        5,
        4,
        3,
        2,
      ]);
    });

    test('leaves out queued, unreleased and unmonitored movies', () {
      final shown = missingShelf([
        _movie(1, DateTime(2026, 11, 20)),
        _movie(2, DateTime(2026, 11, 21), state: ItemState.downloading),
        _movie(3, DateTime(2026, 11, 22), monitored: false),
        _movie(4, DateTime(2026, 12, 27), state: ItemState.unreleased),
        _movie(5, DateTime(2026, 11, 23), state: ItemState.downloaded),
        _movie(6, DateTime(2026, 11, 24), state: ItemState.needsAttention),
      ], now);
      expect(shown.map((m) => m.ref.remoteId), [1]);
    });

    test('puts a movie without a release date after the dated ones', () {
      final shown = missingShelf([
        _movie(1, null),
        _movie(2, DateTime(2026, 11, 20)),
      ], now);
      expect(shown.map((m) => m.ref.remoteId), [2, 1]);
    });

    test('reads the digital release first, then physical, then cinemas', () {
      final digital = DateTime(2026, 11, 1);
      final physical = DateTime(2026, 11, 2);
      final cinemas = DateTime(2026, 11, 3);
      expect(
        movieReleaseDate(
          _movie(1, digital, physical: physical, cinemas: cinemas),
        ),
        digital,
      );
      expect(
        movieReleaseDate(_movie(1, null, physical: physical, cinemas: cinemas)),
        physical,
      );
      expect(movieReleaseDate(_movie(1, null, cinemas: cinemas)), cinemas);
      expect(movieReleaseDate(_movie(1, DateTime(1))), isNull);
    });

    test('keeps the server order for the same release date', () {
      final same = DateTime(2026, 11, 20);
      final shown = missingShelf([
        _movie(3, same),
        _movie(1, same),
        _movie(2, same),
      ], now);
      expect(shown.map((m) => m.ref.remoteId), [3, 1, 2]);
    });
  });

  testWidgets('shows the newest missing movies in red with the word', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = _seed(home, 3);
        server.missingTotal = 12;
      },
    );

    expect(find.text('Missing'), findsWidgets);
    expect(find.textContaining('12 on the Wanted list'), findsOneWidget);
    expect(find.text('See all missing'), findsOneWidget);
    expect(find.text('Movie 1 (2024)'), findsOneWidget);
    expect(find.text('Released 2026'), findsWidgets);
    expect(
      tester.getTopLeft(find.text('Movie 1 (2024)')).dx,
      lessThan(tester.getTopLeft(find.text('Movie 2 (2024)')).dx),
    );
    final first = _card('Movie 1 (2024)');
    expect(
      find.descendant(of: first, matching: find.byType(StateBadge)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: first, matching: find.text('Missing')),
      findsOneWidget,
    );
    expect(home.server('Movies').missingReads, 1);
    await _finish(tester, home);
  });

  testWidgets('a movie without a year shows its title alone', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = [
        _movie(
          1,
          DateTime(2026, 11, 25),
          title: 'Plain',
          year: null,
          instanceId: home.ids['Movies'],
        ),
      ],
    );

    expect(find.text('Plain'), findsOneWidget);
    expect(find.text('Released 2026'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('the total can exceed the cards and says what it counts', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = [
          _movie(1, DateTime(2026, 11, 25), instanceId: home.ids['Movies']),
          _movie(
            2,
            DateTime(2027, 3, 1),
            state: ItemState.unreleased,
            instanceId: home.ids['Movies'],
          ),
          _movie(
            3,
            DateTime(2026, 11, 20),
            state: ItemState.downloading,
            instanceId: home.ids['Movies'],
          ),
        ];
        server.missingTotal = 3;
      },
    );

    expect(
      find.text(
        '3 on the Wanted list, including movies not out yet or in the queue',
      ),
      findsOneWidget,
    );
    expect(find.byType(DashboardCard, skipOffstage: false), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('the poster is portrait, two to three', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 1, art: false),
    );

    final size = tester.getSize(
      find.descendant(
        of: _card('Movie 1 (2024)'),
        matching: find.byType(PosterThumbnail),
      ),
    );
    expect(size.height / size.width, closeTo(1.5, 0.001));
    await _finish(tester, home);
  });

  testWidgets('forty missing movies build no more than eight cards', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = _seed(home, 40, art: false);
        server.missingTotal = 400;
      },
    );

    expect(find.textContaining('400 on the Wanted list'), findsOneWidget);
    expect(find.byType(DashboardCard, skipOffstage: false), findsNWidgets(8));
    expect(find.text('Movie 9 (2024)', skipOffstage: false), findsNothing);
    expect(find.text('Movie 8 (2024)', skipOffstage: false), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('is not on the page with nothing missing', (tester) async {
    final home = await _open(tester);

    expect(find.text('See all missing'), findsNothing);
    expect(find.textContaining('missing'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('leaves out a movie that is in the queue or not yet out', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = [
          _movie(
            1,
            DateTime(2026, 11, 25),
            title: 'Queued',
            state: ItemState.downloading,
          ),
          _movie(
            2,
            DateTime(2027, 3, 1),
            title: 'Future',
            state: ItemState.unreleased,
          ),
          _movie(3, DateTime(2026, 11, 24), title: 'Gone'),
        ];
      },
    );

    expect(find.text('Queued (2024)'), findsNothing);
    expect(find.text('Future (2024)'), findsNothing);
    expect(find.text('Gone (2024)'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('opens the wanted list from See all missing', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 1),
    );

    await tester.tap(find.text('See all missing'));
    await tester.pumpAndSettle();

    expect(location(tester), '/more/wanted');
    await _finish(tester, home);
  });

  testWidgets('Search sends the movie of its own card, once, and says so', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 3),
    );
    final server = home.server('Movies');
    final writes = server.searches.length;

    final second = _searchOf('Movie 2 (2024)');
    await tester.ensureVisible(second);
    await tester.tap(second);
    await tester.pumpAndSettle();

    expect(server.searches.skip(writes), [
      [2],
    ]);
    expect(find.text('Movies accepted a search for Movie 2.'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('a refused search says so and the button can be tried again', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = _seed(home, 2);
        server.searchAnswer = const Err(Unreachable());
      },
    );
    final server = home.server('Movies');

    await tester.tap(_searchOf('Movie 1 (2024)'));
    await tester.pumpAndSettle();

    expect(server.searches, [
      [1],
    ]);
    expect(find.textContaining('accepted a search'), findsNothing);
    expect(find.text('Search'), findsWidgets);
    await _finish(tester, home);
  });

  testWidgets('pulling the page down reads the shelf again', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 2),
    );
    final server = home.server('Movies');
    final before = server.missingReads;

    server.missing = [
      _movie(
        7,
        DateTime(2026, 11, 25, 22),
        title: 'Fresh',
        instanceId: home.ids['Movies'],
      ),
    ];
    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await tester.pumpAndSettle();

    expect(server.missingReads, greaterThan(before));
    expect(find.text('Fresh (2024)'), findsOneWidget);
    expect(find.text('Movie 1 (2024)'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('while a search is sent the button says so and cannot repeat', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = _seed(home, 2);
        server.searching = Completer<void>();
      },
    );
    final server = home.server('Movies');

    await tester.tap(_search.first);
    await tester.pump();

    expect(find.text('Searching'), findsWidgets);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Searching').first,
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Searching').first, warnIfMissed: false);
    await tester.pump();
    expect(server.searches.length, 1);

    server.searching!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsWidgets);
    semantics.dispose();
    await _finish(tester, home);
  });

  testWidgets('tapping a card opens its movie', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 1),
    );

    await tester.tap(find.text('Movie 1 (2024)'));
    await tester.pumpAndSettle();

    expect(location(tester), isNot('/service/${home.ids['Movies']}'));
    await _finish(tester, home);
  });

  testWidgets(
    'a failed read shows the error with Retry, never nothing missing',
    (tester) async {
      final home = await _open(
        tester,
        seed: (home, server) {
          server.missing = _seed(home, 2);
          server.missingFailure = const Unreachable();
        },
      );
      final server = home.server('Movies');

      expect(find.text('See all missing'), findsNothing);
      expect(find.textContaining('Nothing missing'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.byType(DashboardCard), findsNothing);
      expect(find.text('Downloading now'), findsOneWidget);

      server.missingFailure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsNothing);
      expect(find.text('Movie 1 (2024)'), findsOneWidget);
      await _finish(tester, home);
    },
  );

  testWidgets('a slow read says nothing about missing movies until it ends', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = _seed(home, 2);
        server.missingHeld = Completer<void>();
      },
    );
    final server = home.server('Movies');

    expect(find.text('Downloading now'), findsOneWidget);
    expect(find.textContaining('Nothing missing'), findsNothing);
    expect(find.text('Movie 1 (2024)'), findsNothing);
    server.missingHeld!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Movie 1 (2024)'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('each card asks for its own poster', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(
      tester,
      spy: spy,
      seed: (home, server) => server.missing = _seed(home, 2),
    );

    String asked(String title) {
      final thumbnail = tester.widget<PosterThumbnail>(
        find.descendant(
          of: _card(title),
          matching: find.byType(PosterThumbnail),
        ),
      );
      return thumbnail.images.map((image) => '${image.remoteUrl}').join(' ');
    }

    expect(asked('Movie 1 (2024)'), 'https://images.invalid/movie1.jpg');
    expect(asked('Movie 2 (2024)'), 'https://images.invalid/movie2.jpg');
    expect(
      spy.served,
      contains(Uri.parse('https://images.invalid/movie1.jpg')),
    );
    await _finish(tester, home);
  });

  testWidgets('with third-party artwork off, a placeholder and no request', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final home = await _open(
      tester,
      spy: spy,
      artwork: false,
      seed: (home, server) => server.missing = _seed(home, 2),
    );

    expect(find.text('Movie 1 (2024)'), findsOneWidget);
    expect(spy.served, isEmpty);
    expect(find.byType(Image), findsNothing);
    expect(
      find.descendant(
        of: _card('Movie 1 (2024)'),
        matching: find.byType(PosterThumbnail),
      ),
      findsOneWidget,
    );
    await _finish(tester, home);
  });

  for (var step = 4; step <= 12; step++) {
    final scale = step / 4;
    testWidgets('fits 320 dp at text ${scale}x and is spoken with title, '
        'year and state', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 3600),
        textScale: scale,
        seed: (home, server) {
          server.missing = [
            _movie(
              1,
              DateTime(2026, 11, 25),
              title: 'A Very Long Movie Title That Must Wrap',
              instanceId: home.ids['Movies'],
            ),
          ];
          server.missingTotal = 1;
        },
      );

      expect(tester.takeException(), isNull);
      expectTextFits(find.textContaining('A Very Long Movie'));
      expect(
        find.bySemanticsLabel(
          RegExp(
            r'^A Very Long Movie Title That Must Wrap \(2024\), '
            r'Released 2026, Missing$',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Search for A Very Long Movie Title That Must Wrap',
        ),
        findsOneWidget,
      );
      expect(tester.getSize(_search.first).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(_search.first).width, greaterThanOrEqualTo(48));
      await expectAccessibleThroughout(tester, pages: 90);
      semantics.dispose();
      await _finish(tester, home);
    });
  }

  testWidgets('is accessible in true black at 320 dp and 300% text', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final home = await _open(
      tester,
      size: const Size(320, 3600),
      textScale: 3,
      trueBlack: true,
      seed: (home, server) => server.missing = _seed(home, 2),
    );

    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).colorScheme.surface,
      const Color(0xFF000000),
    );
    expect(
      find.descendant(
        of: _card('Movie 1 (2024)'),
        matching: find.byType(StateBadge),
      ),
      findsOneWidget,
    );
    await expectAccessibleThroughout(tester, bothThemes: false, pages: 90);
    semantics.dispose();
    await _finish(tester, home);
  });
}
