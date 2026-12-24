library;

import 'dart:async';

import 'package:arr_client/features/home/dashboard/movie_attention_block.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../text_fits.dart';
import '../activity/queue/support.dart' show entry;
import 'service_tiles_test.dart' show location, noon, tapTile;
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

const _long = 'Long Named Band - Big Album Title Here';

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  double textScale = 1,
  bool trueBlack = false,
  bool settled = true,
  Completer<void>? hold,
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
  seed?.call(home);
  await home.pump(
    tester,
    overview: false,
    textScale: textScale,
    trueBlack: trueBlack,
  );
  home.server('Music').held = hold;
  await tapTile(tester, 'Music');
  if (settled) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }
  return home;
}

Finder _section(String heading) =>
    find.ancestor(of: find.text(heading), matching: find.byType(Column)).first;

void _expectCount(String heading, String word, String count) => expect(
  find.descendant(
    of: find.descendant(
      of: _section(heading),
      matching: find.widgetWithText(MergeSemantics, word),
    ),
    matching: find.text(count),
  ),
  findsOneWidget,
  reason: '$heading $word',
);

void _seed(HomeHarness home) {
  home
    ..premiere(
      'Music',
      'Daft Punk - Discovery',
      DateTime(2026, 11, 28),
      kind: CalendarDateKind.releaseDate,
      state: ItemState.unreleased,
    )
    ..premiere(
      'Music',
      'Boards of Canada - Geogaddi',
      DateTime(2026, 11, 25),
      id: 2,
      kind: CalendarDateKind.releaseDate,
    )
    ..premiere(
      'Music',
      'Old Band - Old Album',
      DateTime(2026, 11, 1),
      id: 3,
      kind: CalendarDateKind.releaseDate,
    )
    ..imported('Music', 'Air - Moon Safari', DateTime(2026, 11, 26, 8))
    ..artist(
      'Music',
      'Daft Punk',
      state: ItemState.downloaded,
      albums: 3,
      files: 30,
      tracks: 30,
      size: 2 * 1024 * 1024 * 1024,
    )
    ..artist(
      'Music',
      'Air',
      id: 2,
      state: ItemState.partial,
      albums: 2,
      files: 10,
      tracks: 20,
    )
    ..artist(
      'Music',
      'Boards of Canada',
      id: 3,
      state: ItemState.downloading,
      albums: 1,
      tracks: 12,
    )
    ..artist(
      'Music',
      'Unwatched',
      id: 4,
      state: ItemState.unmonitored,
      monitored: false,
      albums: 1,
      tracks: 4,
    );
  home.server('Music').queue.items = [
    entry(
      1,
      'Download.One',
      album: const QueueAlbum(title: 'Geogaddi', artist: 'Boards of Canada'),
    ),
    entry(
      2,
      'Blocked.Album.FLAC',
      status: QueueStatus.completed,
      trackedState: TrackedState.importBlocked,
      severity: QueueSeverity.warning,
    ),
  ];
}

void main() {
  testWidgets('a Lidarr page has the blocks of the movie page for music', (
    tester,
  ) async {
    final home = await _open(tester, seed: _seed);

    expect(location(tester), '/service/${home.ids['Music']}');
    for (final heading in [
      'New for you',
      'Coming soon',
      'Downloading now',
      'This week',
      'Your music',
    ]) {
      expect(find.text(heading), findsWidgets, reason: heading);
    }
    expect(find.byType(MovieAttentionBlock), findsNothing);
    final top = [
      for (final heading in ['New for you', 'Coming soon', 'Downloading now'])
        tester.getTopLeft(find.text(heading)).dy,
    ];
    expect(top, [...top]..sort());
    expect(find.textContaining('movie', findRichText: true), findsNothing);
    expect(find.textContaining('episode'), findsNothing);
    expect(find.text('Daft Punk - Discovery'), findsWidgets);
    expect(find.text('Old Band - Old Album'), findsNothing);
    expect(find.text('Air - Moon Safari'), findsWidgets);
    expect(find.text('Missing albums'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('shows the shortcuts and the Statistics one', (tester) async {
    final home = await _open(tester, seed: _seed);

    for (final label in [
      'Library',
      'Calendar',
      'History',
      'Search and add',
      'Statistics',
    ]) {
      final shortcut = find.widgetWithText(ListTile, label);
      await tester.scrollUntilVisible(
        shortcut,
        200,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(shortcut, findsOneWidget, reason: label);
    }
    await home.stop(tester);
  });

  testWidgets('the Statistics shortcut opens the music statistics', (
    tester,
  ) async {
    final home = await _open(tester, seed: _seed);
    final shortcut = find.widgetWithText(ListTile, 'Statistics');
    await tester.scrollUntilVisible(
      shortcut,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(shortcut);
    await tester.pumpAndSettle();

    expect(location(tester), '/services/${home.ids['Music']}/statistics');
    expect(
      find.text('There are no artists in this library yet.'),
      findsNothing,
    );
    expect(find.text('Tracks on disk and missing'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('leaves the stuck download off the page', (tester) async {
    final home = await _open(tester, seed: _seed);

    expect(find.text('Blocked.Album.FLAC', skipOffstage: false), findsNothing);
    expect(find.byType(MovieAttentionBlock, skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('shows the album being downloaded with its progress', (
    tester,
  ) async {
    final home = await _open(tester, seed: _seed);

    expect(find.text('Boards of Canada - Geogaddi'), findsWidgets);
    expect(find.byType(LinearProgressIndicator), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('counts the music with a word beside each number', (
    tester,
  ) async {
    final home = await _open(tester, seed: _seed);

    _expectCount('Your music', 'Artists', '4');
    _expectCount('Your music', 'Monitored', '3');
    _expectCount('Your music', 'Albums', '7');
    _expectCount('Your music', 'Tracks on disk', '40');
    _expectCount('Your music', 'Missing tracks', '26');
    _expectCount('Your music', 'Downloading', '1');
    expect(find.text('2.0 GiB in all'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('leaves out the rails that have nothing, with no empty note', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(find.text('New for you'), findsNothing);
    expect(find.text('Coming soon'), findsNothing);
    expect(find.text('Downloading now'), findsNothing);
    expect(find.textContaining('Nothing coming up'), findsNothing);
    expect(find.textContaining('Nothing new'), findsNothing);
    expect(find.text('Nothing is in the queue.'), findsNothing);
    expect(find.text('No release has come out this week yet.'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('the week says nothing about cinemas for albums', (tester) async {
    final home = await _open(tester, seed: _seed);

    expect(find.textContaining('In cinemas'), findsNothing);
    expect(find.textContaining('Downloaded'), findsWidgets);
    await home.stop(tester);
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('is accessible at 320dp and 200% text, $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 568),
        textScale: 2,
        trueBlack: black,
        seed: (home) {
          _seed(home);
          home.premiere(
            'Music',
            _long,
            DateTime(2026, 11, 27),
            id: 9,
            kind: CalendarDateKind.releaseDate,
            state: ItemState.unreleased,
          );
        },
      );

      expect(tester.takeException(), isNull);
      expectTextFits(
        find.textContaining('Long Named Band', skipOffstage: false),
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
