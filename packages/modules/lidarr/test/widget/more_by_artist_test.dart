import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/screens/album_detail.dart';
import 'package:lidarr/src/screens/more_by_artist.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

class _Pictures implements ArtworkLoader {
  _Pictures({required this.allowed});

  final bool allowed;

  final asked = <MediaImage>[];

  final given = <String>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    if (!allowed) return null;
    final name = 'picture:${image.instancePath}';
    given.add(name);
    return AssetImage(name);
  }
}

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

class _Server extends FakeLidarr {
  Completer<void>? holdList;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (request.method == HttpMethod.get &&
        request.path == 'api/v1/album' &&
        request.query.containsKey('artistId')) {
      await holdList?.future;
    }
    return super.send(request);
  }
}

const _rail = ValueKey('more-by-artist');

Finder _card(int id) => find.byKey(ValueKey(('more-by-album', id)));

Finder get _cards => find.byWidgetPredicate((widget) {
  final key = widget.key;
  return key is ValueKey<(String, int)> && key.value.$1 == 'more-by-album';
}, skipOffstage: false);

Finder get _seeAll => find.descendant(
  of: find.byKey(_rail),
  matching: find.widgetWithText(TextButton, 'See all'),
);

void _screen(WidgetTester tester, double width, [double height = 4000]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void _addAlbum(
  FakeLidarr server,
  int id,
  String title,
  String? released, {
  bool monitored = true,
  int? files,
}) {
  final copy =
      jsonDecode(jsonEncode(byId(server.albums, 1))) as Map<String, Object?>;
  copy
    ..['id'] = id
    ..['title'] = title
    ..['foreignAlbumId'] = 'f$id'
    ..['releaseDate'] = released
    ..['monitored'] = monitored;
  (copy['statistics']! as Map<String, Object?>)['trackFileCount'] = files ?? 0;
  server.albums.add(copy);
}

void _released(FakeLidarr server, int id, String? released) =>
    byId(server.albums, id)['releaseDate'] = released;

void _files(FakeLidarr server, int id, int files) =>
    (byId(server.albums, id)['statistics']!
            as Map<String, Object?>)['trackFileCount'] =
        files;

void main() {
  late _Server server;
  late Screens screens;

  setUp(() {
    server = named(_Server()) as _Server;
    keepQueue(server, const {});
    _released(server, 1, '1997-09-29T00:00:00Z');
    _released(server, 2, '1994-08-22T00:00:00Z');
    _released(server, 3, '2008-04-08T00:00:00Z');
    _files(
      server,
      2,
      (byId(server.albums, 2)['statistics']!
              as Map<String, Object?>)['trackCount']!
          as int,
    );
    _files(server, 3, 0);
    screens = Screens(server: server);
  });

  Future<void> open(
    WidgetTester tester, {
    int id = 1,
    double textScale = 1,
    bool toRail = true,
  }) async {
    await screens.open(
      tester,
      screens.harness.library.detailRoute(albumRef(id)),
      textScale: textScale,
    );
    if (toRail) await scrollTo(tester, find.byKey(_rail));
  }

  group('the rail', () {
    testWidgets('lists the other albums of the artist, newest first, and '
        'never the album of the page', (tester) async {
      _screen(tester, 400);
      _addAlbum(server, 10, 'Fourth', '2001-01-01T00:00:00Z');
      await open(tester);

      expect(find.text('More by The Artist'), findsOneWidget);
      expect(_card(1), findsNothing);
      expect(
        find.descendant(of: find.byKey(_rail), matching: find.text('First')),
        findsNothing,
      );
      expect(_cards, findsNWidgets(3));
      expect(
        tester.getTopLeft(_card(3)).dx,
        lessThan(tester.getTopLeft(_card(10)).dx),
      );
      expect(
        tester.getTopLeft(_card(10)).dx,
        lessThan(tester.getTopLeft(_card(2)).dx),
      );
      expect(find.text('2008'), findsOneWidget);
      expect(find.text('2001'), findsOneWidget);
      expect(find.text('1994'), findsOneWidget);
    });

    testWidgets('the helper drops the current album, orders newest first with '
        'the undated last and stops at the cap', (tester) async {
      Album make(int id, String title, DateTime? released) => Album(
        ref: albumRef(id),
        title: title,
        sortTitle: title.toLowerCase(),
        monitored: true,
        state: ItemState.missing,
        releaseDate: released,
      );
      final albums = [
        make(1, 'Current', DateTime.utc(2000)),
        make(2, 'Undated B', null),
        make(3, 'Old', DateTime.utc(1990)),
        make(4, 'Undated A', null),
        make(5, 'New', DateTime.utc(2020)),
      ];

      expect(
        [for (final album in moreByArtist(albums, albumRef(1))) album.title],
        ['New', 'Old', 'Undated A', 'Undated B'],
      );

      final many = [
        for (var id = 1; id <= moreByLimit + 8; id++)
          make(id, 'Album $id', DateTime.utc(1980 + id)),
      ];
      final shown = moreByArtist(many, albumRef(1));
      expect(shown, hasLength(moreByLimit));
      expect(shown.first.title, 'Album ${moreByLimit + 8}');
      expect(shown.last.title, 'Album ${moreByLimit + 8 - moreByLimit + 1}');
    });

    testWidgets('keeps both other albums that share a title, and drops only '
        'the one of the page by its reference', (tester) async {
      _screen(tester, 400);
      _addAlbum(server, 10, 'Second', '2001-01-01T00:00:00Z');
      _addAlbum(server, 11, 'First', '2002-01-01T00:00:00Z');
      await open(tester);

      expect(_card(1), findsNothing);
      expect(_card(2), findsOneWidget);
      expect(_card(10), findsOneWidget);
      expect(_card(11), findsOneWidget);
      for (final (id, title) in [
        (2, 'Second'),
        (10, 'Second'),
        (11, 'First'),
      ]) {
        expect(
          find.descendant(of: _card(id), matching: find.text(title)),
          findsWidgets,
          reason: 'album $id',
        );
      }
      expect(_cards, findsNWidgets(4));
    });

    testWidgets('puts albums of the same day in the order of their sort '
        'titles', (tester) async {
      Album make(int id, String title, String sort) => Album(
        ref: albumRef(id),
        title: title,
        sortTitle: sort,
        monitored: true,
        state: ItemState.missing,
        releaseDate: DateTime.utc(2001),
      );
      final albums = [
        make(1, 'Current', 'current'),
        make(2, 'Zed', 'a first'),
        make(3, 'Alpha', 'b second'),
        make(4, 'Middle', 'a first 2'),
      ];

      expect(
        [for (final album in moreByArtist(albums, albumRef(1))) album.title],
        ['Zed', 'Middle', 'Alpha'],
      );
    });

    testWidgets('says the cap is twelve', (tester) async {
      expect(moreByLimit, 12);
      Album make(int id) => Album(
        ref: albumRef(id),
        title: 'Album $id',
        sortTitle: 'album $id',
        monitored: true,
        state: ItemState.missing,
        releaseDate: DateTime.utc(1980 + id),
      );
      final shown = moreByArtist([
        for (var id = 1; id <= 30; id++) make(id),
      ], albumRef(1));
      expect(shown, hasLength(12));
    });

    testWidgets('of a compilation lists the albums of the artist it is '
        'filed under', (tester) async {
      _screen(tester, 400);
      _addAlbum(server, 10, 'Mix One', '2001-01-01T00:00:00Z');
      _addAlbum(server, 11, 'Mix Two', '2002-01-01T00:00:00Z');
      server.artists.add(
        (jsonDecode(jsonEncode(byId(server.artists, 1)))
              as Map<String, Object?>)
          ..['id'] = 7
          ..['foreignArtistId'] = 'various'
          ..['artistName'] = 'Various Artists',
      );
      for (final id in [1, 10, 11]) {
        final album = byId(server.albums, id);
        album['artistId'] = 7;
        (album['artist']! as Map<String, Object?>)
          ..['id'] = 7
          ..['artistName'] = 'Various Artists';
      }
      await open(tester);

      expect(find.text('More by Various Artists'), findsOneWidget);
      expect(_card(10), findsOneWidget);
      expect(_card(11), findsOneWidget);
      expect(_card(2), findsNothing);
      expect(_card(3), findsNothing);
      expect(_cards, findsNWidgets(2));
    });

    testWidgets('stops at the cap of newest albums', (tester) async {
      _screen(tester, 400);
      for (var id = 20; id < 20 + moreByLimit + 6; id++) {
        _addAlbum(server, id, 'Extra $id', '${1990 + id}-01-01T00:00:00Z');
      }
      await open(tester);

      expect(
        tester.widget<PosterRail>(find.byKey(_rail)).itemCount,
        moreByLimit,
      );
      expect(_card(20 + moreByLimit + 5), findsOneWidget);
      final rail = find.descendant(
        of: find.byKey(_rail),
        matching: find.byType(Scrollable),
      );
      await tester.drag(rail, const Offset(-20000, 0));
      await tester.pumpAndSettle();
      expect(_card(20 + 6), findsOneWidget);
      expect(_card(20 + 5), findsNothing);
      expect(_card(20), findsNothing);
      expect(_card(3), findsNothing);
      expect(_card(2), findsNothing);
    });

    testWidgets('puts an album without a date after the dated ones', (
      tester,
    ) async {
      _screen(tester, 400);
      _released(server, 2, null);
      await open(tester);

      expect(
        tester.getTopLeft(_card(3)).dx,
        lessThan(tester.getTopLeft(_card(2)).dx),
      );
    });

    testWidgets('is hidden when the artist has no other album', (tester) async {
      _screen(tester, 400);
      server.albums.removeWhere(
        (album) => album['artistId'] == 1 && album['id'] != 1,
      );
      await open(tester, toRail: false);

      expect(find.byKey(_rail), findsNothing);
      expect(find.byType(PosterRail), findsNothing);
      expect(find.textContaining('More by'), findsNothing);
      expect(find.text('See all'), findsNothing);
    });

    testWidgets('is hidden while the albums are being read, and appears once '
        'they are', (tester) async {
      _screen(tester, 400);
      server.holdList = Completer<void>();
      await screens.open(
        tester,
        screens.harness.library.detailRoute(albumRef(1)),
      );
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('First'), findsWidgets);
      expect(find.byKey(_rail), findsNothing);
      expect(find.text('Loading'), findsNothing);

      server.holdList!.complete();
      await tester.pumpAndSettle();
      await scrollTo(tester, find.byKey(_rail));
      expect(find.byKey(_rail), findsOneWidget);
    });

    testWidgets('is hidden, with no error, when the albums cannot be read', (
      tester,
    ) async {
      _screen(tester, 400);
      server.overrides['album'] = FakeLidarr.body('{}', status: 500);
      await open(tester, toRail: false);

      expect(find.byKey(_rail), findsNothing);
      expect(find.textContaining('More by'), findsNothing);
      expect(find.textContaining('could not be read'), findsNothing);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('is hidden on saved albums that could not be read again, and '
        'the page says so once', (tester) async {
      _screen(tester, 400);
      await open(tester);
      expect(find.byKey(_rail), findsOneWidget);
      await screens.back(tester);
      server.goOffline();

      await screens.open(
        tester,
        screens.harness.library.detailRoute(albumRef(1)),
      );

      expect(find.textContaining('Read at'), findsOneWidget);
      expect(find.byKey(_rail), findsNothing);
      expect(find.text('Second'), findsNothing);
      server.always = null;
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      await scrollTo(tester, find.byKey(_rail));
      expect(find.byKey(_rail), findsOneWidget);
      expect(find.textContaining('Read at'), findsNothing);
    });

    testWidgets('is hidden on saved albums while they are read again, and '
        'appears once they are', (tester) async {
      _screen(tester, 400);
      await open(tester);
      expect(find.byKey(_rail), findsOneWidget);
      await screens.back(tester);
      server.holdList = Completer<void>();

      await screens.open(
        tester,
        screens.harness.library.detailRoute(albumRef(1)),
        settle: false,
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('First'), findsWidgets);
      expect(find.byKey(_rail), findsNothing);
      expect(find.textContaining('More by'), findsNothing);

      server.holdList!.complete();
      await tester.pumpAndSettle();
      await scrollTo(tester, find.byKey(_rail));
      expect(find.byKey(_rail), findsOneWidget);
    });

    testWidgets('reads nothing more when the artist page is already open', (
      tester,
    ) async {
      _screen(tester, 400);
      int lists() => server.requests
          .where(
            (request) =>
                request.method == HttpMethod.get &&
                request.path == 'api/v1/album' &&
                request.query.containsKey('artistId'),
          )
          .length;
      await screens.open(
        tester,
        screens.harness.library.detailRoute(artistRef(1)),
      );
      final before = lists();
      expect(before, 1);

      await screens.open(
        tester,
        screens.harness.library.detailRoute(albumRef(1)),
      );
      await scrollTo(tester, find.byKey(_rail));

      expect(find.byKey(_rail), findsOneWidget);
      expect(lists(), before);
    });

    testWidgets('reads the albums of the artist once when it is the first '
        'page', (tester) async {
      _screen(tester, 400);
      await open(tester);

      expect(
        server.requests
            .where(
              (request) =>
                  request.method == HttpMethod.get &&
                  request.path == 'api/v1/album' &&
                  request.query.containsKey('artistId'),
            )
            .length,
        1,
      );
      expect(server.writes, isEmpty);
    });
  });

  group('opening', () {
    testWidgets('a cover opens the page of that album', (tester) async {
      _screen(tester, 400);
      await open(tester);

      await tester.tap(_card(3));
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Third')),
        findsOneWidget,
      );
      expect(find.byType(AlbumScreen), findsWidgets);
      expect(
        tester.widget<AlbumScreen>(find.byType(AlbumScreen).last).albumId,
        3,
      );
    });

    testWidgets('a cover is at least 48 dp in both directions and opens from '
        'one dp inside each corner', (tester) async {
      _screen(tester, 400);
      await open(tester);

      final rect = tester.getRect(_card(3));
      expect(rect.width, greaterThanOrEqualTo(48));
      expect(rect.height, greaterThanOrEqualTo(48));
      for (final point in [
        rect.topLeft + const Offset(1, 1),
        rect.bottomRight - const Offset(1, 1),
      ]) {
        await tester.tapAt(point);
        await tester.pumpAndSettle();
        expect(
          tester.widget<AlbumScreen>(find.byType(AlbumScreen).last).albumId,
          3,
          reason: 'tap at $point',
        );
        await screens.back(tester);
        await scrollTo(tester, find.byKey(_rail));
      }
    });

    testWidgets('See all opens the page of the artist', (tester) async {
      _screen(tester, 400);
      await open(tester);

      await tester.tap(_seeAll);
      await tester.pumpAndSettle();

      expect(find.text('Albums'), findsOneWidget);
      expect(find.byKey(_rail), findsNothing);
      expect(find.widgetWithText(InkWell, 'The Artist'), findsNothing);
    });

    testWidgets('See all is at least 48 dp in both directions', (tester) async {
      _screen(tester, 400);
      await open(tester);

      final size = tester.getSize(_seeAll);
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
      final rect = tester.getRect(_seeAll);
      await tester.tapAt(Offset(rect.center.dx, rect.top + 1));
      await tester.pumpAndSettle();
      expect(find.text('Albums'), findsOneWidget);
    });
  });

  group('the states', () {
    testWidgets('are said in words, with an icon and a colour of their own', (
      tester,
    ) async {
      _screen(tester, 400);
      _addAlbum(server, 10, 'Fourth', '2001-01-01T00:00:00Z', monitored: false);
      await open(tester);

      final ui = UiLocalizations.of(tester.element(_card(3)));
      final seen = <ItemState>{};
      final colours = <Color>{};
      for (final id in [2, 3, 10]) {
        final album = await ok(screens.harness.library.item(albumRef(id)));
        seen.add(album.state);
        final accent = ItemStateColors.dark.of(album.state).accent;
        colours.add(accent);
        expect(
          find.descendant(
            of: _card(id),
            matching: find.text(album.state.stateLabel(ui)),
          ),
          findsOneWidget,
          reason: 'album $id',
        );
        final icon = tester.widget<Icon>(
          find.descendant(
            of: _card(id),
            matching: find.byIcon(album.state.stateIcon),
          ),
        );
        expect(icon.color, accent, reason: 'album $id');
        final chip = tester.widget<PosterCard>(_card(id)).chip!;
        expect(chip.label, album.state.stateLabel(ui));
        expect(chip.icon, album.state.stateIcon);
        expect(chip.color, accent);
      }
      expect(seen, hasLength(3));
      expect(colours, hasLength(3));
      expect(seen, containsAll([ItemState.downloaded, ItemState.missing]));
      expect(seen, contains(ItemState.unmonitored));
    });
  });

  group('the chip in the light theme', () {
    testWidgets('keeps the colours made for its dark scrim and reads on it', (
      tester,
    ) async {
      _screen(tester, 400);
      _addAlbum(server, 10, 'Fourth', '2001-01-01T00:00:00Z', monitored: false);
      await open(tester);

      expect(Theme.of(tester.element(_card(3))).brightness, Brightness.light);
      double luminance(Color color) => color.computeLuminance();
      double contrast(Color a, Color b) {
        final high = luminance(a) > luminance(b) ? a : b;
        final low = identical(high, a) ? b : a;
        return (luminance(high) + 0.05) / (luminance(low) + 0.05);
      }

      for (final id in [2, 3, 10]) {
        final album = await ok(screens.harness.library.item(albumRef(id)));
        final icon = tester.widget<Icon>(
          find.descendant(
            of: _card(id),
            matching: find.byIcon(album.state.stateIcon),
          ),
        );
        expect(icon.color, ItemStateColors.dark.of(album.state).accent);
        expect(
          contrast(icon.color!, CinemaColors.dark.scrim),
          greaterThanOrEqualTo(3),
          reason: 'album $id',
        );
      }
    });
  });

  group('the artwork', () {
    testWidgets('is the cover of each album', (tester) async {
      _screen(tester, 400);
      final pictures = _Pictures(allowed: true);
      screens = Screens(server: server, artwork: pictures);
      await open(tester);

      for (final id in [2, 3]) {
        final images = tester
            .widgetList<Image>(
              find.descendant(of: _card(id), matching: find.byType(Image)),
            )
            .toList();
        expect(images, isNotEmpty, reason: 'album $id');
        for (final image in images) {
          final provider = image.image;
          final inner = provider is ResizeImage
              ? provider.imageProvider
              : provider;
          expect(
            inner,
            isA<AssetImage>().having(
              (asset) => asset.assetName,
              'name',
              contains('album/$id/'),
            ),
          );
        }
      }
    });

    testWidgets('is a typographic tile with no picture asked for or fetched '
        'when artwork is off', (tester) async {
      _screen(tester, 400);
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final pictures = _Pictures(allowed: false);
      screens = Screens(server: server, artwork: pictures);
      await open(tester);

      final rail = find.byKey(_rail);
      expect(rail, findsOneWidget);
      expect(
        find.descendant(of: rail, matching: find.byType(Image)),
        findsNothing,
      );
      expect(
        find.descendant(of: rail, matching: find.byType(FadeInImage)),
        findsNothing,
      );
      final decorated = find.descendant(
        of: rail,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).image != null,
        ),
      );
      expect(decorated, findsNothing);
      expect(pictures.given, isEmpty);
      expect(counter.clients, 0);
      expect(
        find.descendant(of: _card(3), matching: find.text('Third')),
        findsWidgets,
      );
    });
  });

  group('the screen reader', () {
    testWidgets('hears the heading, the count and each cover in order', (
      tester,
    ) async {
      _screen(tester, 400);
      final handle = tester.ensureSemantics();
      await open(tester);

      expect(
        tester
            .getSemantics(find.text('More by The Artist'))
            .flagsCollection
            .isHeader,
        isTrue,
      );
      expect(
        find.bySemanticsLabel('More by The Artist, 2 titles'),
        findsOneWidget,
      );
      final third = find.bySemanticsLabel(
        RegExp(r'^Third, Missing, 2008, 1 of 2$'),
      );
      final second = find.bySemanticsLabel(
        RegExp(r'^Second, Downloaded, 1994, 2 of 2$'),
      );
      expect(third, findsOneWidget);
      expect(second, findsOneWidget);
      expect(tester.getSemantics(third).flagsCollection.isButton, isTrue);
      expect(tester.getSemantics(second).flagsCollection.isButton, isTrue);
      expect(
        tester.getTopLeft(third).dx,
        lessThan(tester.getTopLeft(second).dx),
      );
      expect(
        find.bySemanticsLabel('See all More by The Artist'),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('the page edges', () {
    for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
      for (final rtl in [false, true]) {
        testWidgets('start at the page margin at ${width.round()} dp '
            '${rtl ? 'right to left' : 'left to right'}', (tester) async {
          _screen(tester, width);
          screens.textDirection = rtl ? TextDirection.rtl : TextDirection.ltr;
          await open(tester);

          final margin = pageMargin(tester.element(find.byKey(_rail)));
          final heading = find.text('More by The Artist');
          final first = _card(3);
          if (rtl) {
            expect(width - tester.getTopRight(heading).dx, margin);
            expect(width - tester.getTopRight(first).dx, margin);
          } else {
            expect(tester.getTopLeft(heading).dx, margin);
            expect(tester.getTopLeft(first).dx, margin);
          }
          expect(
            margin,
            width < 600 ? 16 : (width > 840 ? (width - 840) / 2 : 24),
          );
        });
      }
    }
  });

  group('large text at 320 dp', () {
    for (final (theme, dark, trueBlack) in [
      ('light', false, false),
      ('dark', true, false),
      ('true black', true, true),
    ]) {
      for (final scale in [1.0, 1.3, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('keeps every word and line in its box at '
            '${(scale * 100).round()}% in $theme', (tester) async {
          _screen(tester, narrowWidth, 900);
          useTextScale(tester, scale);
          if (dark) {
            screens.darkTheme = ArrTheme.dark(trueBlack: trueBlack);
            tester.platformDispatcher.platformBrightnessTestValue =
                Brightness.dark;
            addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue,
            );
          }
          await open(tester, textScale: scale);

          expect(tester.takeException(), isNull);
          for (final words in ['More by The Artist', 'Third']) {
            final painted = tester.renderObjectList<RenderParagraph>(
              find.descendant(
                of: find.byKey(_rail),
                matching: find.text(words),
              ),
            );
            expect(
              painted.map((paragraph) => paragraph.textScaler.scale(100)),
              contains(closeTo(100 * scale, 0.001)),
              reason: '"$words" paints at $scale',
            );
          }
          final texts = find.descendant(
            of: find.byKey(_rail),
            matching: find.byType(Text),
          );
          expect(texts, findsWidgets);
          expectTextFits(texts);
          for (final element in texts.evaluate()) {
            final paragraph = element.renderObject! as RenderParagraph;
            expect(
              paragraph.didExceedMaxLines,
              isFalse,
              reason: '"${paragraph.text.toPlainText()}" at $scale',
            );
          }
          expect(tester.getSize(_seeAll).height, greaterThanOrEqualTo(48));
          final rail = tester.getRect(find.byKey(_rail));
          final card = tester.getRect(_card(3));
          expect(card.bottom, lessThanOrEqualTo(rail.bottom + 0.5));
        });
      }
    }
  });
}
