library;

import 'dart:async';

import 'package:arr_client/features/home/dashboard/movie_attention_block.dart';
import 'package:arr_client/features/home/dashboard/music_rails_logic.dart';
import 'package:arr_client/features/home/service_details.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../activity/queue/support.dart' show entry;
import 'services_strip_test.dart' show location, noon, tapTile;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.history,
};

List<MediaImage> _cover(String name) => [
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

void _seed(HomeHarness home) {
  home
    ..imported(
      'Music',
      'Air - Moon Safari',
      DateTime(2026, 11, 26, 8),
      images: _cover('moon'),
    )
    ..imported(
      'Music',
      'Sebastien Tellier - Sexuality',
      DateTime(2026, 11, 20, 8),
      id: 2,
      images: _cover('sexuality'),
    )
    ..imported(
      'Music',
      'Old Band - Old Album',
      DateTime(2026, 11, 16, 12),
      id: 3,
    )
    ..premiere(
      'Music',
      'Daft Punk - Discovery',
      DateTime(2026, 11, 28),
      kind: CalendarDateKind.releaseDate,
      state: ItemState.unreleased,
      images: _cover('discovery'),
    )
    ..premiere(
      'Music',
      'Boards of Canada - Geogaddi',
      DateTime(2026, 12, 8),
      id: 2,
      kind: CalendarDateKind.releaseDate,
      state: ItemState.unreleased,
    )
    ..premiere(
      'Music',
      'Far Band - Far Album',
      DateTime(2026, 12, 20),
      id: 3,
      kind: CalendarDateKind.releaseDate,
      state: ItemState.unreleased,
    );
  home.server('Music').queue.items = [
    entry(
      1,
      'Blocked.Album.FLAC',
      status: QueueStatus.completed,
      trackedState: TrackedState.importBlocked,
      severity: QueueSeverity.warning,
    ),
  ];
}

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  Completer<void>? hold,
  ServiceFailure? failure,
  void Function(HomeHarness home)? seed,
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
  (seed ?? _seed)(home);
  home.server('Music')
    ..held = hold
    ..failure = failure;
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    overrides: [?spy?.override],
  );
  await tapTile(tester, 'Music');
  if (hold == null) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 100));
  await openServiceDetails(tester);
  return home;
}

Finder _soonCard(String title) => find
    .ancestor(
      of: find.descendant(
        of: find.byType(ServiceDetails),
        matching: find.text(title, skipOffstage: false),
      ),
      matching: pageCards(),
    )
    .first;

Finder _card(String title) => find
    .ancestor(of: find.text(title, skipOffstage: false), matching: pageCards())
    .first;

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

Finder _scrollable() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

