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
import 'services_strip_test.dart' show location, noon, tapTile;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.command,
  CapabilityKind.library,
};

Episode _episode(
  int id,
  DateTime? aired, {
  String series = 'Slow Horses',
  int season = 6,
  int number = 2,
  ItemState state = ItemState.missing,
  bool monitored = true,
  String? instanceId,
  List<MediaImage> images = const [],
}) => Episode(
  ref: ItemRef(
    instanceId: instanceId ?? 'x',
    kind: MediaKind.episode,
    remoteId: id,
  ),
  title: 'Episode $id',
  sortTitle: 'Episode $id',
  monitored: monitored,
  state: state,
  seasonNumber: season,
  episodeNumber: number,
  hasFile: false,
  airDateUtc: aired?.toUtc(),
  parentTitle: series,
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
    names: const ['Shows'],
    size: size,
    category: ModuleCategory.series,
    offers: _offers,
  );
  final server = home.server('Shows');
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
  await tapTile(tester, 'Shows');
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

List<Episode> _seed(
  HomeHarness home,
  int count, {
  int from = 1,
  bool art = true,
}) => [
  for (var i = 0; i < count; i++)
    _episode(
      from + i,
      DateTime(2026, 11, 25 - i, 20),
      series: 'Show ${from + i}',
      instanceId: home.ids['Shows'],
      images: art ? _art('show${from + i}') : const [],
    ),
];

Finder _card(String series) =>
    find.ancestor(of: find.text(series), matching: find.byType(DashboardCard));

Finder get _search => find.widgetWithText(FilledButton, 'Search');

Finder _searchOf(String series) => find.descendant(
  of: find.ancestor(of: _card(series), matching: find.byType(Column)).first,
  matching: _search,
);

