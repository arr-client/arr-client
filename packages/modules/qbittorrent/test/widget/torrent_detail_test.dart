import 'dart:convert';
import 'dart:ui' show SemanticsAction;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qbittorrent/qbittorrent_module.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _hash = 'abcdef0000000000000000000000000000000001';

const _board = '/instances/i1/qbittorrent/torrents';

const _detail = '/instances/i1/qbittorrent/torrent?hash=$_hash';

const _secret = 'SECRETPASSKEY456';

Map<String, Object?> _torrent(String name, String state, double progress) => {
  'name': name,
  'state': state,
  'progress': progress,
  'size': 30200,
  'dlspeed': 0,
  'upspeed': 0,
  'eta': 8640000,
  'ratio': 0,
  'category': '',
  'tags': '',
  'added_on': 1795700540,
  'num_seeds': 0,
  'num_leechs': 0,
  'tracker': 'https://tracker.invalid/$_secret/announce',
  'save_path': '/home/someone/$_secret',
};

class _Server {
  final routes = <String, Answer>{};

  Map<String, Object?>? listed;

  late final FakeHttp http = FakeHttp((request) {
    if (request.path == 'api/v2/sync/maindata') {
      return json({
        'rid': 1,
        'full_update': true,
        'torrents': {
          _hash: listed ?? _torrent('Sample.Show.S01', 'uploading', 1),
        },
      });
    }
    return routes[request.path] ??
        error(const NotFound(), status: 404, body: 'Not Found');
  });

  List<String> get paths => [for (final r in http.requests) r.path];
}