void main() {
  group('logic', () {
    final today = DateTime(2026, 11, 26);

    CalendarEvent event(int id, DateTime date) => CalendarEvent(
      itemRef: ItemRef(instanceId: 'm', kind: MediaKind.album, remoteId: id),
      title: 'Album $id',
      date: date,
      dateKind: CalendarDateKind.releaseDate,
      state: ItemState.unreleased,
    );

    test('coming soon keeps the next 14 days, soonest first', () {
      final shown = comingSoon([
        event(1, DateTime(2026, 12, 9)),
        event(2, DateTime(2026, 11, 26)),
        event(3, DateTime(2026, 12, 10)),
        event(4, DateTime(2026, 11, 25)),
        event(5, DateTime(2026, 11, 30)),
      ], today);

      expect(shown.map((e) => e.title), ['Album 2', 'Album 5', 'Album 1']);
    });

    test('new albums keep the last 7 days, newest first', () {
      ImportedItem item(String title, DateTime at) =>
          ImportedItem(title: title, importedAt: at);
      final now = DateTime(2026, 11, 26, 12);

      final shown = newAlbums([
        item('ten days', DateTime(2026, 11, 16, 12)),
        item('old', DateTime(2026, 11, 19, 11)),
        item('edge', DateTime(2026, 11, 19, 12)),
        item('new', DateTime(2026, 11, 26, 8)),
      ], now);

      expect(shown.map((i) => i.title), ['new', 'edge']);
    });

    test('caps each rail at 20', () {
      final shown = comingSoon([
        for (var i = 0; i < 30; i++) event(i, DateTime(2026, 11, 27)),
      ], today);

      expect(shown, hasLength(musicRailLimit));
    });
  });

  testWidgets('leads with new albums, then coming soon, and no Needs '
      'attention', (tester) async {
    final home = await _open(tester);

    expect(location(tester), '/service/${home.ids['Music']}');
    final headings = [
      for (final heading in ['Recently added', 'Coming soon', 'This week'])
        tester.getTopLeft(find.text(heading).first).dy,
    ];
    expect(headings, [...headings]..sort());
    expect(
      tester.getTopLeft(find.text('Recently added').first).dy,
      lessThan(tester.getTopLeft(find.text('Your music')).dy),
    );
    expect(find.byType(MovieAttentionBlock, skipOffstage: false), findsNothing);
    expect(find.text('Blocked.Album.FLAC', skipOffstage: false), findsNothing);
    expect(find.text('Air - Moon Safari'), findsWidgets);
    expect(find.text('Sebastien Tellier - Sexuality'), findsWidgets);
    expect(find.text('Old Band - Old Album'), findsNothing);
    expect(find.text('Daft Punk - Discovery'), findsWidgets);
    expect(find.text('Boards of Canada - Geogaddi'), findsWidgets);
    expect(find.text('Far Band - Far Album'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('shows square covers 104 dp wide with the state in words', (
    tester,
  ) async {
    final home = await _open(tester, size: const Size(320, 3600));

    final card = _card('Air - Moon Safari');
    expect(tester.getSize(card).width, 104);
    final cover = tester.getSize(
      find.descendant(of: card, matching: find.byType(ArtworkPoster)),
    );
    expect(cover.width, cover.height);
    expect(cover.width, 104);
    expect(
      find.descendant(of: card, matching: find.text('Downloaded')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.byIcon(Icons.check_circle)),
      findsOneWidget,
    );
    final soon = _soonCard('Daft Punk - Discovery');
    expect(
      find.descendant(of: soon, matching: find.text('Unreleased')),
      findsOneWidget,
    );
    await _finish(tester, home);
  });

  testWidgets('shows covers 128 dp wide from 600 dp', (tester) async {
    final home = await _open(tester, size: const Size(700, 3600));

    expect(tester.getSize(_card('Air - Moon Safari')).width, 128);
    await _finish(tester, home);
  });

  testWidgets('says the day of each coming album', (tester) async {
    final home = await _open(tester);

    final soon = _soonCard('Daft Punk - Discovery');
    expect(
      find.descendant(of: soon, matching: find.textContaining('Sat')),
      findsOneWidget,
    );
    await _finish(tester, home);
  });

  testWidgets('a card opens the album', (tester) async {
    final home = await _open(tester);

    await tester.tap(_card('Air - Moon Safari'));
    await tester.pumpAndSettle();

    expect(location(tester), '/instances/${home.ids['Music']}/item');
    await _finish(tester, home);
  });

  testWidgets('See all of Recently added opens the library, of Coming soon '
      'the calendar', (tester) async {
    final home = await _open(tester);

    Finder seeAllOf(String heading) => find.descendant(
      of: find
          .ancestor(of: find.text(heading), matching: find.byType(PosterRail))
          .first,
      matching: find.widgetWithText(TextButton, 'See all'),
    );
    expect(
      tester.getSize(seeAllOf('Recently added')).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(seeAllOf('Coming soon')).height,
      greaterThanOrEqualTo(48),
    );
    await tester.ensureVisible(seeAllOf('Coming soon'));
    await tester.pumpAndSettle();
    await tester.tap(seeAllOf('Coming soon'));
    await tester.pumpAndSettle();

    expect(location(tester), '/calendar');
    await _finish(tester, home);
  });

  testWidgets('reads each card as title, state, day and place', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(tester);

    expect(
      find.bySemanticsLabel(
        RegExp(r'^Air - Moon Safari, Downloaded, .*1 of 2$'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Recently added, 2 titles$')),
      findsOneWidget,
    );
    semantics.dispose();
    await _finish(tester, home);
  });

  testWidgets('leaves out a rail with nothing in it', (tester) async {
    final home = await _open(tester, seed: (home) {});

    expect(find.text('Recently added'), findsNothing);
    expect(find.text('Coming soon'), findsNothing);
    expect(find.byType(PosterCard, skipOffstage: false), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('builds only the covers near the screen', (tester) async {
    final home = await _open(
      tester,
      seed: (home) {
        for (var id = 1; id <= 40; id++) {
          home
            ..imported(
              'Music',
              'Artist - Album $id',
              DateTime(2026, 11, 24, 18).subtract(Duration(hours: id)),
              id: id,
            )
            ..premiere(
              'Music',
              'Band - Next $id',
              DateTime(2026, 11, 27),
              id: 100 + id,
              kind: CalendarDateKind.releaseDate,
              state: ItemState.unreleased,
            );
        }
      },
    );

    final built = tester.widgetList(pageCards()).length;
    expect(built, greaterThan(0));
    expect(built, lessThan(20));
    expect(find.text('Artist - Album 20', skipOffstage: false), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('asks the artwork loader for each shown cover', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy);

    expect(spy.served, contains(Uri.parse('https://images.invalid/moon.jpg')));
    await _finish(tester, home);
  });

  testWidgets('with artwork off a typographic tile shows and nothing is '
      'requested', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy, artwork: false);

    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    expect(
      find.descendant(
        of: _card('Air - Moon Safari'),
        matching: find.byType(ArtworkPlaceholder),
      ),
      findsOneWidget,
    );
    expect(find.text('Air - Moon Safari'), findsWidgets);
    await _finish(tester, home);
  });

  testWidgets('old data keeps the rail with a quiet Read at stamp and Retry', (
    tester,
  ) async {
    final home = await _open(tester);
    expect(find.textContaining('Read at'), findsNothing);

    home.server('Music').failure = const Unreachable();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.text('Air - Moon Safari'), findsWidgets);
    expect(find.textContaining('Read at'), findsWidgets);
    expect(find.widgetWithText(TextButton, 'Retry'), findsWidgets);
    await _finish(tester, home);
  });

  testWidgets('a read that failed says so in words, with Retry, and no '
      'covers', (tester) async {
    final home = await _open(tester, failure: const Unreachable());

    expect(find.byType(PosterCard, skipOffstage: false), findsNothing);
    expect(find.widgetWithText(TextButton, 'Retry'), findsWidgets);
    expect(find.text('Air - Moon Safari'), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('a read still under way says it is loading and shows no '
      'covers', (tester) async {
    final semantics = tester.ensureSemantics();
    final hold = Completer<void>();
    final home = await _open(tester, hold: hold);

    expect(find.byType(PosterCard, skipOffstage: false), findsNothing);
    expect(find.bySemanticsLabel('Loading from Music'), findsWidgets);
    hold.complete();
    await tester.pumpAndSettle();
    expect(find.text('Air - Moon Safari'), findsWidgets);
    semantics.dispose();
    await _finish(tester, home);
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
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 3600),
        trueBlack: black,
        seed: (home) {
          _seed(home);
          home.imported(
            'Music',
            'A Very Long Band Name That Must Wrap - An Equally Long Title',
            DateTime(2026, 11, 26, 9),
            id: 9,
          );
        },
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(
          find.textContaining('A Very Long Band', skipOffstage: false),
        );
        expectTextFits(find.text('Recently added'));
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await _finish(tester, home);
    });
  }
}