void main() {
  group('the shelf logic', () {
    final now = DateTime(2026, 11, 26, 12);

    test('is empty with nothing missing', () {
      expect(missingShelf(const [], now), isEmpty);
    });

    test('keeps one', () {
      final one = _episode(1, DateTime(2026, 11, 25));
      expect(missingShelf([one], now), [one]);
    });

    test('keeps the newest eight of nine, newest first', () {
      final nine = [
        for (var i = 1; i <= 9; i++) _episode(i, DateTime(2026, 11, i)),
      ];
      final shown = missingShelf(nine, now);
      expect(shown.map((e) => e.ref.remoteId), [9, 8, 7, 6, 5, 4, 3, 2]);
    });

    test('leaves out queued, unmonitored, unaired and undated episodes', () {
      final shown = missingShelf([
        _episode(1, DateTime(2026, 11, 20)),
        _episode(2, DateTime(2026, 11, 21), state: ItemState.downloading),
        _episode(3, DateTime(2026, 11, 22), monitored: false),
        _episode(4, DateTime(2026, 11, 27)),
        _episode(5, null),
      ], now);
      expect(shown.map((e) => e.ref.remoteId), [1]);
    });

    test('keeps the server order for the same air date', () {
      final same = DateTime(2026, 11, 20);
      final shown = missingShelf([
        _episode(3, same),
        _episode(1, same),
        _episode(2, same),
      ], now);
      expect(shown.map((e) => e.ref.remoteId), [3, 1, 2]);
    });
  });

  testWidgets('shows the newest missing episodes in red with the word', (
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
    expect(find.text('12 missing'), findsOneWidget);
    expect(find.text('See all missing'), findsOneWidget);
    expect(find.text('Show 1'), findsOneWidget);
    expect(find.text('S06E02'), findsWidgets);
    expect(find.text('Aired Yesterday'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Show 1')).dx,
      lessThan(tester.getTopLeft(find.text('Show 2')).dx),
    );
    final first = _card('Show 1');
    expect(
      find.descendant(of: first, matching: find.byType(StateBadge)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: first, matching: find.text('Missing')),
      findsOneWidget,
    );
    expect(home.server('Shows').missingReads, 1);
    await _finish(tester, home);
  });

  testWidgets('shows no more than eight cards', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = _seed(home, 9, art: false);
        server.missingTotal = 40;
      },
    );

    expect(find.text('40 missing'), findsOneWidget);
    expect(find.byType(DashboardCard, skipOffstage: false), findsNWidgets(8));
    expect(find.text('Show 9', skipOffstage: false), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('is not on the page with nothing missing', (tester) async {
    final home = await _open(tester);

    expect(find.text('See all missing'), findsNothing);
    expect(find.text('See all missing'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('leaves out an episode that is in the queue', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = [
          _episode(
            1,
            DateTime(2026, 11, 25),
            series: 'Queued Show',
            state: ItemState.downloading,
          ),
          _episode(2, DateTime(2026, 11, 24), series: 'Gone Show'),
        ];
      },
    );

    expect(find.text('Queued Show'), findsNothing);
    expect(find.text('Gone Show'), findsOneWidget);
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

  testWidgets('Search sends the episode of its own card, once, and says so', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 3),
    );
    final server = home.server('Shows');

    final second = _searchOf('Show 2');
    await tester.ensureVisible(second);
    await tester.tap(second);
    await tester.pumpAndSettle();

    expect(server.searches, [
      [2],
    ]);
    expect(
      find.text('Shows accepted a search for Show 2 S06E02.'),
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
    final server = home.server('Shows');

    await tester.tap(_searchOf('Show 1'));
    await tester.pumpAndSettle();

    expect(server.searches, [
      [1],
    ]);
    expect(find.textContaining('accepted a search'), findsNothing);
    expect(find.textContaining('Shows: '), findsOneWidget);
    expect(find.text('Search'), findsWidgets);
    await _finish(tester, home);
  });

  testWidgets('pulling the page down reads the shelf again', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 2),
    );
    final server = home.server('Shows');
    final before = server.missingReads;

    server.missing = [
      _episode(
        7,
        DateTime(2026, 11, 25, 22),
        series: 'Fresh Show',
        instanceId: home.ids['Shows'],
      ),
    ];
    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await tester.pumpAndSettle();

    expect(server.missingReads, greaterThan(before));
    expect(find.text('Fresh Show'), findsOneWidget);
    expect(find.text('Show 1'), findsNothing);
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
    final server = home.server('Shows');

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

  testWidgets('tapping a card opens its episode', (tester) async {
    final home = await _open(
      tester,
      seed: (home, server) => server.missing = _seed(home, 1),
    );

    await tester.tap(find.text('Show 1'));
    await tester.pumpAndSettle();

    expect(location(tester), isNot('/service/${home.ids['Shows']}'));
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
    final server = home.server('Shows');

    expect(find.text('See all missing'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(DashboardCard), findsNothing);
    expect(find.text('Downloading now'), findsOneWidget);

    server.missingFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsNothing);
    expect(find.text('Show 1'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('a slow read does not hold back the rest of the page', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home, server) {
        server.missing = _seed(home, 2);
        server.missingHeld = Completer<void>();
      },
    );
    final server = home.server('Shows');

    expect(find.text('Downloading now'), findsOneWidget);
    expect(find.text('Show 1'), findsNothing);
    server.missingHeld!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Show 1'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('each card asks for its own episode artwork', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(
      tester,
      spy: spy,
      seed: (home, server) => server.missing = _seed(home, 2),
    );

    String asked(String series) {
      final thumbnail = tester.widget<EpisodeThumbnail>(
        find.descendant(
          of: _card(series),
          matching: find.byType(EpisodeThumbnail),
        ),
      );
      return thumbnail.images.map((image) => '${image.remoteUrl}').join(' ');
    }

    expect(asked('Show 1'), 'https://images.invalid/show1.jpg');
    expect(asked('Show 2'), 'https://images.invalid/show2.jpg');
    expect(spy.served, contains(Uri.parse('https://images.invalid/show1.jpg')));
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

    expect(find.text('Show 1'), findsOneWidget);
    expect(spy.served, isEmpty);
    expect(find.byType(Image), findsNothing);
    expect(
      find.descendant(
        of: _card('Show 1'),
        matching: find.byType(EpisodeThumbnail),
      ),
      findsOneWidget,
    );
    await _finish(tester, home);
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets('fits 320 dp at ${(scale * 100).round()}% text and is spoken '
        'with series, episode, age and state', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 9000),
        textScale: scale,
        seed: (home, server) {
          server.missing = [
            _episode(
              1,
              DateTime(2026, 11, 25, 20),
              series: 'A Very Long Series Title That Must Wrap',
              instanceId: home.ids['Shows'],
            ),
          ];
          server.missingTotal = 1;
        },
      );

      expect(tester.takeException(), isNull);
      expectTextFits(find.textContaining('A Very Long Series'));
      expect(
        find.bySemanticsLabel(
          RegExp(
            r'^A Very Long Series Title That Must Wrap, S06E02, '
            r'Aired Wednesday, November 25, 2026.*, Missing$',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Search for A Very Long Series Title That Must Wrap S06E02',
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
      size: const Size(320, 9000),
      textScale: 3,
      trueBlack: true,
      seed: (home, server) => server.missing = _seed(home, 2),
    );

    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).colorScheme.surface,
      const Color(0xFF000000),
    );
    expect(
      find.descendant(of: _card('Show 1'), matching: find.byType(StateBadge)),
      findsOneWidget,
    );
    await expectAccessibleThroughout(tester, bothThemes: false, pages: 90);
    semantics.dispose();
    await _finish(tester, home);
  });
}