Future<void> _open(
  WidgetTester tester,
  _Server server, {
  String location = _detail,
  Size size = const Size(400, 3000),
  double textScale = 1,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final instance = context(server.http, cache: FakeCache());
  final module = QbittorrentModule();
  final router = GoRouter(
    initialLocation: location,
    routes: [
      for (final screen in module.routes())
        GoRoute(
          path: '/instances/:instanceId/${screen.path}',
          builder: (context, state) => screen.builder(context, instance, {
            ...state.pathParameters,
            ...state.uri.queryParameters,
          }),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        theme: theme ?? ArrTheme.light(),
        localizationsDelegates: const [
          QbittorrentLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Answer _recorded(String version, String name) =>
    ok(fixture(version, name), type: 'application/json');

_Server _recordedServer(String version) => _Server()
  ..routes.addAll({
    'api/v2/torrents/properties': _recorded(
      version,
      'properties_complete.json',
    ),
    'api/v2/torrents/files': _recorded(version, 'files_complete.json'),
    'api/v2/torrents/trackers': _recorded(version, 'trackers_private.json'),
  });

Future<void> _tab(WidgetTester tester, String name) async {
  await tester.ensureVisible(find.widgetWithText(Tab, name));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(Tab, name));
  await tester.pumpAndSettle();
}

int _reads(_Server server, String name) =>
    server.paths.where((p) => p == 'api/v2/torrents/$name').length;

int _lists(_Server server) =>
    server.paths.where((p) => p == 'api/v2/sync/maindata').length;

Future<void> _go(WidgetTester tester, String name) async {
  await tester.tap(find.widgetWithText(Tab, name));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

String _allText(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text)))
    text.data ?? text.textSpan?.toPlainText() ?? '',
].join('\n');

String _spoken(WidgetTester tester) => [
  for (final node in tester.allWidgets.whereType<Semantics>())
    node.properties.label ?? '',
].join('\n');

void main() {
  group('opening', () {
    testWidgets('a tap on a row of the board opens that torrent', (
      tester,
    ) async {
      final server = _recordedServer('5.3.1');
      await _open(tester, server, location: _board);

      await tester.tap(find.text('Sample.Show.S01'));
      await tester.pumpAndSettle();

      expect(find.text('Torrent'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Details'), findsOneWidget);
      final read = server.http.requests.firstWhere(
        (r) => r.path == 'api/v2/torrents/properties',
      );
      expect(read.query, {
        'hash': [_hash],
      });
      expect(find.text('Transfer'), findsOneWidget);
    });

    testWidgets('the row says that it opens the details', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, _recordedServer('5.3.1'), location: _board);

      final data = tester
          .getSemantics(find.bySemanticsLabel(RegExp('Sample.Show.S01')))
          .getSemanticsData();

      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.label, contains('Seeding'));
      semantics.dispose();
    });

    testWidgets('a tab is read on first opening and again on each return', (
      tester,
    ) async {
      final server = _recordedServer('5.3.1');
      await _open(tester, server);

      for (final tab in ['Files', 'Trackers', 'Details', 'Files']) {
        await _go(tester, tab);
      }

      expect(_reads(server, 'properties'), 2);
      expect(_reads(server, 'files'), 2);
      expect(_reads(server, 'trackers'), 1);
    });

    testWidgets('a poll reads the list and only the tab on screen', (
      tester,
    ) async {
      final server = _recordedServer('5.3.1');
      await _open(tester, server);
      for (final tab in ['Files', 'Trackers']) {
        await _go(tester, tab);
      }
      final before = {
        for (final name in ['properties', 'files', 'trackers'])
          name: _reads(server, name),
        'list': _lists(server),
      };

      await tester.pump(const Duration(seconds: 4));
      await tester.pump();

      expect(_lists(server), before['list']! + 1);
      expect(_reads(server, 'trackers'), before['trackers']! + 1);
      expect(_reads(server, 'files'), before['files']);
      expect(_reads(server, 'properties'), before['properties']);

      await _go(tester, 'Files');
      final onFiles = _reads(server, 'files');
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(_reads(server, 'files'), onFiles + 1);
      expect(_reads(server, 'trackers'), before['trackers']! + 1);
      expect(_reads(server, 'properties'), before['properties']);
    });

    testWidgets('leaving the screen and coming back reads again', (
      tester,
    ) async {
      final server = _recordedServer('5.3.1');
      await _open(tester, server, location: _board);
      int reads() =>
          server.paths.where((p) => p == 'api/v2/torrents/properties').length;

      await tester.tap(find.text('Sample.Show.S01'));
      await tester.pumpAndSettle();
      expect(reads(), 1);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sample.Show.S01'));
      await tester.pumpAndSettle();

      expect(reads(), 2);
    });

    testWidgets('reads only what the tabs need', (tester) async {
      final server = _recordedServer('5.3.1');
      await _open(tester, server);

      expect(
        server.paths.toSet().difference({
          'api/v2/sync/maindata',
          'api/v2/torrents/properties',
          'api/v2/torrents/files',
          'api/v2/torrents/trackers',
        }),
        isEmpty,
      );
      for (final request in server.http.requests) {
        expect(request.method, HttpMethod.get);
        expect(request.body, isNull);
      }
    });
  });

  group('what the row leaves out', () {
    testWidgets('the header names the category and every tag', (tester) async {
      final server = _recordedServer('5.3.1')
        ..listed = {
          ..._torrent('Sample.Show.S01', 'downloading', 0.5),
          'category': 'tv',
          'tags': 'new,old',
        };
      await _open(tester, server);

      expect(find.text('Category tv'), findsOneWidget);
      expect(find.text('Tag new'), findsOneWidget);
      expect(find.text('Tag old'), findsOneWidget);
    });

    testWidgets('a long category and tags fit at 320 dp and 300% text', (
      tester,
    ) async {
      final server = _recordedServer('5.3.1')
        ..listed = {
          ..._torrent('Sample.Show.S01', 'downloading', 0.5),
          'category': 'a category with a very long name',
          'tags': 'one long tag,another long tag,a third long tag',
        };
      await _open(tester, server, size: const Size(320, 20000), textScale: 3);

      expect(find.text('Tag one long tag'), findsOneWidget);
      expectTextFits(find.byType(Text));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a header without category or tags shows none', (tester) async {
      await _open(tester, _recordedServer('5.3.1'));

      expect(find.textContaining('Category'), findsNothing);
      expect(find.textContaining('Tag '), findsNothing);
    });

    testWidgets('the category and tags are spoken with the header', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final server = _recordedServer('5.3.1')
        ..listed = {
          ..._torrent('Sample.Show.S01', 'downloading', 0.5),
          'category': 'tv',
          'tags': 'new',
        };
      await _open(tester, server);

      expect(
        find.bySemanticsLabel(RegExp(r'50%, Category tv, Tag new')),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('the details tab holds ratio, speeds, seeds, peers and the '
        'day it was added', (tester) async {
      await _open(tester, _recordedServer('5.3.1'));

      for (final label in [
        'Share ratio',
        'Speed now',
        'Average speed',
        'Seeds',
        'Peers',
        'Added',
        'Time left',
        'Size',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('a ratio above the maximum is said in words', (tester) async {
      final server = _recordedServer('5.3.1')
        ..routes['api/v2/torrents/properties'] = json({
          ...(jsonDecode(fixture('5.3.1', 'properties_complete.json'))
              as Map<String, Object?>),
          'share_ratio': -1,
        });
      await _open(tester, server);

      expect(_allText(tester), contains('Ratio above the maximum'));
    });
  });

  for (final version in ['4.4.5', '5.3.1']) {
    group('recorded $version', () {
      testWidgets('shows the facts of the torrent in words', (tester) async {
        await _open(tester, _recordedServer(version));

        final text = _allText(tester);
        expect(text, contains('Seeding'));
        expect(text, contains('Size'));
        expect(text, contains('29.5 KiB'));
        expect(text, contains('2 of 2, 16.0 KiB each'));
        expect(text, contains('Share ratio'));
        expect(text, contains('Save locations, links and tracker addresses'));
        expect(
          find.text(version == '5.3.1' ? 'Private' : 'Public'),
          version == '5.3.1' ? findsOneWidget : findsNothing,
        );
      });

      testWidgets('lists the files with progress and priority words', (
        tester,
      ) async {
        await _open(tester, _recordedServer(version));
        await _tab(tester, 'Files');

        final text = _allText(tester);
        expect(text, contains('2 files, 29.5 KiB'));
        expect(text, contains('Priority: High'));
        expect(text, contains('Priority: Normal'));
        expect(find.text('100%'), findsWidgets);
        expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
      });

      testWidgets('lists the trackers by host with a word for each state', (
        tester,
      ) async {
        await _open(tester, _recordedServer(version));
        await _tab(tester, 'Trackers');

        final text = _allText(tester);
        expect(text, contains('DHT'));
        expect(text, contains('Peer exchange'));
        expect(text, contains('Local peer discovery'));
        expect(text, contains('redacted.invalid'));
        expect(text, contains('Tracker 5, address hidden'));
        expect(text, contains('Disabled'));
        expect(text, contains('Not working'));
        expect(text, contains('Only the host of a tracker is shown'));
        expect(find.byIcon(Icons.block), findsWidgets);
        expect(find.byIcon(Icons.error_outline), findsWidgets);
        expect(text, isNot(contains('https://')));
        expect(text, isNot(contains('udp://')));
      });
    });
  }

  group('what is never shown', () {
    testWidgets('no path, link or passkey on any tab', (tester) async {
      final server = _Server()
        ..routes.addAll({
          'api/v2/torrents/properties': json({
            'total_size': 5,
            'save_path': '/home/someone/$_secret',
            'comment': 'https://tracker.invalid/$_secret',
            'created_by': 'someone@example.invalid',
            'infohash_v1': _hash,
            'name': '/home/someone/$_secret/name',
          }),
          'api/v2/torrents/files': json([
            {
              'index': 0,
              'name': '/home/someone/$_secret/Show/a.mkv',
              'size': 1,
              'progress': 1,
              'priority': 1,
            },
            {
              'index': 1,
              'name': 'Show/Extras/notes.txt',
              'size': 1,
              'progress': 0.5,
              'priority': 0,
            },
          ]),
          'api/v2/torrents/trackers': json([
            {
              'url':
                  'https://tracker.invalid/$_secret/announce?passkey=$_secret',
              'status': 4,
              'tier': 0,
              'msg':
                  'Unauthorized https://tracker.invalid/x?passkey=$_secret '
                  '192.168.1.20:6881 /home/someone/$_secret',
            },
          ]),
        });
      await _open(tester, server);
      final seen = <String>[_allText(tester), _spoken(tester)];
      await _tab(tester, 'Files');
      seen
        ..add(_allText(tester))
        ..add(_spoken(tester));
      expect(find.text('Show/Extras/notes.txt'), findsOneWidget);
      expect(find.text('a.mkv'), findsOneWidget);
      await _tab(tester, 'Trackers');
      seen
        ..add(_allText(tester))
        ..add(_spoken(tester));
      expect(find.text('tracker.invalid'), findsOneWidget);

      final everything = seen.join('\n');
      expect(everything, isNot(contains(_secret)));
      expect(everything, isNot(contains('passkey')));
      expect(everything, isNot(contains('/home')));
      expect(everything, isNot(contains('192.168')));
      expect(everything, isNot(contains('https://')));
      expect(everything, isNot(contains('example.invalid')));
    });
  });

  group('states of the screen', () {
    testWidgets('says honestly that the torrent is gone', (tester) async {
      await _open(tester, _Server());

      expect(
        find.text('This item no longer exists on the server.'),
        findsWidgets,
      );
      await _tab(tester, 'Files');
      expect(
        find.text('This item no longer exists on the server.'),
        findsOneWidget,
      );
      await _tab(tester, 'Trackers');
      expect(
        find.text('This item no longer exists on the server.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a hash of the wrong shape asks nothing', (tester) async {
      final server = _recordedServer('5.3.1');
      await _open(
        tester,
        server,
        location: '/instances/i1/qbittorrent/torrent?hash=all',
      );

      expect(
        find.text('This item no longer exists on the server.'),
        findsWidgets,
      );
      expect(server.paths.where((p) => p.contains('torrents/')), isEmpty);
    });

    testWidgets('a missing hash asks nothing', (tester) async {
      final server = _recordedServer('5.3.1');
      await _open(
        tester,
        server,
        location: '/instances/i1/qbittorrent/torrent',
      );

      expect(server.paths.where((p) => p.contains('torrents/')), isEmpty);
    });

    testWidgets('shows a failure and reads again on retry', (tester) async {
      final server = _Server()
        ..routes['api/v2/torrents/properties'] = error(const Unreachable());
      await _open(tester, server);
      expect(find.byType(FilledButton), findsOneWidget);

      server.routes['api/v2/torrents/properties'] = _recorded(
        '5.3.1',
        'properties_complete.json',
      );
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(find.text('Transfer'), findsOneWidget);
    });

    testWidgets('keeps the facts and says they are old while offline', (
      tester,
    ) async {
      final server = _recordedServer('5.3.1');
      await _open(tester, server, size: const Size(400, 800));
      server.routes['api/v2/torrents/properties'] = error(const Unreachable());

      await tester.fling(find.text('Transfer'), const Offset(0, 500), 1000);
      await tester.pumpAndSettle();

      expect(find.text('Transfer'), findsOneWidget);
      expect(server.paths.where((p) => p.endsWith('properties')).length, 2);
      expect(find.byType(StaleNotice), findsOneWidget);
    });

    testWidgets('says that a torrent has no files and no trackers', (
      tester,
    ) async {
      final server = _Server()
        ..routes.addAll({
          'api/v2/torrents/properties': _recorded(
            '5.3.1',
            'properties_complete.json',
          ),
          'api/v2/torrents/files': json(<Object?>[]),
          'api/v2/torrents/trackers': json(<Object?>[]),
        });
      await _open(tester, server);

      await _tab(tester, 'Files');
      expect(find.text('This torrent lists no files.'), findsOneWidget);
      await _tab(tester, 'Trackers');
      expect(find.text('This torrent lists no trackers.'), findsOneWidget);
    });

    testWidgets('shows a login page as a failure', (tester) async {
      final server = _Server()
        ..routes['api/v2/torrents/properties'] = ok(loginPage, type: null);
      await _open(tester, server);

      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.text('Transfer'), findsNothing);
    });

    testWidgets('colours the header by state in words and an icon', (
      tester,
    ) async {
      await _open(tester, _recordedServer('5.3.1'));

      expect(find.text('Seeding'), findsWidgets);
      expect(find.byIcon(Icons.upload), findsWidgets);
      expect(find.byType(StateAccent), findsWidgets);
    });
  });

  group('layout and access', () {
    _Server wide() => _Server()
      ..routes.addAll({
        'api/v2/torrents/properties': _recorded(
          '5.3.1',
          'properties_complete.json',
        ),
        'api/v2/torrents/files': json([
          for (var n = 0; n < 6; n++)
            {
              'index': n,
              'name':
                  'A very long folder name/another long folder name/'
                  'a very long file name number $n.mkv',
              'size': 123456789,
              'progress': n / 6,
              'priority': const [0, 1, 6, 7, -1, 9][n],
            },
        ]),
        'api/v2/torrents/trackers': json([
          for (var n = 0; n < 5; n++)
            {
              'url':
                  'https://a-tracker-with-a-rather-long-host-name-$n.invalid/'
                  'announce',
              'status': n,
              'tier': n,
              'num_peers': 12,
              'num_seeds': 34,
              'num_leeches': 56,
              'num_downloaded': 78,
              'msg': 'The tracker says something rather long about it',
            },
        ]),
      });

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        for (final tab in ['Details', 'Files', 'Trackers']) {
          testWidgets('fits 320 dp at $scale x text, $tab, $name theme', (
            tester,
          ) async {
            final semantics = tester.ensureSemantics();
            await _open(
              tester,
              wide(),
              size: const Size(320, 640),
              textScale: scale,
              theme: theme,
            );
            if (tab != 'Details') await _tab(tester, tab);

            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            expect(tester.takeException(), isNull);
            semantics.dispose();
          });
        }
      }
    }

    testWidgets('no text is cut at 320 dp and 300% text', (tester) async {
      final server = wide();
      await _open(tester, server, size: const Size(320, 20000), textScale: 3);
      expectTextFits(find.byType(Text));
      await _tab(tester, 'Files');
      expectTextFits(find.byType(Text));
      await _tab(tester, 'Trackers');
      expectTextFits(find.byType(Text));
      expect(tester.takeException(), isNull);
    });

    testWidgets('files show a word for every priority', (tester) async {
      await _open(tester, wide());
      await _tab(tester, 'Files');

      for (final word in [
        'Skipped',
        'Normal',
        'High',
        'Maximal',
        'Mixed',
        'Unknown',
      ]) {
        expect(find.text('Priority: $word'), findsOneWidget, reason: word);
      }
    });

    testWidgets('trackers show a word for every status', (tester) async {
      await _open(tester, wide());
      await _tab(tester, 'Trackers');

      for (final word in [
        'Disabled',
        'Not contacted',
        'Working',
        'Updating',
        'Not working',
      ]) {
        expect(find.text(word), findsWidgets, reason: word);
      }
    });
  });
}
