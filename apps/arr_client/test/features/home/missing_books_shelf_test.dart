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

Book _book(
  int id,
  DateTime? released, {
  String author = 'Mary Shelley',
  String? title,
  String? series,
  ItemState state = ItemState.missing,
  bool monitored = true,
  String? instanceId,
  List<MediaImage> images = const [],
}) => Book(
  ref: ItemRef(
    instanceId: instanceId ?? 'x',
    kind: MediaKind.book,
    remoteId: id,
  ),
  title: title ?? 'Book $id',
  sortTitle: title ?? 'Book $id',
  monitored: monitored,
  state: state,
  releaseDate: released,
  parentTitle: author,
  seriesTitle: series,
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
    names: const ['Books'],
    size: size,
    category: ModuleCategory.books,
    itemKind: MediaKind.book,
    offers: _offers,
  );
  final server = home.server('Books');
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
  await tester.tap(find.text('Books').first);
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

List<Book> _seed(HomeHarness home, int count, {bool art = true}) => [
  for (var i = 1; i <= count; i++)
    _book(
      i,
      DateTime(2026, 11, 25).subtract(Duration(days: i)),
      instanceId: home.ids['Books'],
      images: art ? _art('book$i') : const [],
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
      final one = _book(1, DateTime(2026, 11, 25));
      expect(missingShelf([one], now), [one]);
    });

    test('keeps the newest eight of nine, newest first', () {
      final nine = [
        for (var i = 1; i <= 9; i++) _book(i, DateTime(2026, 11, i)),
      ];
      expect(missingShelf(nine, now).map((b) => b.ref.remoteId), [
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

    test('leaves out queued, unreleased and unmonitored books', () {
      final shown = missingShelf([
        _book(1, DateTime(2026, 11, 20)),
        _book(2, DateTime(2026, 11, 21), state: ItemState.downloading),
        _book(3, DateTime(2026, 11, 22), monitored: false),
        _book(4, DateTime(2026, 12, 27), state: ItemState.unreleased),
        _book(5, DateTime(2026, 11, 23), state: ItemState.downloaded),
        _book(6, DateTime(2026, 11, 24), state: ItemState.needsAttention),
      ], now);
      expect(shown.map((b) => b.ref.remoteId), [1]);
    });

    test('puts a book without a release date after the dated ones', () {
      final shown = missingShelf([
        _book(1, null),
        _book(2, DateTime(2026, 11, 20)),
      ], now);
      expect(shown.map((b) => b.ref.remoteId), [2, 1]);
    });

    test('keeps the server order for the same release date', () {
      final same = DateTime(2026, 11, 20);
      final shown = missingShelf([
        _book(3, same),
        _book(1, same),
        _book(2, same),
      ], now);
      expect(shown.map((b) => b.ref.remoteId), [3, 1, 2]);
    });
  });

  testWidgets('shows the newest missing books in red with the word', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = [
          _book(
            1,
            DateTime(2026, 11, 25),
            instanceId: home.ids['Books'],
            series: 'Wayfarers #2',
          ),
          ..._seed(home, 3).skip(1),
        ];
        server.missingTotal = 12;
      },
    );

    expect(find.text('Missing'), findsWidgets);
    expect(find.text('12 missing'), findsOneWidget);
    expect(find.text('See all missing'), findsOneWidget);
    expect(find.text('Mary Shelley - Book 1'), findsOneWidget);
    expect(find.text('Wayfarers #2'), findsOneWidget);
    expect(find.text('Released 2026'), findsWidgets);
    expect(
      tester.getTopLeft(find.text('Mary Shelley - Book 1')).dx,
      lessThan(tester.getTopLeft(find.text('Mary Shelley - Book 2')).dx),
    );
    final first = _card('Mary Shelley - Book 1');
    expect(
      find.descendant(of: first, matching: find.byType(StateBadge)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: first, matching: find.text('Missing')),
      findsOneWidget,
    );
    expect(home.server('Books').missingReads, 1);
    await _finish(tester, home);
  });

  testWidgets('the cover is portrait, two to three', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 1, art: false),
    );

    final size = tester.getSize(
      find.descendant(
        of: _card('Mary Shelley - Book 1'),
        matching: find.byType(PosterThumbnail),
      ),
    );
    expect(size.height / size.width, closeTo(1.5, 0.001));
    await _finish(tester, home);
  });

  testWidgets('forty missing books build no more than eight cards', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = _seed(home, 40, art: false);
        server.missingTotal = 400;
      },
    );

    expect(find.text('400 missing'), findsOneWidget);
    expect(find.byType(DashboardCard, skipOffstage: false), findsNWidgets(8));
    expect(
      find.text('Mary Shelley - Book 9', skipOffstage: false),
      findsNothing,
    );
    expect(
      find.text('Mary Shelley - Book 8', skipOffstage: false),
      findsOneWidget,
    );
    await _finish(tester, home);
  });

  testWidgets('is not on the page with nothing missing', (tester) async {
    final home = await _open(tester);

    expect(find.text('See all missing'), findsNothing);
    expect(find.textContaining('missing'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('leaves out a book that is in the queue or not yet out', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = [
          _book(
            1,
            DateTime(2026, 11, 25),
            title: 'Queued',
            state: ItemState.downloading,
          ),
          _book(
            2,
            DateTime(2027, 3, 1),
            title: 'Future',
            state: ItemState.unreleased,
          ),
          _book(3, DateTime(2026, 11, 24), title: 'Gone'),
        ];
      },
    );

    expect(find.text('Mary Shelley - Queued'), findsNothing);
    expect(find.text('Mary Shelley - Future'), findsNothing);
    expect(find.text('Mary Shelley - Gone'), findsOneWidget);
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

  testWidgets('Search sends the book of its own card, once, and says so', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 3),
    );
    final server = home.server('Books');
    final writes = server.searches.length;

    final second = _searchOf('Mary Shelley - Book 2');
    await tester.ensureVisible(second);
    await tester.tap(second);
    await tester.pumpAndSettle();

    expect(server.searches.skip(writes), [
      [2],
    ]);
    expect(
      find.text('Books accepted a search for Mary Shelley - Book 2.'),
      findsOneWidget,
    );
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
    final server = home.server('Books');

    await tester.tap(_searchOf('Mary Shelley - Book 1'));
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
    final server = home.server('Books');
    final before = server.missingReads;

    server.missing = [
      _book(
        7,
        DateTime(2026, 11, 25, 22),
        title: 'Fresh',
        instanceId: home.ids['Books'],
      ),
    ];
    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await tester.pumpAndSettle();

    expect(server.missingReads, greaterThan(before));
    expect(find.text('Mary Shelley - Fresh'), findsOneWidget);
    expect(find.text('Mary Shelley - Book 1'), findsNothing);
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
    final server = home.server('Books');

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

  testWidgets('tapping a card opens its book', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 1),
    );

    await tester.tap(find.text('Mary Shelley - Book 1'));
    await tester.pumpAndSettle();

    expect(location(tester), isNot('/service/${home.ids['Books']}'));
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
      final server = home.server('Books');

      expect(find.text('See all missing'), findsNothing);
      expect(find.textContaining('Nothing missing'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.byType(DashboardCard), findsNothing);
      expect(find.text('Downloading now'), findsOneWidget);

      server.missingFailure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsNothing);
      expect(find.text('Mary Shelley - Book 1'), findsOneWidget);
      await _finish(tester, home);
    },
  );

  testWidgets('a slow read says nothing about missing books until it ends', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = _seed(home, 2);
        server.missingHeld = Completer<void>();
      },
    );
    final server = home.server('Books');

    expect(find.text('Downloading now'), findsOneWidget);
    expect(find.textContaining('Nothing missing'), findsNothing);
    expect(find.text('Mary Shelley - Book 1'), findsNothing);
    server.missingHeld!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Mary Shelley - Book 1'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('each card asks for its own cover', (tester) async {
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

    expect(asked('Mary Shelley - Book 1'), 'https://images.invalid/book1.jpg');
    expect(asked('Mary Shelley - Book 2'), 'https://images.invalid/book2.jpg');
    expect(spy.served, contains(Uri.parse('https://images.invalid/book1.jpg')));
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

    expect(find.text('Mary Shelley - Book 1'), findsOneWidget);
    expect(spy.served, isEmpty);
    expect(find.byType(Image), findsNothing);
    expect(
      find.descendant(
        of: _card('Mary Shelley - Book 1'),
        matching: find.byType(PosterThumbnail),
      ),
      findsOneWidget,
    );
    await _finish(tester, home);
  });

  for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
    testWidgets('fits 320 dp at ${(scale * 100).round()}% text and is spoken '
        'with author, book, year and state', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 3600),
        textScale: scale,
        seed: (home, server) {
          server.missing = [
            _book(
              1,
              DateTime(2026, 11, 25),
              author: 'A Very Long Authorname',
              title: 'A Very Long Book Title That Must Wrap',
              instanceId: home.ids['Books'],
            ),
          ];
          server.missingTotal = 1;
        },
      );

      expect(tester.takeException(), isNull);
      expectTextFits(find.textContaining('A Very Long Authorname'));
      expect(
        find.bySemanticsLabel(
          RegExp(
            r'^A Very Long Authorname - A Very Long Book Title That Must '
            r'Wrap, Released 2026, Missing$',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Search for A Very Long Authorname - A Very Long Book Title That '
          'Must Wrap',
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
        of: _card('Mary Shelley - Book 1'),
        matching: find.byType(StateBadge),
      ),
      findsOneWidget,
    );
    await expectAccessibleThroughout(tester, bothThemes: false, pages: 90);
    semantics.dispose();
    await _finish(tester, home);
  });
}
