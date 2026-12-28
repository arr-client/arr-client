library;

import 'dart:async';
import 'dart:io' show HttpClient, HttpOverrides, SecurityContext;

import 'package:arr_client/features/discover/music_discover_data.dart';
import 'package:arr_client/features/discover/music_discover_page.dart';
import 'package:arr_client/features/discover/music_discover_parts.dart';
import 'package:arr_client/features/discover/music_more_rail.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../home/services_strip_test.dart' show location;
import '../home/support.dart';
import 'music_support.dart';

final _today = DateTime.utc(2026, 11, 26);

DateTime _ago(int days) => DateTime.utc(2026, 11, 26 - days);

List<MediaImage> _cover(String name) => [
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

Album _album(
  int id,
  String title, {
  int artist = 1,
  DateTime? released,
  bool monitored = false,
}) => record(
  'm',
  id,
  title,
  artistId: artist,
  artist: 'Artist $artist',
  released: released,
  monitored: monitored,
);

List<String> _titles(MoreAlbums albums) => [
  for (final album in albums.shown) album.title,
];

void _seed(MusicOpened opened) {
  final id = opened.id;
  opened.library.items = [
    singer(id, 1, 'Air', genres: ['Electronic']),
    singer(id, 2, 'Boards of Canada', genres: ['Electronic']),
    singer(id, 5, 'Rested Rock', genres: ['Rock'], monitored: false),
  ];
  opened.library.albums = [
    record(
      id,
      11,
      'Fresh Single',
      artistId: 1,
      artist: 'Air',
      released: _ago(6),
      images: _cover('fresh'),
    ),
    record(
      id,
      12,
      'Older Fresh',
      artistId: 2,
      artist: 'Boards of Canada',
      released: _ago(60),
    ),
    record(
      id,
      13,
      'Long Ago',
      artistId: 2,
      artist: 'Boards of Canada',
      released: _ago(400),
    ),
    record(
      id,
      14,
      'Rested Fresh',
      artistId: 5,
      artist: 'Rested Rock',
      released: _ago(3),
    ),
  ];
}

Finder get _heading => find.text('Released lately');

Finder _card(String title) => find
    .ancestor(of: find.text(title, skipOffstage: false), matching: pageCards())
    .first;

Finder get _rail => find.ancestor(
  of: _heading,
  matching: find.byWidgetPredicate(
    (widget) => widget is MusicMoreRail && widget.lately,
  ),
);

Finder _cards(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterCard && widget.title == title,
  skipOffstage: false,
);

Finder get _tiles => find.byType(MusicGenreChip);

Finder _tile(String name) =>
    find.descendant(of: _tiles, matching: find.text(name));

Finder _scrollable() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

_CountingHttp _countHttp() {
  final counter = _CountingHttp();
  final previous = HttpOverrides.current;
  HttpOverrides.global = counter;
  addTearDown(() => HttpOverrides.global = previous);
  return counter;
}

int _realPictures(WidgetTester tester) {
  var found = 0;
  for (final element in find.byType(Image, skipOffstage: false).evaluate()) {
    var provider = (element.widget as Image).image;
    while (provider is ResizeImage) {
      provider = provider.imageProvider;
    }
    if (provider is! AssetImage && provider is! MemoryImage) found++;
  }
  for (final element
      in find.byType(DecoratedBox, skipOffstage: false).evaluate()) {
    final decoration = (element.widget as DecoratedBox).decoration;
    if (decoration is BoxDecoration && decoration.image is DecorationImage) {
      found++;
    }
  }
  return found;
}

void main() {
  group('released lately', () {
    final followed = [singer('m', 1, 'Artist 1')];

    test('keeps the day of release and the 90 days before it, no further', () {
      final albums = [
        _album(1, 'Today', released: _ago(0)),
        _album(2, 'Yesterday', released: _ago(1)),
        _album(3, 'Ninety', released: _ago(90)),
        _album(4, 'Ninety one', released: _ago(91)),
        _album(5, 'Tomorrow', released: _ago(-1)),
        _album(6, 'Next month', released: _ago(-30)),
      ];

      final lately = releasedLately(albums, followed, _today);

      expect(_titles(lately), ['Today', 'Yesterday', 'Ninety']);
      expect(lately.total, 3);
    });

    test('the day of release is the day Lidarr wrote, at any hour', () {
      final albums = [
        _album(1, 'Late', released: DateTime.utc(2026, 11, 26, 23, 59)),
        _album(2, 'Early', released: DateTime.utc(2026, 11, 27, 0, 1)),
        _album(3, 'Edge', released: DateTime.utc(2026, 8, 28, 23, 59)),
        _album(4, 'Past edge', released: DateTime.utc(2026, 8, 27, 23, 59)),
      ];

      final lately = releasedLately(albums, followed, _today);

      expect(_titles(lately), ['Late', 'Edge']);
    });

    test('does not move a release across a day in any zone', () {
      final albums = [
        _album(1, 'Late', released: DateTime.utc(2026, 11, 26, 23).toLocal()),
        _album(2, 'Early', released: DateTime.utc(2026, 8, 28, 1).toLocal()),
        _album(3, 'Out', released: DateTime.utc(2026, 8, 27, 23).toLocal()),
        _album(4, 'Ahead', released: DateTime.utc(2026, 11, 27, 1).toLocal()),
      ];

      expect(_titles(releasedLately(albums, followed, _today)), [
        'Late',
        'Early',
      ]);
    });

    test('is newest first and keeps the title order for one day', () {
      final albums = [
        _album(1, 'Old', released: _ago(40)),
        _album(2, 'Zeta', released: _ago(5)),
        _album(3, 'Alpha', released: _ago(5)),
        _album(4, 'Newest', released: _ago(1)),
      ];

      expect(_titles(releasedLately(albums, followed, _today)), [
        'Newest',
        'Alpha',
        'Zeta',
        'Old',
      ]);
    });

    test('leaves out monitored, undated and unfollowed albums', () {
      final artists = [
        singer('m', 1, 'Artist 1'),
        singer('m', 2, 'Artist 2', monitored: false),
      ];
      final albums = [
        _album(1, 'Watched', released: _ago(2), monitored: true),
        _album(2, 'Undated'),
        _album(3, 'Rested', artist: 2, released: _ago(2)),
        _album(4, 'Stranger', artist: 9, released: _ago(2)),
        _album(5, 'Kept', released: _ago(2)),
      ];

      expect(_titles(releasedLately(albums, artists, _today)), ['Kept']);
    });

    test('says one album once', () {
      final albums = [
        _album(1, 'Twice', released: _ago(2)),
        _album(1, 'Twice', released: _ago(2)),
      ];

      final lately = releasedLately(albums, followed, _today);

      expect(lately.shown, hasLength(1));
      expect(lately.total, 1);
    });

    test('shows at most 20 and says how many there are', () {
      final albums = [
        for (var i = 1; i <= 30; i++)
          _album(i, 'Album $i', released: _ago(i % 80)),
      ];

      final lately = releasedLately(albums, followed, _today);

      expect(lately.shown, hasLength(moreAlbumLimit));
      expect(lately.total, 30);
    });

    test('albums, EPs, singles and live albums are all kept', () {
      final albums = [
        for (final (i, kind) in ['Album', 'EP', 'Single', 'Live'].indexed)
          _album(i + 1, kind, released: _ago(i + 1)),
      ];

      expect(_titles(releasedLately(albums, followed, _today)), [
        'Album',
        'EP',
        'Single',
        'Live',
      ]);
    });

    test('more from artists you follow leaves out what lately shows', () {
      final albums = [
        _album(1, 'Fresh', released: _ago(2)),
        _album(2, 'Old', released: _ago(200)),
      ];
      final lately = releasedLately(albums, followed, _today);

      final more = moreFromFollowed(albums, followed, except: lately.shown);

      expect(_titles(more), ['Old']);
      expect(more.total, 1);
    });
  });

  group('genre covers', () {
    Artist painted(int id, String name, String genre, {DateTime? added}) =>
        Artist(
          ref: ItemRef(instanceId: 'm', kind: MediaKind.artist, remoteId: id),
          title: name,
          sortTitle: name,
          monitored: true,
          state: ItemState.downloaded,
          genres: [genre],
          images: _cover('a$id'),
          addedAt: added,
        );

    test('are the three newest artists of the genre, newest first', () {
      final artists = [
        painted(1, 'A', 'Rock', added: DateTime.utc(2020)),
        painted(2, 'B', 'rock', added: DateTime.utc(2024)),
        painted(3, 'C', 'Rock', added: DateTime.utc(2022)),
        painted(4, 'D', 'Rock', added: DateTime.utc(2023)),
        painted(5, 'E', 'Pop', added: DateTime.utc(2025)),
      ];

      final covers = genreCovers(artists, 'Rock');

      expect(
        [for (final cover in covers) cover.single.remoteUrl.toString()],
        [
          'https://images.invalid/a2.jpg',
          'https://images.invalid/a4.jpg',
          'https://images.invalid/a3.jpg',
        ],
      );
    });

    test('skip artists with no picture and place undated ones last', () {
      final artists = [
        painted(1, 'A', 'Rock'),
        singer('m', 2, 'Bare', genres: ['Rock']),
        painted(3, 'C', 'Rock', added: DateTime.utc(2021)),
      ];

      final covers = genreCovers(artists, 'Rock');

      expect(
        [for (final cover in covers) cover.single.remoteUrl.toString()],
        ['https://images.invalid/a3.jpg', 'https://images.invalid/a1.jpg'],
      );
    });

    for (final type in [
      MediaImageType.banner,
      MediaImageType.fanart,
      MediaImageType.clearlogo,
      MediaImageType.screenshot,
      MediaImageType.other,
    ]) {
      test('skip an artist whose only image is a ${type.name}', () {
        final artist = singer(
          'm',
          1,
          'Wide',
          genres: ['Rock'],
          images: [
            MediaImage(
              type: type,
              remoteUrl: Uri.parse('https://images.invalid/x.jpg'),
            ),
          ],
        );

        expect(genreCovers([artist], 'Rock'), isEmpty);
      });
    }

    for (final type in [
      MediaImageType.poster,
      MediaImageType.cover,
      MediaImageType.headshot,
    ]) {
      test('keep an artist with a ${type.name}', () {
        final artist = singer(
          'm',
          1,
          'Tall',
          genres: ['Rock'],
          images: [
            MediaImage(
              type: MediaImageType.fanart,
              remoteUrl: Uri.parse('https://images.invalid/f.jpg'),
            ),
            MediaImage(
              type: type,
              remoteUrl: Uri.parse('https://images.invalid/x.jpg'),
            ),
          ],
        );

        expect(genreCovers([artist], 'Rock'), hasLength(1));
      });
    }

    test('are none when no artist has a picture', () {
      expect(
        genreCovers([
          singer('m', 1, 'Bare', genres: ['Rock']),
        ], 'Rock'),
        isEmpty,
      );
    });
  });

  testWidgets('the rail shows albums that came out lately, newest first, '
      'between New for you and the genres', (tester) async {
    final opened = await openMusicDiscover(tester, seed: _seed);

    expect(_heading, findsOneWidget);
    expect(
      find.text(
        'Albums of artists you follow that came out in the last 90 days, '
        'newest first.',
      ),
      findsOneWidget,
    );
    final fresh = tester.getTopLeft(_card('Air - Fresh Single')).dx;
    final older = tester.getTopLeft(_card('Boards of Canada - Older Fresh')).dx;
    expect(fresh, lessThan(older));
    expect(
      find.descendant(
        of: _rail,
        matching: find.textContaining('Long Ago', skipOffstage: false),
      ),
      findsNothing,
    );
    expect(
      find.textContaining('Rested Fresh', skipOffstage: false),
      findsNothing,
    );
    expect(
      find.descendant(
        of: _rail,
        matching: find.byType(PosterCard, skipOffstage: false),
      ),
      findsNWidgets(2),
    );
    expect(
      tester.getTopLeft(_heading).dy,
      lessThan(tester.getTopLeft(find.text('By genre')).dy),
    );
    expect(
      find.descendant(of: _rail, matching: find.text('Not monitored')),
      findsNWidgets(2),
    );
    await finishMusic(tester, opened);
  });

  testWidgets('the rows read Coming soon, New for you, Released lately, then '
      'the genres', (tester) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.home
          ..imported(
            'Music',
            'Artist - Fresh Import',
            DateTime(2026, 11, 24, 18),
            id: 201,
          )
          ..premiere(
            'Music',
            'Band - Next One',
            DateTime(2026, 11, 27),
            id: 301,
            kind: CalendarDateKind.releaseDate,
            state: ItemState.unreleased,
          );
      },
    );

    final order = [
      for (final title in [
        'Coming soon',
        'New for you',
        'Released lately',
        'By genre',
        'More from artists you follow',
      ])
        tester.getTopLeft(find.text(title)).dy,
    ];
    expect(order, [...order]..sort());
    expect(order.toSet(), hasLength(5));
    await finishMusic(tester, opened);
  });

  testWidgets('while the artists load the albums row shows no skeleton of '
      'its own', (tester) async {
    final hold = Completer<void>();
    final opened = await openMusicDiscover(tester, seed: _seed);
    opened.library.gate = hold;
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discover music').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(MusicSkeleton), findsNWidgets(2));
    expect(_heading, findsNothing);
    hold.complete();
    await tester.pumpAndSettle();
    expect(_heading, findsOneWidget);
    await finishMusic(tester, opened);
  });

  testWidgets('when the artists cannot be read the albums row is not there', (
    tester,
  ) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.failure = const Unreachable();
      },
    );

    expect(_heading, findsNothing);
    await finishMusic(tester, opened);
  });

  for (final width in [360.0, 600.0]) {
    for (final rtl in [false, true]) {
      testWidgets('the rail heading, its note and its first cover start at '
          'the page edge, ${width.round()} dp ${rtl ? 'right to left' : 'left '
                    'to right'}', (tester) async {
        final opened = await openMusicDiscover(
          tester,
          size: Size(width, 4000),
          rtl: rtl,
          seed: _seed,
        );

        final margin = width < 600 ? 16.0 : 24.0;
        final page = tester.getRect(find.byType(MusicDiscoverBody));
        double edge(Rect rect) =>
            rtl ? page.right - rect.right : rect.left - page.left;
        expect(edge(tester.getRect(_heading)), margin);
        expect(edge(tester.getRect(_card('Air - Fresh Single'))), margin);
        await finishMusic(tester, opened);
      });
    }
  }

  testWidgets('a card says its release day and Monitor monitors it', (
    tester,
  ) async {
    final opened = await openMusicDiscover(tester, seed: _seed);

    final locale = MaterialLocalizations.of(tester.element(_heading));
    expect(
      find.descendant(
        of: _card('Air - Fresh Single'),
        matching: find.text(locale.formatShortDate(DateTime(2026, 11, 20))),
      ),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Monitor').first);
    await tester.pumpAndSettle();

    expect(opened.library.monitoredIds, [11]);
    expect(find.text('Monitoring Fresh Single'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
    await finishMusic(tester, opened);
  });

  testWidgets('an album shows on one rail and not on both', (tester) async {
    final opened = await openMusicDiscover(tester, seed: _seed);

    expect(_cards('Air - Fresh Single'), findsOneWidget);
    expect(_cards('Boards of Canada - Older Fresh'), findsOneWidget);
    expect(_cards('Boards of Canada - Long Ago'), findsOneWidget);
    await finishMusic(tester, opened);
  });

  testWidgets('with no album in the window the rail is not there', (
    tester,
  ) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.albums = [
          record(
            opened.id,
            13,
            'Long Ago',
            artistId: 2,
            artist: 'Boards of Canada',
            released: _ago(400),
          ),
          record(
            opened.id,
            15,
            'Not Yet',
            artistId: 2,
            artist: 'Boards of Canada',
            released: _ago(-5),
          ),
        ];
      },
    );

    expect(_heading, findsNothing);
    expect(_cards('Boards of Canada - Long Ago'), findsOneWidget);
    await finishMusic(tester, opened);
  });

  testWidgets('with no album at all nothing says it is empty', (tester) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) => opened.library.items = [
        singer(opened.id, 1, 'Air', genres: ['Electronic']),
      ],
    );

    expect(_heading, findsNothing);
    expect(find.textContaining('Nothing'), findsNothing);
    await finishMusic(tester, opened);
  });

  testWidgets('a failed read of the albums leaves the rail out and the other '
      'rail says so with Retry, which brings it back', (tester) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.albumsFailure = const Unreachable();
      },
    );

    expect(_heading, findsNothing);
    expect(
      find.textContaining('The albums you do not monitor could not be read'),
      findsOneWidget,
    );
    opened.library.albumsFailure = null;
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();

    expect(_heading, findsOneWidget);
    expect(_cards('Air - Fresh Single'), findsOneWidget);
    await finishMusic(tester, opened);
  });

  testWidgets('while the albums load the rail is not there and says nothing', (
    tester,
  ) async {
    final opened = await openMusicDiscover(
      tester,
      seed: (opened) {
        _seed(opened);
        opened.library.albumsGate = Completer<void>();
      },
    );

    expect(_heading, findsNothing);
    opened.library.albumsGate!.complete();
    await tester.pumpAndSettle();
    expect(_heading, findsOneWidget);
    await finishMusic(tester, opened);
  });

  testWidgets('with a saved list of artists Monitor is off on this rail', (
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

    final button = find.descendant(
      of: _rail,
      matching: find.widgetWithText(FilledButton, 'Monitor'),
    );
    expect(button, findsWidgets);
    for (final element in button.evaluate()) {
      expect((element.widget as FilledButton).onPressed, isNull);
    }
    await finishMusic(tester, opened);
  });

  void seedRock(MusicOpened opened) {
    final id = opened.id;
    Artist rock(int n, DateTime added) => Artist(
      ref: ItemRef(instanceId: id, kind: MediaKind.artist, remoteId: n),
      title: 'Rocker $n',
      sortTitle: 'Rocker $n',
      monitored: true,
      state: ItemState.downloaded,
      genres: const ['Rock'],
      images: _cover('rock$n'),
      addedAt: added,
    );
    opened.library.items = [
      rock(1, DateTime.utc(2020)),
      rock(2, DateTime.utc(2021)),
      rock(3, DateTime.utc(2022)),
      rock(4, DateTime.utc(2023)),
      singer(id, 9, 'Bare', genres: ['Jazz']),
    ];
  }

  testWidgets('a genre tile says how many artists have the genre', (
    tester,
  ) async {
    final opened = await openMusicDiscover(tester, seed: seedRock);

    expect(find.text('4 artists'), findsOneWidget);
    expect(find.text('1 artist'), findsOneWidget);
    await finishMusic(tester, opened);
  });

  testWidgets('a genre tile is read as the genre and its artist count', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final opened = await openMusicDiscover(tester, seed: seedRock);

    expect(find.bySemanticsLabel('Rock, 4 artists'), findsOneWidget);
    expect(find.bySemanticsLabel('Jazz, 1 artist'), findsOneWidget);
    semantics.dispose();
    await finishMusic(tester, opened);
  });

  testWidgets('a genre tile is a mosaic of the covers of its three newest '
      'artists', (tester) async {
    final spy = ArtworkSpy();
    final opened = await openMusicDiscover(tester, spy: spy, seed: seedRock);

    final rock = find.ancestor(
      of: find.text('Rock'),
      matching: find.byType(MusicGenreChip),
    );
    expect(
      find.descendant(of: rock, matching: find.byType(ArtworkPoster)),
      findsNWidgets(3),
    );
    final asked = spy.served.map((uri) => uri.pathSegments.last).toSet();
    expect(asked, {'rock4.jpg', 'rock3.jpg', 'rock2.jpg'});
    final jazz = find.ancestor(
      of: find.text('Jazz'),
      matching: find.byType(MusicGenreChip),
    );
    expect(
      find.descendant(of: jazz, matching: find.byType(ArtworkPoster)),
      findsNothing,
    );
    await finishMusic(tester, opened);
  });

  testWidgets('a genre tile opens that genre', (tester) async {
    final opened = await openMusicDiscover(tester, seed: seedRock);

    await tester.tap(_tile('Rock'));
    await tester.pumpAndSettle();

    expect(location(tester), '/service/${opened.id}/discover/genre');
    expect(find.text('4 artists in your library'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
    await finishMusic(tester, opened);
  });

  testWidgets('a genre tile is at least 48 dp tall and wide', (tester) async {
    final opened = await openMusicDiscover(tester, seed: _seed);

    final electronic = find.ancestor(
      of: find.text('Electronic'),
      matching: find.byType(MusicGenreChip),
    );
    final tile = tester.getSize(electronic);
    final target = tester.getSize(
      find.descendant(of: electronic, matching: find.byType(InkWell)),
    );
    final mosaic = tester.getSize(
      find.descendant(of: electronic, matching: find.byType(Row)).first,
    );
    expect(mosaic.height, greaterThanOrEqualTo(48));
    expect(tile.height, greaterThanOrEqualTo(48));
    expect(tile.width, greaterThanOrEqualTo(48));
    expect(target.height, greaterThanOrEqualTo(48));
    expect(target.width, greaterThanOrEqualTo(48));
    await finishMusic(tester, opened);
  });

  testWidgets('with artwork off the page asks for no image and builds none', (
    tester,
  ) async {
    final counter = _countHttp();
    final spy = ArtworkSpy();
    final opened = await openMusicDiscover(
      tester,
      spy: spy,
      artwork: false,
      seed: (opened) {
        _seed(opened);
        opened.library.items = [
          for (final item in opened.library.items)
            singer(
              opened.id,
              (item as Artist).ref.remoteId,
              item.title,
              genres: item.genres,
              monitored: item.monitored,
              images: _cover('artist${item.ref.remoteId}'),
            ),
        ];
      },
    );

    expect(spy.served, isEmpty);
    expect(counter.clients, 0);
    expect(_realPictures(tester), 0);
    expect(find.byType(ArtworkPoster, skipOffstage: false), findsWidgets);
    await finishMusic(tester, opened);
  });

  testWidgets('an empty library offers a Search button that opens the '
      'search', (tester) async {
    final opened = await openMusicDiscover(tester);

    final button = find.widgetWithText(FilledButton, 'Search');
    expect(button, findsOneWidget);
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(location(tester), '/search');
    await finishMusic(tester, opened);
  });

  testWidgets('a library with an artist has no Search button below', (
    tester,
  ) async {
    final opened = await openMusicDiscover(tester, seed: _seed);

    expect(find.widgetWithText(FilledButton, 'Search'), findsNothing);
    await finishMusic(tester, opened);
  });

  testWidgets('the rail and the tiles read in order to a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final opened = await openMusicDiscover(tester, seed: _seed);

    expect(find.bySemanticsLabel('Monitor Fresh Single'), findsOneWidget);
    final heading = tester.getSemantics(_heading);
    expect(heading.flagsCollection.isHeader, isTrue);
    final lately = tester.getTopLeft(_heading).dy;
    final tile = tester.getTopLeft(_tile('Electronic')).dy;
    expect(lately, lessThan(tile));
    semantics.dispose();
    await finishMusic(tester, opened);
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('the new rail and tiles fit 320 dp from 100% to 300% text and '
        'are accessible, $name', (tester) async {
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
        expectTextFits(_heading);
        expectTextFits(
          find.textContaining('Albums of artists you follow that came out'),
        );
        expectTextFits(
          find.textContaining('An Extremely Long Genre', skipOffstage: false),
        );
        expectTextFits(find.text('2 artists', skipOffstage: false));
        for (final element
            in find
                .textContaining('Extremely Long', skipOffstage: false)
                .evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          expect(paragraph.didExceedMaxLines, isFalse);
        }
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await finishMusic(tester, opened);
    });

    testWidgets('the empty page and its Search button fit 320 dp from 100% to '
        '300% text and are accessible, $name', (tester) async {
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
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(find.text('Search'));
        expectTextFits(find.textContaining('Nothing to discover yet'));
        final button = find.widgetWithText(FilledButton, 'Search');
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(button).width, lessThanOrEqualTo(320));
        for (final element in find.text('Search').evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          expect(paragraph.didExceedMaxLines, isFalse);
        }
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await finishMusic(tester, opened);
    });
  }
}
