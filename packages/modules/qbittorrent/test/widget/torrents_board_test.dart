import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qbittorrent/qbittorrent_module.dart';
import 'package:qbittorrent/src/screens/torrent_row.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _location = '/instances/i1/qbittorrent/torrents';

String _hash(int n) => 'abcdef${'$n'.padLeft(34, '0')}';

Map<String, Object?> _torrent(
  String name,
  String state, {
  double progress = 0,
  int size = 1048576,
  Map<String, Object?> more = const {},
}) => {
  'name': name,
  'state': state,
  'progress': progress,
  'size': size,
  'dlspeed': 0,
  'upspeed': 0,
  'eta': 8640000,
  'ratio': 0,
  'category': '',
  'tags': '',
  'added_on': 1795700540,
  'num_seeds': 0,
  'num_leechs': 0,
  ...more,
};

Map<String, Object?> _full(
  List<Map<String, Object?>> torrents, {
  int rid = 1,
}) => {
  'rid': rid,
  'full_update': true,
  'torrents': {
    for (final (index, torrent) in torrents.indexed) _hash(index + 1): torrent,
  },
};

class _Server {
  _Server(this.answer);

  _Server.fixture(String version) : answer = ((_) => json(maindata(version)));

  Answer Function(int rid) answer;

  final rids = <int>[];

  late final FakeHttp http = FakeHttp((request) {
    rids.add(int.parse(request.query['rid']!.single));
    return answer(rids.last);
  });
}

