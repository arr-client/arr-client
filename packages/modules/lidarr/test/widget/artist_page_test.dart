import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/screens/album_filter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

const _route = ModuleRoute(instanceId: instanceId, path: 'lidarr/artists/1');

class _Browser extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <String>[];
  var works = true;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return works;
  }
}

_Browser _browser() {
  final browser = _Browser();
  final before = UrlLauncherPlatform.instance;
  UrlLauncherPlatform.instance = browser;
  addTearDown(() => UrlLauncherPlatform.instance = before);
  return browser;
}

class _NoSuchPicture implements ArtworkLoader {
  final asked = <MediaImage>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    return const AssetImage('no-such-picture');
  }
}

class _Server extends FakeLidarr {
  Completer<void>? hold;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final monitoring =
        request.method == HttpMethod.put &&
        request.path == 'api/v1/album/monitor';
    if (monitoring) await hold?.future;
    final answer = await super.send(request);
    if (monitoring && answer is Ok && writeAnswer == null) {
      final body = sentBody(request)! as Map<String, Object?>;
      for (final id in body['albumIds']! as List<Object?>) {
        byId(albums, id! as int)['monitored'] = body['monitored'];
      }
    }
    return answer;
  }
}

void _phone(WidgetTester tester, [Size size = const Size(400, 4000)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  late _Server server;
  late Screens screens;

  setUp(() {
    server = named(_Server()) as _Server;
    keepQueue(server, const {});
    byId(server.artists, 1)['artistType'] = 'Group';
    screens = Screens(server: server);
  });

  String name(ServiceRequest request) =>
      '${request.method.name} ${request.path.replaceFirst('api/v1/', '')}';

  List<String> written() => [
    for (final request in server.writes) name(request),
  ];

  int count(String request) =>
      server.requests.where((sent) => name(sent) == request).length;

  Finder monitorSwitch(String album) => find.bySemanticsLabel('Monitor $album');

  Finder searchButton(String album) => find.byTooltip('Search for $album');

  Matcher switchLike({required bool on, required bool enabled}) => isSemantics(
    hasToggledState: true,
    isToggled: on,
    hasEnabledState: true,
    isEnabled: enabled,
  );

  testWidgets('an artist with no listed image keeps the placeholder when the '
      'server has no poster', (tester) async {
    _phone(tester);
    byId(server.artists, 1)['images'] = <Object?>[];
    final artwork = _NoSuchPicture();
    screens = Screens(server: server, artwork: artwork);

    await screens.open(tester, _route);

    expect(
      {
        for (final image in artwork.asked)
          if (image.type == MediaImageType.poster) image.instancePath,
      },
      {'api/v1/mediacover/artist/1/poster.jpg'},
    );
    expect(find.byIcon(Icons.person_outline), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('the facts of the artist page', () {
    testWidgets('name the type, status, genres, rating, next and last album', (
      tester,
    ) async {
      _phone(tester);
      byId(server.artists, 1)['genres'] = ['Trip hop', 'Electronic'];
      byId(server.artists, 1)['nextAlbum'] = {
        'title': 'Coming Soon',
        'releaseDate': '2031-05-20T00:00:00Z',
      };
      byId(server.artists, 1)['lastAlbum'] = {
        'title': 'Third',
        'releaseDate': '2008-04-08T00:00:00Z',
      };
      byId(server.artists, 1)['ratings'] = {'votes': 22, 'value': 9.1};
      await screens.open(tester, _route);

      for (final fact in [
        'Type',
        'Group',
        'Status',
        'Continuing',
        'Genres',
        'Trip hop, Electronic',
        'Rating',
        '9.1 out of 10, 22 votes',
        'Next album',
        'Last album',
      ]) {
        expect(find.text(fact), findsOneWidget, reason: fact);
      }
      expect(find.textContaining('Coming Soon, '), findsOneWidget);
      expect(find.textContaining('2031'), findsOneWidget);
      expect(find.textContaining('Third, '), findsOneWidget);
      expect(find.textContaining('2008'), findsWidgets);
    });

    testWidgets('say Ended for an artist that has ended', (tester) async {
      _phone(tester);
      byId(server.artists, 1)['status'] = 'ended';
      await screens.open(tester, _route);

      expect(find.text('Ended'), findsOneWidget);
      expect(find.text('Continuing'), findsNothing);
    });

    testWidgets('leave out what the server omits', (tester) async {
      _phone(tester);
      final raw = byId(server.artists, 1)
        ..remove('artistType')
        ..remove('status')
        ..remove('genres')
        ..remove('ratings')
        ..remove('links')
        ..remove('lastAlbum')
        ..remove('nextAlbum');
      await screens.open(tester, _route);

      for (final fact in [
        'Type',
        'Status',
        'Genres',
        'Rating',
        'Next album',
        'Last album',
        'Links',
      ]) {
        expect(find.text(fact), findsNothing, reason: fact);
      }
      expect(find.text('Quality profile'), findsOneWidget);
      expect(raw['artistName'], 'The Artist');
    });

    testWidgets('a rating without votes is said without them', (tester) async {
      _phone(tester);
      byId(server.artists, 1)['ratings'] = {'value': 7.25};
      await screens.open(tester, _route);

      expect(find.text('7.3 out of 10'), findsOneWidget);
    });
  });

  group('the links of the artist page', () {
    testWidgets('open the other sites in the browser', (tester) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      final browser = _browser();
      byId(server.artists, 1)['links'] = [
        {'name': 'discogs', 'url': 'https://www.discogs.com/artist/2774'},
        {'name': 'allmusic', 'url': 'https://www.allmusic.com/artist/x'},
        {'name': 'script', 'url': 'javascript:alert(1)'},
      ];
      await screens.open(tester, _route);

      expect(find.text('Links'), findsOneWidget);
      expect(find.text('script'), findsNothing);
      expect(
        find.bySemanticsLabel('Open discogs in the browser'),
        findsOneWidget,
      );
      await tester.tap(find.text('discogs'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('allmusic'));
      await tester.pumpAndSettle();

      expect(browser.opened, [
        'https://www.discogs.com/artist/2774',
        'https://www.allmusic.com/artist/x',
      ]);
      handle.dispose();
    });

    testWidgets('say so when a page cannot be opened', (tester) async {
      _phone(tester);
      final browser = _browser()..works = false;
      byId(server.artists, 1)['links'] = [
        {'name': 'discogs', 'url': 'https://www.discogs.com/artist/2774'},
      ];
      await screens.open(tester, _route);

      await tester.tap(find.text('discogs'));
      await tester.pumpAndSettle();

      expect(browser.opened, hasLength(1));
      expect(
        find.text(
          'The page https://www.discogs.com/artist/2774 could not be opened',
        ),
        findsOneWidget,
      );
    });
  });

  group('many links of the artist page', () {
    List<Map<String, Object?>> many(int count) => [
      for (var i = 1; i <= count; i++)
        {'name': 'site$i', 'url': 'https://site$i.example/artist'},
    ];

    testWidgets('are behind one button, and every one is reachable', (
      tester,
    ) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      final browser = _browser();
      byId(server.artists, 1)['links'] = many(37);
      await screens.open(tester, _route);

      expect(find.byIcon(Icons.open_in_new), findsNothing);
      final show = find.bySemanticsLabel('Show 37 links');
      expect(
        tester.getSemantics(show),
        isSemantics(isButton: true, isExpanded: false, hasTapAction: true),
      );
      expect(tester.getSize(show).height, greaterThanOrEqualTo(48));

      await tester.tap(show);
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.open_in_new), findsNWidgets(37));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Hide links')),
        isSemantics(isButton: true, isExpanded: true),
      );
      for (var i = 1; i <= 37; i++) {
        final link = find.bySemanticsLabel('Open site$i in the browser');
        expect(link, findsOneWidget, reason: 'site$i');
        expect(tester.getSize(link).height, greaterThanOrEqualTo(48));
      }
      await tester.tap(find.text('site37'));
      await tester.pumpAndSettle();
      expect(browser.opened, ['https://site37.example/artist']);

      await tester.tap(find.text('Hide links'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.open_in_new), findsNothing);
      handle.dispose();
    });

    testWidgets('leave the albums right below the one button', (tester) async {
      _phone(tester);
      byId(server.artists, 1)['links'] = many(61);
      await screens.open(tester, _route);

      final button = tester.getBottomLeft(find.text('Show 61 links')).dy;
      final album = tester.getTopLeft(find.text('First')).dy;
      final chips = tester.getSize(find.byType(AlbumFilterBar)).height;
      expect(album - button - chips, lessThan(300));
    });

    testWidgets('stay open after the page is scrolled away and back', (
      tester,
    ) async {
      _phone(tester, const Size(400, 600));
      byId(server.artists, 1)['links'] = many(12);
      await screens.open(tester, _route);
      await scrollTo(tester, find.text('Show 12 links'));
      await tester.tap(find.text('Show 12 links'));
      await tester.pumpAndSettle();

      final scrollable = find.byType(Scrollable).last;
      final position = tester.state<ScrollableState>(scrollable).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      position.jumpTo(0);
      await tester.pumpAndSettle();

      await scrollTo(tester, find.text('Hide links'));
      expect(find.text('Hide links'), findsOneWidget);
    });

    testWidgets('are shown at once when there are six', (tester) async {
      _phone(tester);
      byId(server.artists, 1)['links'] = many(6);
      await screens.open(tester, _route);

      expect(find.byIcon(Icons.open_in_new), findsNWidgets(6));
      expect(find.textContaining('Show 6'), findsNothing);
    });

    testWidgets('with one name are told apart by site, then by number', (
      tester,
    ) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      final browser = _browser();
      byId(server.artists, 1)['links'] = [
        {'name': 'archive', 'url': 'https://web.archive.org/a'},
        {'name': 'archive', 'url': 'https://www.archive.example/b'},
        {'name': 'qobuz', 'url': 'https://www.qobuz.com/fr-fr/c'},
        {'name': 'qobuz', 'url': 'https://www.qobuz.com/us-en/d'},
        {'name': 'discogs', 'url': 'https://www.discogs.com/e'},
      ];
      await screens.open(tester, _route);

      for (final label in [
        'archive (web.archive.org)',
        'archive (archive.example)',
        'qobuz (qobuz.com) 1',
        'qobuz (qobuz.com) 2',
        'discogs',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
        expect(
          find.bySemanticsLabel('Open $label in the browser'),
          findsOneWidget,
          reason: label,
        );
      }
      await tester.tap(find.text('qobuz (qobuz.com) 2'));
      await tester.pumpAndSettle();
      expect(browser.opened, ['https://www.qobuz.com/us-en/d']);
      handle.dispose();
    });

    for (final (label, trueBlack) in [
      ('light and dark', false),
      ('true black', true),
    ]) {
      testWidgets('fit and are reachable at 320 dp and 200% in $label', (
        tester,
      ) async {
        useScreenSize(tester, narrowWidth, 640);
        useTextScale(tester, largestTextScale);
        final handle = tester.ensureSemantics();
        byId(server.artists, 1)['links'] = [
          ...many(7),
          {'name': 'archive', 'url': 'https://web.archive.org/a'},
          {'name': 'archive', 'url': 'https://web.archive.org/b'},
        ];
        if (trueBlack) {
          screens.darkTheme = ArrTheme.dark(trueBlack: true);
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        await screens.open(tester, _route, textScale: 2);
        await scrollTo(tester, find.text('Show 9 links'));
        expectTextFits(find.text('Show 9 links'));
        await tester.tap(find.text('Show 9 links'));
        await tester.pumpAndSettle();
        await scrollTo(tester, find.text('archive (web.archive.org) 2'));

        expect(tester.takeException(), isNull);
        expectTextFits(find.text('archive (web.archive.org) 2'));
        await expectAccessibleThroughout(
          tester,
          bothThemes: !trueBlack,
          pages: 80,
        );
        handle.dispose();
      });
    }
  });

  group('an album row', () {
    testWidgets('names the secondary types, the release date, the tracks and '
        'the state', (tester) async {
      _phone(tester);
      byId(server.albums, 1)['secondaryTypes'] = ['Live'];
      byId(server.albums, 2)['secondaryTypes'] = ['Compilation', 'Remix'];
      await screens.open(tester, _route);

      expect(find.text('Live'), findsOneWidget);
      expect(find.text('Compilation, Remix'), findsOneWidget);
      expect(find.text('3 of 11 tracks'), findsOneWidget);
      expect(find.text('12 of 12 tracks'), findsOneWidget);
      expect(find.text('0 of 23 tracks'), findsOneWidget);
      expect(find.textContaining('Released '), findsNWidgets(3));
      expect(find.textContaining('1997'), findsOneWidget);
      expect(find.text('Partly downloaded'), findsNWidgets(2));
      expect(find.text('Downloaded'), findsOneWidget);
      expect(find.text('Missing'), findsOneWidget);
    });

    testWidgets('names an album that is downloading in purple with its icon', (
      tester,
    ) async {
      _phone(tester);
      server.queue.addAll(
        pageRecords('activity_queue')
            .where((entry) => entry['id'] == otherAlbumEntry),
      );
      makeHealthy(
        server.queue.singleWhere((entry) => entry['id'] == otherAlbumEntry),
      );
      await screens.open(tester, _route);

      expect(find.text('Downloading'), findsNWidgets(2));
      expect(find.text('Downloading 1 album'), findsOneWidget);
      expect(find.byIcon(Icons.downloading), findsNWidgets(3));
    });

    testWidgets('says how many tracks an album that wants none has', (
      tester,
    ) async {
      _phone(tester);
      final album = byId(server.albums, 3);
      album['monitored'] = false;
      (album['statistics']! as Map<String, Object?>)
        ..['trackCount'] = 0
        ..['trackFileCount'] = 0;
      await screens.open(tester, _route);

      expect(find.text('23 tracks, none wanted'), findsOneWidget);
      expect(find.text('Unmonitored'), findsWidgets);
    });

    testWidgets('states are in words and icons for every album', (
      tester,
    ) async {
      _phone(tester);
      await screens.open(tester, _route);

      for (final icon in [
        Icons.incomplete_circle,
        Icons.check_circle,
        Icons.error_outline,
      ]) {
        expect(find.byIcon(icon), findsWidgets, reason: '$icon');
      }
    });

    testWidgets('has a switch and a search button for each album', (
      tester,
    ) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      await screens.open(tester, _route);

      for (final album in ['First', 'Second', 'Third']) {
        expect(monitorSwitch(album), findsOneWidget, reason: album);
        expect(searchButton(album), findsOneWidget, reason: album);
      }
      handle.dispose();
    });
  });

  group('the switch of a row', () {
    testWidgets('monitors one album, writes it on its own and reads again', (
      tester,
    ) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      await screens.open(tester, _route);
      final reads = count('get album');

      await tester.tap(monitorSwitch('Second'));
      await tester.pumpAndSettle();

      expect(written(), ['put album/monitor']);
      expect(sentBody(server.writes.single), {
        'albumIds': [2],
        'monitored': false,
      });
      expect(find.text('The album is no longer monitored'), findsOneWidget);
      expect(count('get album'), reads + 1);
      expect(byId(server.albums, 1)['monitored'], isTrue);
      handle.dispose();
    });

    testWidgets('is busy before the server answers, so a second tap sends '
        'nothing', (tester) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      server.hold = Completer<void>();
      await screens.open(tester, _route);

      await tester.tap(monitorSwitch('Second'));
      await tester.tap(monitorSwitch('Second'));
      await tester.pump();
      expect(
        tester.getSemantics(monitorSwitch('Second')),
        switchLike(on: false, enabled: false),
      );
      server.hold!.complete();
      await tester.pumpAndSettle();

      expect(written(), ['put album/monitor']);
      handle.dispose();
    });

    testWidgets('shows the new value while the server is writing', (
      tester,
    ) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      server.hold = Completer<void>();
      await screens.open(tester, _route);

      await tester.tap(monitorSwitch('Second'));
      await tester.pump();

      expect(
        tester.getSemantics(monitorSwitch('Second')),
        switchLike(on: false, enabled: false),
      );
      server.hold!.complete();
      await tester.pumpAndSettle();
      handle.dispose();
    });

    testWidgets('goes back and says why when the server refuses', (
      tester,
    ) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      server.writeAnswer = FakeLidarr.body(
        '{"message":"Nope"}',
        status: 400,
        write: true,
      );
      await screens.open(tester, _route);
      final reads = count('get album');

      await tester.tap(monitorSwitch('Second'));
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(monitorSwitch('Second')),
        switchLike(on: true, enabled: true),
      );
      expect(find.text('The album is no longer monitored'), findsNothing);
      expect(count('get album'), reads);
      handle.dispose();
    });

    for (final monitored in [true, false]) {
      testWidgets(
        'goes back to ${monitored ? 'on' : 'off'} when refused during '
        'the first scan',
        (tester) async {
          _phone(tester);
          final handle = tester.ensureSemantics();
          byId(server.albums, 2)['monitored'] = monitored;
          byId(server.artists, 1)['addOptions'] = records('artist_scanning')
              .single['addOptions'];
          server.commandList = records('command_artist_scanning');
          (server.commandList.single['body']!
              as Map<String, Object?>)['artistIds'] = [
            1,
          ];
          await screens.open(tester, _route);

          await tester.tap(monitorSwitch('Second'));
          await tester.pumpAndSettle();

          expect(find.textContaining('still scanning'), findsOneWidget);
          expect(
            tester.getSemantics(monitorSwitch('Second')),
            switchLike(on: monitored, enabled: true),
          );
          expect(written(), isEmpty);
          handle.dispose();
        },
      );
    }

    testWidgets('reads again when the outcome is not known', (tester) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      server.writeAnswer = FakeLidarr.body('', status: 504, write: true);
      await screens.open(tester, _route);
      final reads = count('get album');

      await tester.tap(monitorSwitch('Second'));
      await tester.pumpAndSettle();

      expect(count('get album'), reads + 1);
      expect(
        tester.getSemantics(monitorSwitch('Second')),
        switchLike(on: true, enabled: true),
      );
      handle.dispose();
    });

    testWidgets('is off while the saved copy is shown', (tester) async {
      _phone(tester);
      final handle = tester.ensureSemantics();
      await screens.open(tester, _route);
      server.goOffline();
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 300));
      await tester.pump();
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(monitorSwitch('Second')),
        switchLike(on: true, enabled: false),
      );
      handle.dispose();
    });
  });

  group('the search button of a row', () {
    testWidgets('asks first and then searches for that album', (tester) async {
      _phone(tester);
      await screens.open(tester, _route);

      await tester.tap(searchButton('Second'));
      await tester.pumpAndSettle();
      expect(find.text('Search for Second?'), findsOneWidget);
      expect(find.text('The Artist, Second'), findsOneWidget);
      expect(
        find.text(
          'The server searches its indexers for this album and may grab a '
          'release.',
        ),
        findsOneWidget,
      );
      expect(server.writes, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'Search'));
      await tester.pumpAndSettle();

      expect(written(), ['post command']);
      expect(sentBody(server.writes.single), {
        'name': 'AlbumSearch',
        'albumIds': [2],
      });
      expect(find.text('Search started'), findsOneWidget);
    });

    testWidgets('sends nothing when it is cancelled', (tester) async {
      _phone(tester);
      await screens.open(tester, _route);

      await tester.tap(searchButton('First'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
      expect(find.text('Search for First?'), findsNothing);
      await tester.tap(searchButton('First'));
      await tester.pumpAndSettle();
      expect(find.text('Search for First?'), findsOneWidget);
    });

    testWidgets('opens one question, however often it is tapped', (
      tester,
    ) async {
      _phone(tester);
      await screens.open(tester, _route);

      final press = tester
          .widget<IconButton>(find.byKey(const ValueKey('album-search-3')))
          .onPressed!;
      press();
      press();
      await tester.pumpAndSettle();

      expect(find.text('Search for Third?'), findsOneWidget);
      expect(find.byType(AlertDialog, skipOffstage: false), findsOneWidget);
    });

    testWidgets('says why when the server refuses', (tester) async {
      _phone(tester);
      server.writeAnswer = FakeLidarr.body(
        '{"message":"Busy"}',
        status: 500,
        write: true,
      );
      await screens.open(tester, _route);

      await tester.tap(searchButton('Second'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Search'));
      await tester.pumpAndSettle();

      expect(find.text('Search started'), findsNothing);
      expect(find.textContaining('500'), findsWidgets);
    });
  });

  group('the page at 320 dp and twice the text size', () {
    Future<void> fill() async {
      byId(server.artists, 1)['genres'] = ['Trip hop', 'Electronic'];
      byId(server.artists, 1)['ratings'] = {'votes': 22, 'value': 9.1};
      byId(server.artists, 1)['nextAlbum'] = {
        'title': 'A Long Title That Wraps At Large Text',
        'releaseDate': '2031-05-20T00:00:00Z',
      };
      byId(server.artists, 1)['links'] = [
        {'name': 'musicbrainz', 'url': 'https://musicbrainz.org/artist/x'},
        {'name': 'discogs', 'url': 'https://www.discogs.com/artist/2774'},
        {'name': 'allmusic', 'url': 'https://www.allmusic.com/artist/x'},
      ];
      byId(server.albums, 1)['secondaryTypes'] = ['Live', 'Compilation'];
      byId(server.albums, 1)['title'] =
          'An album whose title is long enough to wrap';
    }

    for (final (label, trueBlack) in [
      ('light and dark', false),
      ('true black', true),
    ]) {
      testWidgets('is readable and reachable in $label', (tester) async {
        useScreenSize(tester, narrowWidth, 640);
        useTextScale(tester, largestTextScale);
        final handle = tester.ensureSemantics();
        await fill();
        if (trueBlack) {
          screens.darkTheme = ArrTheme.dark(trueBlack: true);
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        await screens.open(tester, _route, textScale: 2);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
        handle.dispose();
      });
    }
  });
}
