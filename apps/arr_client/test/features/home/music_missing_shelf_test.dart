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
import 'services_strip_test.dart' show location, noon, tile;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.command,
  CapabilityKind.library,
};

Album _album(
  int id,
  DateTime? released, {
  String artist = 'Air',
  String? title,
  ItemState state = ItemState.missing,
  bool monitored = true,
  int files = 0,
  int tracks = 12,
  String? instanceId,
  List<MediaImage> images = const [],
}) => Album(
  ref: ItemRef(
    instanceId: instanceId ?? 'x',
    kind: MediaKind.album,
    remoteId: id,
  ),
  title: title ?? 'Album $id',
  sortTitle: title ?? 'Album $id',
  monitored: monitored,
  state: state,
  year: released?.year,
  releaseDate: released?.toUtc(),
  parentTitle: artist,
  trackFileCount: files,
  trackCount: tracks,
  images: images,
);

List<MediaImage> _art(String name) => [
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3000),
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  void Function(HomeHarness home, FakeServer server)? seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    names: const ['Music'],
    size: size,
    category: ModuleCategory.music,
    itemKind: MediaKind.album,
    offers: _offers,
  );
  final server = home.server('Music');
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
  await tester.tap(tile('Music').first);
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

List<Album> _seed(
  HomeHarness home,
  int count, {
  int from = 1,
  bool art = true,
}) => [
  for (var i = 0; i < count; i++)
    _album(
      from + i,
      DateTime(2026, 11, 25 - i, 12),
      artist: 'Band ${from + i}',
      title: 'Record ${from + i}',
      files: i % 3,
      instanceId: home.ids['Music'],
      images: art ? _art('record${from + i}') : const [],
    ),
];

Finder _card(String name) =>
    find.ancestor(of: find.text(name), matching: find.byType(DashboardCard));

Finder get _search => find.widgetWithText(FilledButton, 'Search');

Finder _searchOf(String name) => find.descendant(
  of: find.ancestor(of: _card(name), matching: find.byType(Column)).first,
  matching: _search,
);

