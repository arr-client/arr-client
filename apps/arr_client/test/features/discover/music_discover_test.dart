library;

import 'dart:async';

import 'package:arr_client/features/discover/music_discover_data.dart';
import 'package:arr_client/features/discover/music_discover_parts.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../home/services_strip_test.dart' show location;
import '../home/support.dart';
import 'music_support.dart';

List<MediaImage> _cover(String name) => [
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

void _seed(MusicOpened opened) {
  final id = opened.id;
  opened.library.items = [
    singer(id, 1, 'Air', genres: ['Electronic', 'Pop']),
    singer(id, 2, 'Boards of Canada', genres: ['electronic', 'Ambient']),
    singer(id, 3, 'Daft Punk', genres: ['Electronic']),
    singer(id, 4, 'No Genre Band'),
    singer(id, 5, 'Rested Rock', genres: ['Rock'], monitored: false),
  ];
  opened.library.albums = [
    record(
      id,
      11,
      'Talkie Walkie',
      artistId: 1,
      artist: 'Air',
      released: DateTime.utc(2004, 1, 27),
      images: _cover('talkie'),
    ),
    record(
      id,
      12,
      'Tomorrow Harvest',
      artistId: 2,
      artist: 'Boards of Canada',
      released: DateTime.utc(2013, 6, 5),
    ),
    record(
      id,
      13,
      'Random Access Memories',
      artistId: 3,
      artist: 'Daft Punk',
      released: DateTime.utc(2013, 5, 17),
    ),
    record(
      id,
      14,
      'Rest Album',
      artistId: 5,
      artist: 'Rested Rock',
      released: DateTime.utc(2020, 3, 3),
    ),
  ];
}

Finder _card(String title) => find
    .ancestor(of: find.text(title, skipOffstage: false), matching: pageCards())
    .first;

Finder get _chips => find.byType(MusicGenreChip);

Finder _chip(String name) =>
    find.descendant(of: _chips, matching: find.text(name));

Finder _scrollable() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

void main() {
  group('logic', () {
    final owner = ItemRef(instanceId: 'm', kind: MediaKind.artist, remoteId: 1);

    test('genres merge spelling, count artists once and order by count', () {
      final genres = genresOf([
        singer('m', 1, 'A', genres: ['Rock', 'rock ', 'Pop']),
        singer('m', 2, 'B', genres: ['ROCK']),
        singer('m', 3, 'C', genres: ['  ', 'Jazz']),
        singer('m', 4, 'D'),
      ]);

      expect(genres, [
        (name: 'Rock', count: 2),
        (name: 'Jazz', count: 1),
        (name: 'Pop', count: 1),
      ]);
    });

    test('an artist of a genre is found whatever the case, by name', () {
      final artists = artistsOfGenre([
        singer('m', 1, 'Zed', genres: ['Rock']),
        singer('m', 2, 'Abe', genres: ['rock']),
        singer('m', 3, 'Mid', genres: ['Pop']),
      ], 'ROCK');

      expect(artists.map((artist) => artist.title), ['Abe', 'Zed']);
    });

    test('more albums keep unmonitored albums of followed artists, newest '
        'first, undated last', () {
      final artists = [
        singer('m', 1, 'Followed'),
        singer('m', 2, 'Rested', monitored: false),
      ];
      final albums = [
        record(
          'm',
          1,
          'Old',
          artistId: 1,
          artist: 'Followed',
          released: DateTime.utc(2001),
        ),
        record(
          'm',
          2,
          'New',
          artistId: 1,
          artist: 'Followed',
          released: DateTime.utc(2024),
        ),
        record('m', 3, 'Undated', artistId: 1, artist: 'Followed'),
        record(
          'm',
          4,
          'Watched',
          artistId: 1,
          artist: 'Followed',
          released: DateTime.utc(2025),
          monitored: true,
        ),
        record(
          'm',
          5,
          'Rested',
          artistId: 2,
          artist: 'Rested',
          released: DateTime.utc(2025),
        ),
        record(
          'm',
          6,
          'Stranger',
          artistId: 9,
          artist: 'Unknown',
          released: DateTime.utc(2025),
        ),
      ];

      final more = moreFromFollowed(albums, artists);

      expect(more.shown.map((album) => album.title), ['New', 'Old', 'Undated']);
      expect(more.total, 3);
      expect(owner.remoteId, 1);
    });

    test('more albums say how many there are beyond the shown', () {
      final artists = [singer('m', 1, 'Followed')];
      final albums = [
        for (var i = 0; i < 30; i++)
          record(
            'm',
            i,
            'Album $i',
            artistId: 1,
            artist: 'Followed',
            released: DateTime.utc(2000 + i),
          ),
      ];

      final more = moreFromFollowed(albums, artists);

      expect(more.shown, hasLength(moreAlbumLimit));
      expect(more.total, 30);
      expect(more.shown.first.title, 'Album 29');
    });
  });

  testWidgets('opens from the Lidarr page and offers search, genres and '
      'albums of followed artists', (tester) async {
    final opened = await openMusicDiscover(tester, seed: _seed);

    expect(location(tester), '/service/${opened.id}/discover');
    expect(find.text('Discover music'), findsWidgets);
    expect(find.text('Search for an artist to add'), findsOneWidget);
    expect(find.text('By genre'), findsOneWidget);
    expect(find.text('More from artists you follow'), findsOneWidget);
    expect(_chip('Electronic'), findsOneWidget);
    expect(_chip('Ambient'), findsOneWidget);
    expect(_chip('Pop'), findsOneWidget);
    expect(_chip('Rock'), findsOneWidget);
    expect(find.textContaining('No Genre'), findsNothing);
    await finishMusic(tester, opened);
  });

  testWidgets('the albums of followed artists are newest first and leave out '
      'artists you rested', (tester) async {
    final opened = await openMusicDiscover(tester, seed: _seed);

    final titles = [
      for (final title in [
        'Boards of Canada - Tomorrow Harvest',
        'Daft Punk - Random Access Memories',
        'Air - Talkie Walkie',
      ])
        tester.getTopLeft(_card(title)).dx,
    ];
    expect(titles, [...titles]..sort());
    expect(find.textContaining('Rest Album'), findsNothing);
    expect(find.text('Not monitored'), findsWidgets);
    await finishMusic(tester, opened);
  });

  testWidgets('a genre chip says its count and opens that genre\'s artists '
      'marked In library', (tester) async {
    final semantics = tester.ensureSemantics();
    final opened = await openMusicDiscover(tester, seed: _seed);

    expect(find.bySemanticsLabel('Electronic, 3 artists'), findsOneWidget);
    expect(find.bySemanticsLabel('Ambient, 1 artist'), findsOneWidget);
    await tester.tap(_chip('Electronic'));
    await tester.pumpAndSettle();

    expect(location(tester), '/service/${opened.id}/discover/genre');
    expect(find.text('3 artists in your library'), findsOneWidget);
    expect(find.text('Air'), findsWidgets);
    expect(find.text('Boards of Canada'), findsWidgets);
    expect(find.text('Daft Punk'), findsWidgets);
    expect(find.text('No Genre Band'), findsNothing);
    final card = _card('Air');
    expect(
      find.descendant(of: card, matching: find.text('In library')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card,
        matching: find.byIcon(Icons.check_circle_outline),
      ),
      findsOneWidget,
    );
    semantics.dispose();
    await finishMusic(tester, opened);
  });

  testWidgets('a genre card opens the artist', (tester) async {
    final opened = await openMusicDiscover(tester, seed: _seed);

    await tester.tap(_chip('Ambient'));
    await tester.pumpAndSettle();
    await tester.tap(_card('Boards of Canada'));
    await tester.pumpAndSettle();

    expect(location(tester), '/instances/${opened.id}/item');
    await finishMusic(tester, opened);
  });

  testWidgets('the search field opens the search that adds an artist', (
    tester,
  ) async {
    final opened = await openMusicDiscover(tester, seed: _seed);

    final field = find.text('Search for an artist to add');
    expect(
      tester
          .getSize(
            find.ancestor(of: field, matching: find.byType(InkWell)).first,
          )
          .height,
      greaterThanOrEqualTo(48),
    );
    await tester.tap(field);
    await tester.pumpAndSettle();

    expect(location(tester), '/search');
    await finishMusic(tester, opened);
  });

  testWidgets('one tap monitors an album, says so and takes it off the rail', (
    tester,
  ) async {
    final opened = await openMusicDiscover(tester, seed: _seed);

    await tester.tap(find.widgetWithText(FilledButton, 'Monitor').first);
    await tester.pumpAndSettle();

    expect(opened.library.monitoredIds, [12]);
    expect(find.text('Monitoring Tomorrow Harvest'), findsOneWidget);
    expect(find.textContaining('Tomorrow Harvest'), findsOneWidget);
    expect(find.text('Boards of Canada - Tomorrow Harvest'), findsNothing);
    await tester.pump(const Duration(seconds: 11));
    await finishMusic(tester, opened);
  });

  testWidgets('a monitor that fails says why, keeps the album and the button', (
    tester,
  ) async {
    final opened = await openMusicDiscover(tester, seed: _seed);
    opened.library.monitorFailure = const Unreachable();

    await tester.tap(find.widgetWithText(FilledButton, 'Monitor').first);
    await tester.pumpAndSettle();

    expect(opened.library.monitoredIds, isEmpty);
    expect(
      find.textContaining('Could not monitor Tomorrow Harvest.'),
      findsOneWidget,
    );
    expect(find.text('Boards of Canada - Tomorrow Harvest'), findsWidgets);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Monitor').first,
          )
          .onPressed,
      isNotNull,
    );
    await tester.pump(const Duration(seconds: 11));
    await finishMusic(tester, opened);
  });

  testWidgets('the Monitor button is off while it works and 48 dp tall', (
    tester,
  ) async {
    final gate = Completer<void>();
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.monitorGate = gate;
      },
    );

    final button = find.widgetWithText(FilledButton, 'Monitor').first;
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    await tester.tap(button);
    await tester.pump();

    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    gate.complete();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 11));
    await finishMusic(tester, opened);
  });

  testWidgets('leaves out genres and albums when there are none', (
    tester,
  ) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) =>
          opened.library.items = [singer(opened.id, 1, 'Plain Band')],
    );

    expect(find.text('By genre'), findsNothing);
    expect(find.text('More from artists you follow'), findsNothing);
    expect(_chips, findsNothing);
    expect(find.byType(PosterCard, skipOffstage: false), findsNothing);
    await finishMusic(tester, opened);
  });

  testWidgets('an empty library says there is nothing to discover yet', (
    tester,
  ) async {
    final opened = await openMusicDiscover(tester);

    expect(find.textContaining('Nothing to discover yet'), findsOneWidget);
    await finishMusic(tester, opened);
  });

  testWidgets('reads loading in words while the artists and albums come', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final hold = Completer<void>();
    final opened = await openMusicDiscover(tester, seed: _seed);
    opened.library
      ..gate = hold
      ..albumsGate = hold;
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discover music').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(MusicSkeleton), findsWidgets);
    expect(find.bySemanticsLabel('Loading genres'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Loading more from artists you follow'),
      findsOneWidget,
    );
    expect(_chips, findsNothing);
    hold.complete();
    await tester.pumpAndSettle();
    expect(_chip('Electronic'), findsOneWidget);
    semantics.dispose();
    await finishMusic(tester, opened);
  });

  testWidgets('artists that cannot be read say so with Retry and Retry '
      'reads again', (tester) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.failure = const Unreachable();
      },
    );

    expect(
      find.textContaining('Your artists could not be read'),
      findsOneWidget,
    );
    expect(_chips, findsNothing);
    expect(find.text('More from artists you follow'), findsNothing);
    expect(find.byType(PosterCard, skipOffstage: false), findsNothing);
    opened.library.failure = null;
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();

    expect(_chip('Electronic'), findsOneWidget);
    expect(find.text('Boards of Canada - Tomorrow Harvest'), findsWidgets);
    await finishMusic(tester, opened);
  });

  testWidgets('old artists keep the genres with a Read at stamp and Retry', (
    tester,
  ) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.failure = const Unreachable();
        opened.library.cached = Cached(
          List<LibraryItem>.of(opened.library.items),
          fetchedAt: DateTime(2026, 11, 20, 9, 30),
        );
      },
    );

    expect(_chip('Electronic'), findsOneWidget);
    expect(find.textContaining('Read at'), findsOneWidget);
    expect(find.textContaining('last time they were read'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Retry'), findsWidgets);
    await finishMusic(tester, opened);
  });

  testWidgets('albums that cannot be read say so with Retry', (tester) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.albumsFailure = const Unreachable();
      },
    );

    expect(
      find.textContaining('The albums you do not monitor could not be read'),
      findsOneWidget,
    );
    expect(find.byType(PosterCard, skipOffstage: false), findsNothing);
    opened.library.albumsFailure = null;
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Boards of Canada - Tomorrow Harvest'), findsWidgets);
    await finishMusic(tester, opened);
  });

  testWidgets('says how many more albums there are than are shown', (
    tester,
  ) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.albums = [
          for (var i = 1; i <= 45; i++)
            record(
              opened.id,
              100 + i,
              'Album $i',
              artistId: 1,
              artist: 'Air',
              released: DateTime.utc(1980 + i),
            ),
        ];
      },
    );

    expect(find.text('Showing the newest 20 of 45.'), findsOneWidget);
    await finishMusic(tester, opened);
  });

  testWidgets('builds only the albums near the screen', (tester) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.albums = [
          for (var i = 1; i <= 40; i++)
            record(
              opened.id,
              100 + i,
              'Album $i',
              artistId: 1,
              artist: 'Air',
              released: DateTime.utc(1980 + i),
            ),
        ];
      },
    );

    final built = tester.widgetList(pageCards()).length;
    expect(built, greaterThan(0));
    expect(built, lessThan(20));
    expect(find.text('Air - Album 1', skipOffstage: false), findsNothing);
    await finishMusic(tester, opened);
  });

  testWidgets('asks the artwork loader for a cover when artwork is on', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final opened = await openMusicDiscover(tester, spy: spy, seed: _seed);

    expect(
      spy.served,
      contains(Uri.parse('https://images.invalid/talkie.jpg')),
    );
    await finishMusic(tester, opened);
  });

  testWidgets('with artwork off a placeholder shows and no image is asked '
      'for or built', (tester) async {
    final spy = ArtworkSpy();
    final opened = await openMusicDiscover(
      tester,
      spy: spy,
      artwork: false,
      seed: _seed,
    );

    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    expect(
      find.descendant(
        of: _card('Air - Talkie Walkie'),
        matching: find.byType(ArtworkPlaceholder),
      ),
      findsOneWidget,
    );
    await finishMusic(tester, opened);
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
      final opened = await openMusicDiscover(
        tester,
        size: const Size(320, 3600),
        trueBlack: black,
        seed: (opened) {
          _seed(opened);
          opened.library.items = [
            ...opened.library.items,
            singer(
              opened.id,
              6,
              'Long Genre Artist',
              genres: ['An Extremely Long Genre Name That Must Wrap'],
            ),
          ];
        },
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(find.text('More from artists you follow'));
        expectTextFits(
          find.textContaining('An Extremely Long Genre', skipOffstage: false),
        );
        expectTextFits(find.text('Search for an artist to add'));
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await finishMusic(tester, opened);
    });
  }
}
