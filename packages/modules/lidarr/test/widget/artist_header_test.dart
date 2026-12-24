import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/screens/album_row.dart';
import 'package:lidarr/src/screens/artist_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

const _route = ModuleRoute(instanceId: instanceId, path: 'lidarr/artists/1');

const _title = 'The Artist';

class _Spy implements ArtworkLoader {
  _Spy({required this.allowed});

  final bool allowed;

  final given = <String>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    if (!allowed) return null;
    given.add('${image.instancePath}');
    return const AssetImage('no-such-picture');
  }
}

class _Unanswered implements CoversLayoutScope {
  final answer = Completer<CoversLayout>();

  @override
  Future<CoversLayout> read() => answer.future;

  @override
  Future<void> save(CoversLayout layout) async {}
}

Artist _artist(ItemState state) => Artist(
  ref: artistRef(1),
  title: _title,
  sortTitle: 'artist',
  monitored: true,
  state: state,
);

Album _album(int id, ItemState state) => Album(
  ref: albumRef(id),
  title: 'A$id',
  sortTitle: 'a$id',
  monitored: true,
  state: state,
);

Finder _inHeader(Finder what) =>
    find.descendant(of: find.byType(TitleHeader), matching: what);

Finder _covers({bool skipOffstage = true}) => find.byWidgetPredicate((widget) {
  final key = widget.key;
  return key is ValueKey<String> && key.value.startsWith('album-cover-');
}, skipOffstage: skipOffstage);