void main() {
  group('the shelf logic for albums', () {
    final now = DateTime(2026, 11, 26, 12);

    test('is empty with nothing missing', () {
      expect(missingShelf(const [], now), isEmpty);
    });

    test('keeps one', () {
      final one = _album(1, DateTime(2026, 11, 25));
      expect(missingShelf([one], now), [one]);
    });

    test('keeps the newest eight of nine, newest first', () {
      final nine = [
        for (var i = 1; i <= 9; i++) _album(i, DateTime(2026, 11, i)),
      ];
      final shown = missingShelf(nine, now);
      expect(shown.map((e) => e.ref.remoteId), [9, 8, 7, 6, 5, 4, 3, 2]);
    });

    test(
      'leaves out queued, unmonitored, unreleased and downloaded albums',
      () {
        final shown = missingShelf([
          _album(1, DateTime(2026, 11, 20)),
          _album(2, DateTime(2026, 11, 21), state: ItemState.downloading),
          _album(3, DateTime(2026, 11, 22), state: ItemState.unmonitored),
          _album(4, DateTime(2026, 11, 27), state: ItemState.unreleased),
          _album(5, DateTime(2026, 11, 23), state: ItemState.downloaded),
          _album(6, DateTime(2026, 11, 24), monitored: false),
          _album(7, DateTime(2026, 11, 19), state: ItemState.needsAttention),
        ], now);
        expect(shown.map((e) => e.ref.remoteId), [1]);
      },
    );

    test('keeps an album that has some tracks and misses others', () {
      final some = _album(
        1,
        DateTime(2026, 11, 20),
        state: ItemState.partial,
        files: 3,
      );
      expect(missingShelf([some], now), [some]);
    });

    test('puts an album without a date last and keeps the server order', () {
      final same = DateTime(2026, 11, 20);
      final shown = missingShelf([
        _album(4, null),
        _album(3, same),
        _album(1, same),
        _album(2, DateTime(2026, 11, 22)),
      ], now);
      expect(shown.map((e) => e.ref.remoteId), [2, 3, 1, 4]);
    });
  });

  testWidgets('shows the newest missing albums in red with the word', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = [
          _album(
            1,
            DateTime(2026, 11, 25, 12),
            artist: 'Boards of Canada',
            title: 'Geogaddi',
            files: 3,
            tracks: 12,
            instanceId: home.ids['Music'],
          ),
          ..._seed(home, 2, from: 2),
        ];
        server.missingTotal = 12;
      },
    );

    expect(find.text('Missing'), findsWidgets);
    expect(find.text('12 missing'), findsOneWidget);
    expect(find.text('See all missing'), findsOneWidget);
    expect(find.text('Boards of Canada - Geogaddi'), findsOneWidget);
    expect(find.text('Released 2026'), findsWidgets);
    expect(find.text('3 of 12 tracks on disk'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Boards of Canada - Geogaddi')).dx,
      lessThan(tester.getTopLeft(find.text('Band 2 - Record 2')).dx),
    );
    final first = _card('Boards of Canada - Geogaddi');
    expect(
      find.descendant(of: first, matching: find.byType(StateBadge)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: first, matching: find.text('Missing')),
      findsOneWidget,
    );
    expect(home.server('Music').missingReads, 1);
    expect(home.server('Music').searches, isEmpty);
    await _finish(tester, home);
  });

  testWidgets('builds eight cards of forty and no more', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = _seed(home, 40, art: false);
        server.missingTotal = 400;
      },
    );

    expect(find.text('400 missing'), findsOneWidget);
    expect(find.byType(DashboardCard, skipOffstage: false), findsNWidgets(8));
    expect(find.text('Band 9 - Record 9', skipOffstage: false), findsNothing);
    expect(find.text('Band 8 - Record 8', skipOffstage: false), findsOneWidget);
    expect(home.server('Music').missingReads, 1);
    await _finish(tester, home);
  });

  testWidgets('is not on the page with nothing missing', (tester) async {
    final home = await _open(tester);

    expect(find.text('See all missing'), findsNothing);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Downloading now'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('leaves out an album in the queue and an unreleased one', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = [
          _album(
            1,
            DateTime(2026, 11, 25),
            title: 'Queued Album',
            state: ItemState.downloading,
          ),
          _album(
            2,
            DateTime(2026, 11, 27),
            title: 'Future Album',
            state: ItemState.unreleased,
          ),
          _album(3, DateTime(2026, 11, 24), title: 'Gone Album'),
        ];
      },
    );

    expect(find.textContaining('Queued Album'), findsNothing);
    expect(find.textContaining('Future Album'), findsNothing);
    expect(find.textContaining('Gone Album'), findsOneWidget);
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

  testWidgets('Search sends the album of its own card, once, and says so', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 3),
    );
    final server = home.server('Music');

    final second = _searchOf('Band 2 - Record 2');
    await tester.ensureVisible(second);
    await tester.tap(second);
    await tester.pumpAndSettle();

    expect(server.searches, [
      [2],
    ]);
    expect(
      find.text('Music accepted a search for Band 2 - Record 2.'),
      findsOneWidget,
    );
    expect(find.textContaining('Search all'), findsNothing);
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
    final server = home.server('Music');

    await tester.tap(_searchOf('Band 1 - Record 1'));
    await tester.pumpAndSettle();

    expect(server.searches, [
      [1],
    ]);
    expect(find.textContaining('accepted a search'), findsNothing);
    expect(find.textContaining('Music: '), findsOneWidget);
    expect(find.text('Search'), findsWidgets);
    await _finish(tester, home);
  });

  testWidgets('pulling the page down reads the shelf again', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 2),
    );
    final server = home.server('Music');
    final before = server.missingReads;

    server.missing = [
      _album(
        7,
        DateTime(2026, 11, 25, 22),
        artist: 'Fresh',
        title: 'Newer',
        instanceId: home.ids['Music'],
      ),
    ];
    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await tester.pumpAndSettle();

    expect(server.missingReads, greaterThan(before));
    expect(find.text('Fresh - Newer'), findsOneWidget);
    expect(find.text('Band 1 - Record 1'), findsNothing);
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
    final server = home.server('Music');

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
    expect(find.bySemanticsLabel('Searching'), findsWidgets);
    await tester.tap(find.text('Searching').first, warnIfMissed: false);
    await tester.pump();
    expect(server.searches.length, 1);

    server.searching!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsWidgets);
    semantics.dispose();
    await _finish(tester, home);
  });

  testWidgets('tapping a card opens its album', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 1),
    );

    await tester.tap(find.text('Band 1 - Record 1'));
    await tester.pumpAndSettle();

    expect(location(tester), isNot('/service/${home.ids['Music']}'));
    await _finish(tester, home);
  });

  testWidgets('a failed read shows the error with Retry, then the shelf', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = _seed(home, 2);
        server.missingFailure = const Unreachable();
      },
    );
    final server = home.server('Music');

    expect(find.text('See all missing'), findsNothing);
    expect(find.textContaining('missing'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(DashboardCard), findsNothing);
    expect(find.text('Downloading now'), findsNothing);

    server.missingFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsNothing);
    expect(find.text('Band 1 - Record 1'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('a slow read does not claim nothing is missing', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = _seed(home, 2);
        server.missingHeld = Completer<void>();
      },
    );
    final server = home.server('Music');

    expect(find.text('Downloading now'), findsNothing);
    expect(find.text('Band 1 - Record 1'), findsNothing);
    expect(find.textContaining('missing'), findsNothing);
    expect(find.text('Retry'), findsNothing);
    server.missingHeld!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Band 1 - Record 1'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('each card shows its own cover, square', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(
      tester,
      spy: spy,
      seed: (home, server) => server.missing = _seed(home, 2),
    );

    String asked(String name) {
      final thumbnail = tester.widget<CoverThumbnail>(
        find.descendant(of: _card(name), matching: find.byType(CoverThumbnail)),
      );
      return thumbnail.images.map((image) => '${image.remoteUrl}').join(' ');
    }

    expect(asked('Band 1 - Record 1'), 'https://images.invalid/record1.jpg');
    expect(asked('Band 2 - Record 2'), 'https://images.invalid/record2.jpg');
    expect(
      spy.served,
      contains(Uri.parse('https://images.invalid/record1.jpg')),
    );
    final size = tester.getSize(
      find.descendant(
        of: _card('Band 1 - Record 1'),
        matching: find.byType(CoverThumbnail),
      ),
    );
    expect(size.width, size.height);
    await _finish(tester, home);
  });

  testWidgets('an album without a cover shows a square placeholder', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 1, art: false),
    );

    final size = tester.getSize(
      find.descendant(
        of: _card('Band 1 - Record 1'),
        matching: find.byType(CoverThumbnail),
      ),
    );
    expect(size.width, size.height);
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

    expect(find.text('Band 1 - Record 1'), findsOneWidget);
    expect(spy.served, isEmpty);
    expect(find.byType(Image), findsNothing);
    expect(
      find.descendant(
        of: _card('Band 1 - Record 1'),
        matching: find.byType(CoverThumbnail),
      ),
      findsOneWidget,
    );
    await _finish(tester, home);
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets('fits 320 dp at ${(scale * 100).round()}% text and is spoken '
        'with album, year, tracks and state', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 3000),
        textScale: scale,
        seed: (home, server) {
          server.missing = [
            _album(
              1,
              DateTime(2019, 11, 25, 12),
              artist: 'A Very Long Band Name That Must Wrap',
              title: 'An Equally Long Album Title',
              files: 3,
              instanceId: home.ids['Music'],
            ),
          ];
          server.missingTotal = 1;
        },
      );

      expect(tester.takeException(), isNull);
      expectTextFits(find.textContaining('A Very Long Band'));
      expect(
        find.bySemanticsLabel(
          'A Very Long Band Name That Must Wrap - An Equally Long Album '
          'Title, Released 2019, 3 of 12 tracks on disk, Missing',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Search for A Very Long Band Name That Must Wrap - An Equally '
          'Long Album Title',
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

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('is accessible at 320 dp and 300% text, $name', (tester) async {
      final semantics = tester.ensureSemantics();
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final home = await _open(
        tester,
        size: const Size(320, 3000),
        textScale: 3,
        trueBlack: black,
        seed: (home, server) => server.missing = _seed(home, 2),
      );

      if (black) {
        expect(
          Theme.of(tester.element(find.byType(Scaffold).first))
              .colorScheme
              .surface,
          const Color(0xFF000000),
        );
      }
      expect(
        find.descendant(
          of: _card('Band 1 - Record 1'),
          matching: find.byType(StateBadge),
        ),
        findsOneWidget,
      );
      await expectAccessibleThroughout(tester, bothThemes: false, pages: 90);
      semantics.dispose();
      await _finish(tester, home);
    });
  }
}