Future<void> _open(
  WidgetTester tester,
  _Server server, {
  FakeCache? cache,
  Size size = const Size(400, 3000),
  double textScale = 1,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final instance = context(server.http, cache: cache ?? FakeCache());
  final module = QbittorrentModule();
  final router = GoRouter(
    initialLocation: _location,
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

StateTone? _toneOf(WidgetTester tester, String name) => tester
    .widget<StateAccent>(
      find.ancestor(of: find.text(name), matching: find.byType(StateAccent)),
    )
    .tone;

Finder _inRow(String name, Finder matching) => find.descendant(
  of: find.ancestor(of: find.text(name), matching: find.byType(StateAccent)),
  matching: matching,
);

List<String> _order(WidgetTester tester, List<String> names) {
  final found = [
    for (final name in names)
      if (find.text(name).evaluate().isNotEmpty)
        (name, tester.getTopLeft(find.text(name)).dy),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (name, _) in found) name];
}

void main() {
  group('state of a row', () {
    final cases =
        <(String, String, IconData, StateTone Function(ItemStateColors))>[
          (
            'downloading',
            'Downloading',
            Icons.downloading,
            (c) => c.downloading,
          ),
          (
            'metaDL',
            'Getting metadata',
            Icons.cloud_sync_outlined,
            (c) => c.downloading,
          ),
          (
            'stalledDL',
            'Stalled',
            Icons.hourglass_empty,
            (c) => c.needsAttention,
          ),
          ('queuedDL', 'Queued', Icons.low_priority, (c) => c.needsAttention),
          (
            'pausedDL',
            'Paused',
            Icons.pause_circle_outline,
            (c) => c.needsAttention,
          ),
          (
            'stoppedDL',
            'Stopped',
            Icons.stop_circle_outlined,
            (c) => c.needsAttention,
          ),
          (
            'queuedUP',
            'Completed, queued',
            Icons.check_circle,
            (c) => c.downloaded,
          ),
          (
            'pausedUP',
            'Completed, paused',
            Icons.check_circle,
            (c) => c.downloaded,
          ),
          (
            'stoppedUP',
            'Completed, stopped',
            Icons.check_circle,
            (c) => c.downloaded,
          ),
          ('uploading', 'Seeding', Icons.upload, (c) => c.downloaded),
          ('forcedUP', 'Seeding', Icons.upload, (c) => c.downloaded),
          ('stalledUP', 'Seeding, idle', Icons.upload, (c) => c.downloaded),
          (
            'checkingUP',
            'Checking',
            Icons.fact_check_outlined,
            (c) => c.unmonitored,
          ),
          ('allocating', 'Allocating', Icons.storage, (c) => c.unmonitored),
          (
            'moving',
            'Moving',
            Icons.drive_file_move_outlined,
            (c) => c.unmonitored,
          ),
          ('error', 'Error', Icons.error_outline, (c) => c.missing),
          (
            'missingFiles',
            'Missing files',
            Icons.folder_off_outlined,
            (c) => c.missing,
          ),
          (
            'someFutureState',
            'Unknown state: someFutureState',
            Icons.help_outline,
            (c) => c.unmonitored,
          ),
        ];
    for (final (wire, word, icon, tone) in cases) {
      testWidgets('$wire says "$word" with its icon and colour', (
        tester,
      ) async {
        final server = _Server((_) => json(_full([_torrent('Row one', wire)])));
        await _open(tester, server);

        expect(_inRow('Row one', find.text(word)), findsWidgets);
        expect(_inRow('Row one', find.byIcon(icon)), findsWidgets);
        expect(
          _toneOf(tester, 'Row one'),
          tone(ItemStateColors.ofContext(tester.element(find.text('Row one')))),
        );
      });
    }

    testWidgets('the state words of 4.4 and 5.x differ and group together', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final server = _Server(
        (_) => json(
          _full([
            _torrent('Old paused', 'pausedDL'),
            _torrent('New stopped', 'stoppedDL'),
          ]),
        ),
      );
      await _open(tester, server);

      expect(_inRow('Old paused', find.text('Paused')), findsWidgets);
      expect(_inRow('New stopped', find.text('Stopped')), findsWidgets);
      expect(find.bySemanticsLabel('Paused or stopped: 2'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Paused 2'), findsOneWidget);
      semantics.dispose();
    });
  });

  for (final version in ['4.4.5', '5.3.1']) {
    group('recorded list of $version', () {
      testWidgets('shows every torrent with its state word', (tester) async {
        await _open(tester, _Server.fixture(version));

        final recorded = maindata(version)['torrents']! as Map<String, Object?>;
        expect(find.byType(StateAccent), findsNWidgets(recorded.length));
        final stopWord = version == '4.4.5' ? 'Paused' : 'Stopped';
        expect(find.text(stopWord), findsWidgets);
        expect(
          find.text(version == '4.4.5' ? 'Stopped' : 'Paused'),
          findsNothing,
        );
        expect(find.text('Error'), findsWidgets);
        expect(find.text('8 torrents'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('merges the partial answer after a refresh', (tester) async {
        final server = _Server(
          (rid) => rid == 0
              ? json(maindata(version))
              : json(maindata(version, 'maindata_partial.json')),
        );
        await _open(tester, server);
        expect(find.text('8 torrents'), findsOneWidget);

        await tester.tap(find.text('Refresh'));
        await tester.pumpAndSettle();

        expect(server.rids, [0, maindata(version)['rid']]);
        expect(find.text('7 torrents'), findsOneWidget);
      });

      testWidgets('replaces the list on a full update with a wrong rid', (
        tester,
      ) async {
        final server = _Server(
          (rid) => rid == 0
              ? json(maindata(version))
              : json(maindata(version, 'maindata_wrong_rid.json')),
        );
        await _open(tester, server);

        await tester.tap(find.text('Refresh'));
        await tester.pumpAndSettle();

        expect(find.text('7 torrents'), findsOneWidget);
        expect(find.byType(StateAccent), findsNWidgets(7));
      });
    });
  }

  group('summary and filters', () {
    final torrents = [
      _torrent(
        'Alpha show',
        'downloading',
        progress: 0.5,
        size: 5000,
        more: {'category': 'tv', 'tags': 'new', 'added_on': 300},
      ),
      _torrent(
        'Bravo film',
        'stalledDL',
        progress: 0.9,
        size: 9000,
        more: {'category': 'movies', 'added_on': 200},
      ),
      _torrent(
        'Café Ünïcode',
        'pausedUP',
        progress: 1,
        size: 100,
        more: {'tags': 'new,old', 'upspeed': 5000, 'added_on': 100},
      ),
      _torrent('Delta', 'error', progress: 0.1, size: 7000),
      _torrent('Echo', 'seedingNothing', size: 1),
    ];
    Future<_Server> open(WidgetTester tester, {FakeCache? cache}) async {
      final server = _Server((_) => json(_full(torrents)));
      await _open(tester, server, cache: cache);
      return server;
    }

    testWidgets('counts every group of the loaded torrents', (tester) async {
      await open(tester);

      expect(find.widgetWithText(FilterChip, 'All 5'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Downloading 1'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Completed 1'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Paused 0'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Stalled 1'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Error 1'), findsOneWidget);
    });

    testWidgets('a chip shows only that group, and again shows all', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(find.widgetWithText(FilterChip, 'Stalled 1'));
      await tester.pumpAndSettle();

      expect(find.text('Bravo film'), findsOneWidget);
      expect(find.text('Alpha show'), findsNothing);
      expect(find.text('Showing 1 of 5 torrents'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'Stalled 1'));
      await tester.pumpAndSettle();

      expect(find.text('5 torrents'), findsOneWidget);
    });

    testWidgets('a chip says its word and count to a screen reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await open(tester);

      expect(find.bySemanticsLabel('Error: 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Paused or stopped: 0'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('sorts by name, added, progress, speed and size', (
      tester,
    ) async {
      await open(tester);
      const names = ['Alpha show', 'Bravo film', 'Café Ünïcode', 'Delta'];

      expect(_order(tester, names), names);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Added'));
      await tester.pumpAndSettle();
      expect(_order(tester, names), [
        'Delta',
        'Alpha show',
        'Bravo film',
        'Café Ünïcode',
      ]);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Progress'));
      await tester.pumpAndSettle();
      expect(_order(tester, names), [
        'Café Ünïcode',
        'Bravo film',
        'Alpha show',
        'Delta',
      ]);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Speed'));
      await tester.pumpAndSettle();
      expect(_order(tester, names).first, 'Café Ünïcode');

      await tester.tap(find.widgetWithText(ChoiceChip, 'Size'));
      await tester.pumpAndSettle();
      expect(_order(tester, names), [
        'Bravo film',
        'Delta',
        'Alpha show',
        'Café Ünïcode',
      ]);
    });

    testWidgets('finds a name without regard to accents or case', (
      tester,
    ) async {
      await open(tester);

      await tester.enterText(find.byType(TextField), 'CAFE unicode');
      await tester.pumpAndSettle();

      expect(find.text('Café Ünïcode'), findsOneWidget);
      expect(find.text('Alpha show'), findsNothing);
      expect(find.text('Showing 1 of 5 torrents'), findsOneWidget);
    });

    testWidgets('filters by category and by tag', (tester) async {
      await open(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'movies'));
      await tester.pumpAndSettle();
      expect(find.text('Bravo film'), findsOneWidget);
      expect(find.text('Alpha show'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Any category'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'old'));
      await tester.pumpAndSettle();
      expect(find.text('Café Ünïcode'), findsOneWidget);
      expect(find.text('Alpha show'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'new'));
      await tester.pumpAndSettle();
      expect(find.text('Café Ünïcode'), findsOneWidget);
      expect(find.text('Alpha show'), findsOneWidget);
    });

    testWidgets('says when nothing matches and clears the filters', (
      tester,
    ) async {
      await open(tester);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();

      expect(
        find.text('Nothing matches. Try another word or clear the filters.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Show every torrent'));
      await tester.pumpAndSettle();

      expect(find.text('5 torrents'), findsOneWidget);
      expect(find.byType(StateAccent), findsNWidgets(5));
    });

    testWidgets('keeps the sort and the filters in the cache', (tester) async {
      final cache = FakeCache();
      await open(tester, cache: cache);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Size'));
      await tester.tap(find.widgetWithText(FilterChip, 'Error 1'));
      await tester.pumpAndSettle();

      expect(jsonDecode(cache.documents['qbittorrent.torrents.view']!.value), {
        'sort': 'size',
        'group': 'error',
        'category': null,
        'tag': null,
      });
    });

    testWidgets('opens on the saved filter', (tester) async {
      final cache = FakeCache();
      cache.documents['qbittorrent.torrents.view'] = Cached(
        jsonEncode({'sort': 'size', 'group': 'error'}),
        fetchedAt: DateTime.utc(2026),
      );
      await open(tester, cache: cache);

      expect(find.text('Delta'), findsOneWidget);
      expect(find.text('Alpha show'), findsNothing);
      expect(find.text('Showing 1 of 5 torrents'), findsOneWidget);
    });

    testWidgets('leaves category, tags, ratio and up speed to the torrent '
        'screen', (tester) async {
      await open(tester);

      expect(_inRow('Alpha show', find.text('50%')), findsOneWidget);
      expect(_inRow('Alpha show', find.text('Category tv')), findsNothing);
      expect(_inRow('Alpha show', find.text('Tag new')), findsNothing);
      expect(_inRow('Alpha show', find.text('Ratio 0.00')), findsNothing);
      expect(_inRow('Café Ünïcode', find.textContaining('Up ')), findsNothing);
      expect(_inRow('Café Ünïcode', find.textContaining('Tag ')), findsNothing);
    });
  });

  group('facts', () {
    testWidgets('says when it will be ready and leaves speeds, seeds, peers '
        'and size to the torrent screen', (tester) async {
      final server = _Server(
        (_) => json(
          _full([
            _torrent(
              'Moving along',
              'downloading',
              progress: 0.42,
              size: 3 * 1048576,
              more: {
                'dlspeed': 1048576,
                'upspeed': 2048,
                'eta': 300,
                'ratio': 1.5,
                'num_seeds': 3,
                'num_leechs': 4,
              },
            ),
          ]),
        ),
      );
      await _open(tester, server);

      for (final text in ['42%', 'Ready in 5 min']) {
        expect(
          _inRow('Moving along', find.text(text)),
          findsOneWidget,
          reason: text,
        );
      }
      for (final text in [
        'Down 1.0 MiB/s',
        'Up 2.0 KiB/s',
        '5 min left',
        'Ratio 1.50',
        'Seeds 3, peers 4',
        '3.0 MiB',
      ]) {
        expect(
          _inRow('Moving along', find.text(text)),
          findsNothing,
          reason: text,
        );
      }
    });

    testWidgets('names a stalled torrent by its state word, not a time', (
      tester,
    ) async {
      final server = _Server(
        (_) => json(
          _full([
            _torrent('Stuck', 'stalledDL', progress: 0.3, more: {'eta': 300}),
            _torrent('On hold', 'pausedDL', progress: 0.3, more: {'eta': 300}),
            _torrent('Quiet', 'downloading', progress: 0.3),
          ]),
        ),
      );
      await _open(tester, server);

      expect(_inRow('Stuck', find.text('Stalled')), findsOneWidget);
      expect(_inRow('On hold', find.text('Paused')), findsOneWidget);
      expect(_inRow('Quiet', find.text('Downloading')), findsOneWidget);
      expect(find.textContaining('Ready in'), findsNothing);
    });

    testWidgets('says how long it will take in minutes, hours and days', (
      tester,
    ) async {
      final server = _Server(
        (_) => json(
          _full([
            _torrent(
              'Seconds',
              'downloading',
              progress: 0.5,
              more: {'eta': 30},
            ),
            _torrent(
              'Minutes',
              'downloading',
              progress: 0.5,
              more: {'eta': 720},
            ),
            _torrent(
              'Hours',
              'downloading',
              progress: 0.5,
              more: {'eta': 4500},
            ),
            _torrent(
              'Days',
              'downloading',
              progress: 0.5,
              more: {'eta': 100000},
            ),
          ]),
        ),
      );
      await _open(tester, server);

      expect(
        _inRow('Seconds', find.text('Ready in under 1 min')),
        findsOneWidget,
      );
      expect(_inRow('Minutes', find.text('Ready in 12 min')), findsOneWidget);
      expect(_inRow('Hours', find.text('Ready in 1 h 15 min')), findsOneWidget);
      expect(_inRow('Days', find.text('Ready in 1 d 3 h')), findsOneWidget);
    });

    testWidgets('says when a torrent getting its metadata will be ready', (
      tester,
    ) async {
      final server = _Server(
        (_) => json(
          _full([
            _torrent('Magnet', 'metaDL', progress: 0.1, more: {'eta': 300}),
            _torrent('Magnet.Later', 'metaDL', progress: 0.1),
            _torrent('Waiting', 'queuedDL', progress: 0.1, more: {'eta': 300}),
          ]),
        ),
      );
      await _open(tester, server);

      expect(_inRow('Magnet', find.text('Ready in 5 min')), findsOneWidget);
      expect(
        _inRow('Magnet.Later', find.textContaining('Ready in')),
        findsNothing,
      );
      expect(
        _inRow('Magnet.Later', find.text('Getting metadata')),
        findsOneWidget,
      );
      expect(_inRow('Waiting', find.textContaining('Ready in')), findsNothing);
    });

    testWidgets('names an errored torrent by its state word, not a time', (
      tester,
    ) async {
      final server = _Server(
        (_) => json(
          _full([
            _torrent('Broken', 'error', progress: 0.3, more: {'eta': 300}),
          ]),
        ),
      );
      await _open(tester, server);

      expect(_inRow('Broken', find.text('Error')), findsOneWidget);
      expect(_inRow('Broken', find.textContaining('Ready in')), findsNothing);
    });

    testWidgets('a row has a name, a bar, a percent and one line, no more', (
      tester,
    ) async {
      final server = _Server(
        (_) => json(
          _full([
            _torrent(
              'Moving along',
              'downloading',
              progress: 0.42,
              more: {
                'dlspeed': 1048576,
                'upspeed': 2048,
                'eta': 300,
                'ratio': 1.5,
                'num_seeds': 3,
                'num_leechs': 4,
                'category': 'tv',
                'tags': 'new,old',
              },
            ),
          ]),
        ),
      );
      await _open(tester, server);

      final texts = [
        for (final element in _inRow(
          'Moving along',
          find.byType(Text),
        ).evaluate())
          (element.widget as Text).data,
      ];
      expect(texts, ['Moving along', '42%', 'Ready in 5 min']);
      expect(
        _inRow('Moving along', find.byType(LinearProgressIndicator)),
        findsOneWidget,
      );
      expect(
        tester
            .widget<LinearProgressIndicator>(
              _inRow('Moving along', find.byType(LinearProgressIndicator)),
            )
            .value,
        0.42,
      );
    });

    testWidgets('ratio never shows on a row, above the maximum or not', (
      tester,
    ) async {
      var round = 0;
      final server = _Server(
        (_) => json(
          round++ == 0
              ? _full([
                  _torrent('Shared', 'stalledUP', more: {'ratio': 2.5}),
                ])
              : {
                  'rid': 2,
                  'torrents': {
                    _hash(1): {'ratio': -1},
                  },
                },
        ),
      );
      await _open(tester, server);
      expect(_inRow('Shared', find.textContaining('Ratio')), findsNothing);

      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();

      expect(_inRow('Shared', find.textContaining('Ratio')), findsNothing);
      expect(_inRow('Shared', find.text('Seeding, idle')), findsOneWidget);
    });

    testWidgets('gives no time left for a finished torrent', (tester) async {
      final server = _Server(
        (_) => json(
          _full([
            _torrent('All done', 'stalledUP', progress: 1, more: {'eta': 300}),
          ]),
        ),
      );
      await _open(tester, server);

      expect(_inRow('All done', find.textContaining(' left')), findsNothing);
      expect(_inRow('All done', find.textContaining('Ready in')), findsNothing);
      expect(_inRow('All done', find.text('100%')), findsOneWidget);
    });

    testWidgets('says all of it in the spoken label', (tester) async {
      final semantics = tester.ensureSemantics();
      final server = _Server(
        (_) => json(
          _full([
            _torrent(
              'Moving along',
              'downloading',
              progress: 0.42,
              more: {'dlspeed': 1048576, 'eta': 300, 'category': 'tv'},
            ),
          ]),
        ),
      );
      await _open(tester, server);

      expect(
        find.bySemanticsLabel(
          RegExp(r'^Downloading: Moving along\. 42%, Ready in 5 min$'),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'Down 1\.0|Category tv')),
        findsNothing,
      );
      semantics.dispose();
    });

    testWidgets('names a torrent that has no name', (tester) async {
      final server = _Server(
        (_) => json(
          _full([
            {'state': 'stalledDL'},
          ]),
        ),
      );
      await _open(tester, server);

      expect(find.text('Unnamed torrent'), findsOneWidget);
    });
  });

  group('what is never shown', () {
    testWidgets('leaves out trackers, links and paths', (tester) async {
      final server = _Server(
        (_) => json(
          _full([
            _torrent(
              'Plain name',
              'downloading',
              more: {
                'tracker': 'http://t.invalid/announce?passkey=SECRETKEY',
                'magnet_uri': 'magnet:?xt=urn:btih:SECRETKEY',
                'save_path': '/home/someone/SECRETPATH',
                'content_path': '/home/someone/SECRETPATH/a',
              },
            ),
          ]),
        ),
      );
      await _open(tester, server);

      final shown = [
        for (final text in find.byType(Text).evaluate())
          (text.widget as Text).data ?? '',
      ].join(' ');
      expect(shown, contains('Plain name'));
      for (final secret in ['SECRETKEY', 'SECRETPATH', 'passkey', 'magnet']) {
        expect(shown, isNot(contains(secret)));
      }
    });

    testWidgets('shows the reason of an error cut and redacted', (
      tester,
    ) async {
      final server = _Server(
        (_) => json(
          _full([
            _torrent(
              'Broken one',
              'error',
              more: {
                'error':
                    'Could not write /home/someone/Media/a.mkv to 192.168.1.20 '
                    'http://t.invalid/a?passkey=SECRET',
              },
            ),
          ]),
        ),
      );
      await _open(tester, server);

      final text = tester
          .widgetList<Text>(find.textContaining('Reason: '))
          .single
          .data!;
      expect(text, contains('[redacted]'));
      for (final secret in ['/home/someone', '192.168', 'passkey']) {
        expect(text, isNot(contains(secret)));
      }
    });

    testWidgets('offers no way to change qBittorrent', (tester) async {
      final server = _Server.fixture('5.3.1');
      await _open(tester, server);

      expect(find.byType(PopupMenuButton), findsNothing);
      expect(find.byType(Dismissible), findsNothing);
      expect(find.byType(Switch), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      expect(
        server.http.requests.map((r) => '${r.method.name} ${r.path}'),
        everyElement('get api/v2/sync/maindata'),
      );
      await tester.tap(find.byType(StateAccent).first, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(
        server.http.requests.every((r) => r.method == HttpMethod.get),
        isTrue,
      );
    });
  });

  group('states of the screen', () {
    testWidgets('says that qBittorrent has no torrents', (tester) async {
      await _open(tester, _Server((_) => json(_full([]))));

      expect(find.text('Nothing is downloading right now.'), findsOneWidget);
    });

    testWidgets('shows a failure and reads again on retry', (tester) async {
      final server = _Server((_) => error(const Unreachable()));
      await _open(tester, server);
      expect(find.byType(FilledButton), findsOneWidget);

      server.answer = (_) => json(_full([_torrent('Back again', 'stalledDL')]));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(find.text('Back again'), findsOneWidget);
    });

    testWidgets('keeps the last list and says it is old while offline', (
      tester,
    ) async {
      final server = _Server(
        (_) => json(_full([_torrent('Still here', 'stalledDL')])),
      );
      await _open(tester, server);
      server.answer = (_) => error(const Unreachable());

      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();

      expect(find.text('Still here'), findsOneWidget);
      expect(find.byType(StaleNotice), findsOneWidget);

      server.answer = (_) => json(_full([_torrent('Still here', 'stalledDL')]));
      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();

      expect(find.byType(StaleNotice), findsNothing);
      expect(server.rids, [0, 1, 0]);
    });

    testWidgets('reads again when pulled down', (tester) async {
      final server = _Server(
        (_) => json(_full([_torrent('Pulled', 'stalledDL')])),
      );
      await _open(tester, server);

      await tester.fling(find.byType(ListView), const Offset(0, 500), 1000);
      await tester.pumpAndSettle();

      expect(server.rids, hasLength(2));
      expect(server.rids.last, 1);
    });

    testWidgets('says an unreadable answer is unexpected, not too large', (
      tester,
    ) async {
      final server = _Server((_) => error(const MalformedResponse()));
      await _open(tester, server);

      expect(find.byIcon(Icons.error_outline), findsWidgets);
      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.textContaining('too large'), findsNothing);
      expect(find.byType(StateAccent), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('says plainly that a list over the limit is too large', (
      tester,
    ) async {
      final server = _Server(
        (_) => error(const MalformedResponse(tooLarge: true)),
      );
      await _open(tester, server);

      expect(find.textContaining('This list is too large to read'), findsOne);
      expect(find.textContaining('could not be read'), findsNothing);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
    });

    testWidgets('does not read a list that was too large again by itself', (
      tester,
    ) async {
      final server = _Server(
        (_) => error(const MalformedResponse(tooLarge: true)),
      );
      await _open(tester, server);

      await tester.pump(const Duration(minutes: 10));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(minutes: 10));

      expect(server.rids, [0]);
    });

    testWidgets('reads a list that was too large once more on Retry only', (
      tester,
    ) async {
      final server = _Server(
        (_) => error(const MalformedResponse(tooLarge: true)),
      );
      await _open(tester, server);

      await tester.tap(find.widgetWithText(FilledButton, 'Retry'));
      await tester.pumpAndSettle();
      expect(server.rids, [0, 0]);
      expect(find.textContaining('This list is too large to read'), findsOne);

      server.answer = (_) => json(_full([_torrent('Small now', 'stalledDL')]));
      await tester.tap(find.widgetWithText(FilledButton, 'Retry'));
      await tester.pumpAndSettle();

      expect(server.rids, [0, 0, 0]);
      expect(find.text('Small now'), findsOneWidget);
    });

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets('shows the too large message at 320 dp and $scale x text, '
            '$name theme', (tester) async {
          final semantics = tester.ensureSemantics();
          await _open(
            tester,
            _Server((_) => error(const MalformedResponse(tooLarge: true))),
            size: const Size(320, 640),
            textScale: scale,
            theme: theme,
          );

          expect(
            find.textContaining('This list is too large to read'),
            findsOne,
          );
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          expect(tester.takeException(), isNull);
          semantics.dispose();
        });
      }
    }

    testWidgets('shows a login page as a failure', (tester) async {
      final server = _Server((_) => ok(loginPage, type: null));
      await _open(tester, server);

      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.byType(StateAccent), findsNothing);
    });
  });

  group('layout and access', () {
    List<Map<String, Object?>> every() => [
      for (final (index, wire) in [
        'downloading',
        'metaDL',
        'stalledDL',
        'queuedDL',
        'pausedDL',
        'stoppedDL',
        'queuedUP',
        'pausedUP',
        'stoppedUP',
        'uploading',
        'stalledUP',
        'checkingDL',
        'allocating',
        'moving',
        'error',
        'missingFiles',
        'unknown',
        'brandNewState',
      ].indexed)
        _torrent(
          'A very long torrent name that goes on and on number $index',
          wire,
          progress: 0.37,
          more: {
            'dlspeed': 1048576,
            'upspeed': 20480,
            'eta': 7300,
            'category': 'a category with a long name',
            'tags': 'one tag,another long tag',
            'ratio': 12.34,
            'num_seeds': 12,
            'num_leechs': 34,
            if (wire == 'error')
              'error': 'The disk reports that the folder cannot be written',
          },
        ),
    ];

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets('fits 320 dp at $scale x text in the $name theme', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          await _open(
            tester,
            _Server((_) => json(_full(every()))),
            size: const Size(320, 640),
            textScale: scale,
            theme: theme,
          );

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          expect(tester.takeException(), isNull);
          semantics.dispose();
        });
      }
    }

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('keeps every row text in view at 320 dp, $scale x text, '
            '$name theme', (tester) async {
          await _open(
            tester,
            _Server((_) => json(_full(every()))),
            size: const Size(320, 20000),
            textScale: scale,
            theme: theme,
          );

          final rows = find.descendant(
            of: find.byType(TorrentRow),
            matching: find.byType(Text),
          );
          expect(rows, findsWidgets);
          expectTextFits(rows);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('fits long names and every state at 320 dp and 300% text', (
      tester,
    ) async {
      await _open(
        tester,
        _Server((_) => json(_full(every()))),
        size: const Size(320, 20000),
        textScale: 3,
      );

      expectChipLabelsFit(['Name', 'Added', 'Progress', 'Speed', 'Size']);
      expectTextFits(find.byType(Text));
      expect(tester.takeException(), isNull);
    });

    testWidgets('has a title naming the service', (tester) async {
      await _open(tester, _Server((_) => json(_full([]))));

      expect(find.text('Torrents: Downloads'), findsOneWidget);
    });
  });

  group('sort by time left, ratio and seeds, and the Seeding chip', () {
    final torrents = [
      _torrent(
        'Alpha show',
        'downloading',
        more: {'eta': 600, 'ratio': 0.2, 'num_seeds': 3},
      ),
      _torrent(
        'Bravo film',
        'uploading',
        progress: 1,
        more: {'ratio': 2.5, 'num_seeds': 40, 'upspeed': 900, 'eta': 5},
      ),
      _torrent(
        'Charlie',
        'stalledUP',
        progress: 1,
        more: {'ratio': 1.1, 'num_seeds': 7, 'eta': 300},
      ),
      _torrent(
        'Delta',
        'downloading',
        more: {'eta': 60, 'ratio': -1, 'num_seeds': 12},
      ),
      _torrent('Echo', 'pausedUP', progress: 1, more: {'ratio': 9}),
    ];
    const names = ['Alpha show', 'Bravo film', 'Charlie', 'Delta', 'Echo'];

    Future<_Server> open(
      WidgetTester tester, {
      Size size = const Size(400, 3000),
      double textScale = 1,
      ThemeData? theme,
      FakeCache? cache,
    }) async {
      final server = _Server((_) => json(_full(torrents)));
      await _open(
        tester,
        server,
        size: size,
        textScale: textScale,
        theme: theme,
        cache: cache,
      );
      return server;
    }

    testWidgets('orders by time left, ratio and seeds', (tester) async {
      await open(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Time left'));
      await tester.pumpAndSettle();
      expect(_order(tester, names), [
        'Delta',
        'Alpha show',
        'Bravo film',
        'Charlie',
        'Echo',
      ]);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Ratio'));
      await tester.pumpAndSettle();
      expect(_order(tester, names), [
        'Echo',
        'Bravo film',
        'Charlie',
        'Alpha show',
        'Delta',
      ]);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Seeds'));
      await tester.pumpAndSettle();
      expect(_order(tester, names), [
        'Bravo film',
        'Delta',
        'Charlie',
        'Alpha show',
        'Echo',
      ]);
    });

    testWidgets('keeps the new sort and the Seeding chip in the cache', (
      tester,
    ) async {
      final cache = FakeCache();
      await open(tester, cache: cache);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Time left'));
      await tester.tap(find.widgetWithText(FilterChip, 'Seeding 2'));
      await tester.pumpAndSettle();

      expect(jsonDecode(cache.documents['qbittorrent.torrents.view']!.value), {
        'sort': 'timeLeft',
        'group': 'seeding',
        'category': null,
        'tag': null,
      });
    });

    testWidgets('opens on a saved time left sort and Seeding chip', (
      tester,
    ) async {
      final cache = FakeCache();
      cache.documents['qbittorrent.torrents.view'] = Cached(
        jsonEncode({'sort': 'timeLeft', 'group': 'seeding'}),
        fetchedAt: DateTime.utc(2026),
      );
      await open(tester, cache: cache);

      expect(_order(tester, names), ['Bravo film', 'Charlie']);
      expect(find.text('Showing 2 of 5 torrents'), findsOneWidget);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Time left'))
            .selected,
        isTrue,
      );
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Seeding 2'))
            .selected,
        isTrue,
      );
    });

    testWidgets('falls back to name for a sort that is not known', (
      tester,
    ) async {
      final cache = FakeCache();
      cache.documents['qbittorrent.torrents.view'] = Cached(
        jsonEncode({'sort': 'leechers'}),
        fetchedAt: DateTime.utc(2026),
      );
      await open(tester, cache: cache);

      expect(_order(tester, names), names);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Name'))
            .selected,
        isTrue,
      );
    });

    testWidgets('the Seeding chip counts and shows only seeding torrents', (
      tester,
    ) async {
      await open(tester);

      expect(find.widgetWithText(FilterChip, 'Seeding 2'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Completed 3'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Downloading 2'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'Seeding 2'));
      await tester.pumpAndSettle();

      expect(_order(tester, names), ['Bravo film', 'Charlie']);
      expect(find.text('Showing 2 of 5 torrents'), findsOneWidget);
      expect(find.byType(StateAccent), findsNWidgets(2));
    });

    testWidgets('the Seeding chip has its icon and word', (tester) async {
      await open(tester);
      final chip = find.widgetWithText(FilterChip, 'Seeding 2');

      expect(
        find.descendant(of: chip, matching: find.byIcon(Icons.upload)),
        findsOneWidget,
      );
    });

    testWidgets('the Seeding chip says its word and count', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester);

      expect(find.bySemanticsLabel('Seeding: 2'), findsOneWidget);
      final size = tester.getSize(find.widgetWithText(FilterChip, 'Seeding 2'));
      expect(size.height, greaterThanOrEqualTo(48));
      semantics.dispose();
    });

    testWidgets('says nothing matches when no torrent is seeding', (
      tester,
    ) async {
      await _open(
        tester,
        _Server((_) => json(_full([_torrent('Only', 'downloading')]))),
      );

      await tester.tap(find.widgetWithText(FilterChip, 'Seeding 0'));
      await tester.pumpAndSettle();

      expect(
        find.text('Nothing matches. Try another word or clear the filters.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Show every torrent'));
      await tester.pumpAndSettle();
      expect(find.text('Only'), findsOneWidget);
    });

    testWidgets('reads nothing more when the sort or the chip changes', (
      tester,
    ) async {
      final server = await open(tester);
      final reads = server.rids.length;

      await tester.tap(find.widgetWithText(ChoiceChip, 'Ratio'));
      await tester.tap(find.widgetWithText(FilterChip, 'Seeding 2'));
      await tester.pumpAndSettle();

      expect(server.rids.length, reads);
    });

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets('fits 320 dp at $scale x text in the $name theme', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          await open(
            tester,
            size: const Size(320, 640),
            textScale: scale,
            theme: theme,
          );

          await tester.tap(find.widgetWithText(FilterChip, 'Seeding 2'));
          await tester.pumpAndSettle();

          final scaffold = Theme.of(tester.element(find.byType(Scaffold)));
          expect(scaffold.brightness, theme.brightness);
          expect(
            scaffold.scaffoldBackgroundColor,
            theme.scaffoldBackgroundColor,
          );
          if (name == 'true black') {
            expect(scaffold.scaffoldBackgroundColor, const Color(0xFF000000));
          }
          if (name == 'light') {
            expect(scaffold.brightness, Brightness.light);
          } else {
            expect(scaffold.brightness, Brightness.dark);
          }

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          expect(tester.takeException(), isNull);
          semantics.dispose();
        });
      }
    }

    testWidgets('chip labels fit at 320 dp and 300% text', (tester) async {
      await open(tester, size: const Size(320, 20000), textScale: 3);

      expectChipLabelsFit(['Time left', 'Ratio', 'Seeds', 'Seeding 2']);
      expect(tester.takeException(), isNull);
    });
  });
}