void main() {
  late FakeLidarr server;
  late Screens screens;

  setUp(() {
    server = named(FakeLidarr());
    keepQueue(server, const {});
    screens = Screens(server: server, albumsLayout: _Unanswered());
  });

  Map<String, Object?> artist() => byId(server.artists, 1);

  void files(int have, int total) {
    (artist()['statistics']! as Map<String, Object?>)
      ..['trackFileCount'] = have
      ..['trackCount'] = total
      ..['totalTrackCount'] = total;
  }

  Future<void> goStale(WidgetTester tester) async {
    server.goOffline();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 300));
    await tester.pump();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
  }

  group('the primary action by state', () {
    test('an unmonitored artist offers the search only for missing albums', () {
      final artist = _artist(ItemState.unmonitored);
      expect(artistPrimaryOf(artist, canSearch: true), isNull);
      expect(
        artistPrimaryOf(artist, canSearch: true, hasMissingAlbums: true),
        ArtistPrimary.search,
      );
      expect(
        artistPrimaryOf(artist, canSearch: false, hasMissingAlbums: true),
        isNull,
      );
    });

    test('albums are missing when one is missing or partly downloaded', () {
      expect(hasMissingAlbums(const ViewLoading()), isNull);
      expect(
        hasMissingAlbums(ViewData([_album(1, ItemState.downloaded)])),
        isFalse,
      );
      expect(
        hasMissingAlbums(ViewData([_album(1, ItemState.partial)])),
        isTrue,
      );
      expect(
        hasMissingAlbums(ViewData([_album(1, ItemState.missing)])),
        isTrue,
      );
    });

    test('missing, partial and attention offer the search', () {
      for (final state in [
        ItemState.missing,
        ItemState.partial,
        ItemState.needsAttention,
      ]) {
        expect(
          artistPrimaryOf(_artist(state), canSearch: true),
          ArtistPrimary.search,
          reason: '$state',
        );
        expect(
          artistPrimaryOf(_artist(state), canSearch: false),
          isNull,
          reason: '$state',
        );
      }
    });

    test('downloading, complete and unreleased are words, not a search', () {
      expect(
        artistPrimaryOf(_artist(ItemState.downloading), canSearch: true),
        ArtistPrimary.downloading,
      );
      expect(
        artistPrimaryOf(_artist(ItemState.downloaded), canSearch: true),
        ArtistPrimary.upToDate,
      );
      expect(
        artistPrimaryOf(_artist(ItemState.unreleased), canSearch: true),
        ArtistPrimary.unreleased,
      );
    });

    test('albums downloading are counted only when they were read', () {
      expect(
        downloadingAlbumCount(
          ViewData([
            _album(1, ItemState.downloading),
            _album(2, ItemState.downloaded),
            _album(3, ItemState.downloading),
          ]),
        ),
        2,
      );
      expect(downloadingAlbumCount(const ViewLoading()), isNull);
    });
  });

  group('the artist page opens on the picture', () {
    testWidgets('the first screen at 320 dp has the name, the facts, one '
        'action and the top of the albums', (tester) async {
      useScreenSize(tester, narrowWidth, 640);
      files(0, 12);
      await screens.open(tester, _route);

      expect(find.text(_title), findsWidgets);
      expect(find.textContaining('Latest album 2008'), findsOneWidget);
      expect(find.text('Search for missing albums'), findsOneWidget);
      expect(find.text('Search automatically'), findsNothing);
      expect(_covers(), findsWidgets);
      final action = tester.getTopLeft(find.text('Search for missing albums'));
      final wall = tester.getTopLeft(_covers().first);
      expect(action.dy, lessThan(wall.dy));
      expect(wall.dy, lessThan(640));
    });

    testWidgets('a partly downloaded artist shows its state word beside the '
        'search', (tester) async {
      useScreenSize(tester, 400, 4000);
      files(5, 12);
      await screens.open(tester, _route);

      expect(find.text('Search for missing albums'), findsOneWidget);
      expect(_inHeader(find.text('Partly downloaded')), findsOneWidget);
      expect(
        _inHeader(find.byIcon(ItemState.partial.stateIcon)),
        findsOneWidget,
      );
    });

    testWidgets('an unmonitored artist with albums missing keeps the search '
        'and says Unmonitored', (tester) async {
      useScreenSize(tester, 400, 4000);
      artist()['monitored'] = false;
      files(0, 12);
      await screens.open(tester, _route);

      expect(find.text('Search for missing albums'), findsOneWidget);
      expect(_inHeader(find.text('Unmonitored')), findsOneWidget);
    });

    testWidgets('an unmonitored artist with every album downloaded offers no '
        'search and says Unmonitored', (tester) async {
      useScreenSize(tester, 400, 4000);
      artist()['monitored'] = false;
      files(0, 12);
      for (final album in server.albums) {
        album['monitored'] = true;
        (album['statistics']! as Map<String, Object?>)
          ..['trackFileCount'] = 5
          ..['trackCount'] = 5
          ..['totalTrackCount'] = 5;
      }
      await screens.open(tester, _route);

      expect(find.text('Search for missing albums'), findsNothing);
      expect(_inHeader(find.text('Unmonitored')), findsOneWidget);
    });

    testWidgets('the details come after the albums', (tester) async {
      useScreenSize(tester, narrowWidth, 4000);
      files(0, 12);
      await screens.open(tester, _route);

      expect(
        tester.getTopLeft(find.text('Details')).dy,
        greaterThan(tester.getBottomLeft(_covers().last).dy),
      );
      expect(
        tester.getTopLeft(find.text('History')).dy,
        greaterThan(tester.getTopLeft(find.text('Details')).dy),
      );
    });

    testWidgets('the details, links and history come after the albums and '
        'are not built before they are near', (tester) async {
      useScreenSize(tester, 400, 800);
      final template = byId(server.albums, 1);
      for (var id = 100; id < 300; id++) {
        server.albums.add({
          ...template,
          'id': id,
          'title': 'Album $id',
          'foreignAlbumId': 'f$id',
        });
      }
      await screens.open(tester, _route);

      expect(_covers(skipOffstage: false), findsWidgets);
      expect(find.text('Details', skipOffstage: false), findsNothing);
      expect(find.text('History', skipOffstage: false), findsNothing);
      expect(find.text('Quality profile', skipOffstage: false), findsNothing);
      await scrollTo(tester, find.text('History'));
      expect(find.text('History'), findsOneWidget);
    });

    testWidgets('an artist that is downloading says how many albums and is '
        'not a button', (tester) async {
      useScreenSize(tester, 400, 4000);
      server.queue.addAll(
        pageRecords('activity_queue')
            .where((entry) => entry['id'] == otherAlbumEntry),
      );
      makeHealthy(
        server.queue.singleWhere((entry) => entry['id'] == otherAlbumEntry),
      );
      await screens.open(tester, _route);

      expect(find.text('Downloading 1 album'), findsOneWidget);
      expect(find.byIcon(Icons.downloading), findsWidgets);
      expect(
        find.ancestor(
          of: find.text('Downloading 1 album'),
          matching: find.byType(FilledButton),
        ),
        findsNothing,
      );
      expect(find.text('Search for missing albums'), findsNothing);
    });

    testWidgets('a complete artist says Up to date with the Downloaded icon', (
      tester,
    ) async {
      useScreenSize(tester, 400, 4000);
      files(12, 12);
      await screens.open(tester, _route);

      expect(find.text('Up to date'), findsOneWidget);
      expect(find.byIcon(ItemState.downloaded.stateIcon), findsWidgets);
      expect(find.text('Search for missing albums'), findsNothing);
      expect(
        find.ancestor(
          of: find.text('Up to date'),
          matching: find.byType(FilledButton),
        ),
        findsNothing,
      );
    });

    testWidgets('the search starts the existing command', (tester) async {
      useScreenSize(tester, 400, 4000);
      files(0, 12);
      server.command = record(commandFixtures['ArtistSearch']!);
      await screens.open(tester, _route);

      await tester.tap(find.text('Search for missing albums'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();

      expect(sentBody(server.writes.single), {
        'name': 'ArtistSearch',
        'artistId': 1,
      });
      await screens.back(tester);
    });

    testWidgets('the toolbar keeps the search when the header does not offer '
        'it', (tester) async {
      useScreenSize(tester, 400, 4000);
      files(12, 12);
      await screens.open(tester, _route);

      expect(find.text('Search automatically'), findsOneWidget);
      expect(find.text('Interactive search'), findsOneWidget);
    });

    testWidgets('old data says so in words', (tester) async {
      useScreenSize(tester, 400, 4000);
      files(12, 12);
      await screens.open(tester, _route);
      await goStale(tester);

      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.text('Up to date, as last read'), findsOneWidget);
      expect(find.text('Up to date'), findsNothing);
    });

    testWidgets('old data keeps the search switched off', (tester) async {
      useScreenSize(tester, 400, 4000);
      files(0, 12);
      await screens.open(tester, _route);
      await goStale(tester);

      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Search for missing albums'),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('an artist with no picture gets the typographic header', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth, 900);
      artist()['images'] = <Object?>[];
      files(0, 12);
      await screens.open(tester, _route);

      expect(find.text('Search for missing albums'), findsOneWidget);
      expect(find.byType(TitleHeader), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TitleHeader),
          matching: find.text(_title),
        ),
        findsOneWidget,
      );
      expect(tester.getSize(find.byType(TitleHeader)).height, greaterThan(100));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the albums are a wall of covers until the list is chosen', (
      tester,
    ) async {
      useScreenSize(tester, 400, 4000);
      await screens.open(tester, _route);

      expect(_covers(), findsWidgets);
      expect(find.byType(AlbumRow), findsNothing);
    });
  });

  group('artwork', () {
    testWidgets('off shows the typographic header and asks for no image', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth, 900);
      final spy = _Spy(allowed: false);
      screens = Screens(
        server: server,
        artwork: spy,
        albumsLayout: _Unanswered(),
      );
      await screens.open(tester, _route);

      expect(spy.given, isEmpty);
      expect(
        find.descendant(
          of: find.byType(TitleHeader),
          matching: find.byType(Image),
        ),
        findsNothing,
      );
      expect(find.text(_title), findsWidgets);
    });

    testWidgets('on asks for the backdrop and, from 360 dp, the poster', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth, 900);
      final spy = _Spy(allowed: true);
      screens = Screens(
        server: server,
        artwork: spy,
        albumsLayout: _Unanswered(),
      );
      await screens.open(tester, _route);

      expect(
        spy.given.where((path) => path.contains('artist/1/fanart')),
        isNotEmpty,
      );
      expect(
        spy.given.where((path) => path.contains('artist/1/poster')),
        isEmpty,
      );
    });

    testWidgets('on a wider screen also asks for the poster', (tester) async {
      useScreenSize(tester, 400, 900);
      final spy = _Spy(allowed: true);
      screens = Screens(
        server: server,
        artwork: spy,
        albumsLayout: _Unanswered(),
      );
      await screens.open(tester, _route);

      expect(
        spy.given.where((path) => path.contains('artist/1/poster')),
        isNotEmpty,
      );
    });
  });

  group('large text at 320 dp', () {
    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [1.0, 1.25, 1.5, 1.75, 2.0, 2.25, 2.5, 2.75, 3.0]) {
        testWidgets('the header fits at ${scale * 100}% in $name', (
          tester,
        ) async {
          useScreenSize(tester, narrowWidth, 640);
          useTextScale(tester, scale);
          final handle = tester.ensureSemantics();
          files(0, 12);
          screens = Screens(server: server, albumsLayout: _Unanswered())
            ..theme = theme
            ..darkTheme = theme;
          await screens.open(tester, _route, textScale: scale);

          final action = find.widgetWithText(
            FilledButton,
            'Search for missing albums',
          );
          expect(tester.takeException(), isNull);
          expect(action, findsOneWidget);
          expectTextFits(find.text('Search for missing albums'));
          expectTextFits(find.textContaining('Latest album'));
          expect(tester.getSize(action).height, greaterThanOrEqualTo(48));
          expect(tester.getSize(action).width, lessThanOrEqualTo(narrowWidth));
          if (scale == 1.0 || scale == 3.0) {
            await expectAccessibleThroughout(
              tester,
              bothThemes: false,
              pages: 60,
            );
          }
          handle.dispose();
        });
      }
    }
  });
}
