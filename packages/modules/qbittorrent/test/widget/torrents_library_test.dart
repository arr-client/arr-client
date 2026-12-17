import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qbittorrent/qbittorrent_module.dart';
import 'package:qbittorrent/src/screens/torrent_row.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _board = '/instances/i1/qbittorrent/torrents';

String _hash(int n) => 'abcdef${'$n'.padLeft(34, '0')}';

Map<String, Object?> _torrent(
  String name, {
  String state = 'downloading',
  Map<String, Object?> more = const {},
}) => {
  'name': name,
  'state': state,
  'progress': 0.5,
  'size': 1048576,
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

Answer _full(List<Map<String, Object?>> torrents) => json({
  'rid': 1,
  'full_update': true,
  'torrents': {
    for (final (index, torrent) in torrents.indexed) _hash(index + 1): torrent,
  },
});

class _Library implements TorrentLibrary {
  _Library({
    this.lines = const {},
    this.configured = true,
    this.complete = true,
    this.failed = false,
  });

  final Map<String, String> lines;

  @override
  final bool configured;

  @override
  final bool complete;

  @override
  final bool failed;

  final asked = <String>[];

  String? _textOf(Iterable<String> hashes) {
    for (final hash in hashes) {
      if (lines[hash] case final text?) return text;
    }
    return null;
  }

  @override
  bool? inQueue(Iterable<String> hashes) {
    if (_textOf(hashes) != null) return true;
    return complete ? false : null;
  }

  @override
  Widget? line(BuildContext context, Iterable<String> hashes) {
    asked.addAll(hashes);
    final text = _textOf(hashes);
    return text == null ? null : Text(text);
  }
}

Future<void> _open(
  WidgetTester tester,
  List<Map<String, Object?>> torrents, {
  TorrentLibrary? library,
  String location = _board,
  Size size = const Size(400, 3000),
  double textScale = 1,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final http = FakeHttp(
    (request) => request.path == 'api/v2/sync/maindata'
        ? _full(torrents)
        : request.path == 'api/v2/torrents/properties'
        ? ok(
            fixture('5.3.1', 'properties_complete.json'),
            type: 'application/json',
          )
        : error(const NotFound(), status: 404, body: 'Not Found'),
  );
  final instance = context(http, cache: FakeCache());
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
        builder: (context, child) {
          final scaled = MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          );
          return library == null
              ? scaled
              : TorrentLibraryScope(
                  host: (context, builder) => builder(context, library),
                  child: scaled,
                );
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _filter(String text) => find.widgetWithText(FilterChip, text);

final _note = find.textContaining('Only torrents that are in the queue');

void main() {
  final torrents = [
    _torrent('Show.S01E02.1080p'),
    _torrent('Film.2021.1080p'),
    _torrent('Added.by.hand'),
  ];
  final library = _Library(
    lines: {_hash(1): 'For: Show, S01E02', _hash(2): 'For: Film (2021)'},
  );

  testWidgets('a matched torrent says what it is for, an unmatched one '
      'shows nothing extra', (tester) async {
    await _open(tester, torrents, library: library);

    expect(find.text('For: Show, S01E02'), findsOneWidget);
    expect(find.text('For: Film (2021)'), findsOneWidget);
    expect(find.text('Added.by.hand'), findsOneWidget);
    final plain = find.ancestor(
      of: find.text('Added.by.hand'),
      matching: find.byType(TorrentRow),
    );
    expect(
      find.descendant(of: plain, matching: find.textContaining('For')),
      findsNothing,
    );
    expect(find.textContaining('unknown'), findsNothing);
  });

  testWidgets('the second hash of a torrent is also offered to the library', (
    tester,
  ) async {
    final seen = _Library(lines: {'v1hash': 'For: Hybrid'});
    await _open(tester, [
      _torrent('Hybrid', more: {'infohash_v1': 'v1hash'}),
    ], library: seen);

    expect(find.text('For: Hybrid'), findsOneWidget);
    expect(seen.asked, containsAll([_hash(1), 'v1hash']));
  });

  testWidgets('chips count the torrents in and out of a queue and filter', (
    tester,
  ) async {
    await _open(tester, torrents, library: library);

    expect(_filter('In a library queue 2'), findsOneWidget);
    expect(_filter('Not in a queue 1'), findsOneWidget);
    expect(_note, findsOneWidget);

    await tester.tap(_filter('Not in a queue 1'));
    await tester.pumpAndSettle();
    expect(find.text('Added.by.hand'), findsOneWidget);
    expect(find.text('Show.S01E02.1080p'), findsNothing);
    expect(find.text('Showing 1 of 3 torrents'), findsOneWidget);

    await tester.tap(_filter('In a library queue 2'));
    await tester.pumpAndSettle();
    expect(find.text('Added.by.hand'), findsNothing);
    expect(find.text('Show.S01E02.1080p'), findsOneWidget);
    expect(find.text('Film.2021.1080p'), findsOneWidget);

    await tester.tap(_filter('In a library queue 2'));
    await tester.pumpAndSettle();
    expect(find.text('Added.by.hand'), findsOneWidget);
  });

  testWidgets('a chip says its word and count to a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, torrents, library: library);

    expect(find.bySemanticsLabel('In a library queue: 2'), findsOneWidget);
    expect(find.bySemanticsLabel('Not in a queue: 1'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('with a queue that could not be read nothing is claimed', (
    tester,
  ) async {
    await _open(
      tester,
      torrents,
      library: _Library(
        lines: {_hash(1): 'For: Show, S01E02'},
        complete: false,
        failed: true,
      ),
    );

    expect(find.text('For: Show, S01E02'), findsOneWidget);
    expect(find.textContaining('Not in a queue'), findsNothing);
    expect(find.textContaining('In a library queue'), findsNothing);
    expect(_note, findsOneWidget);
    expect(
      find.textContaining('A library queue could not be read just now'),
      findsOneWidget,
    );
  });

  testWidgets('while a queue is still loading the footnote does not blame it', (
    tester,
  ) async {
    await _open(tester, torrents, library: _Library(complete: false));

    expect(_filter('Not in a queue 3'), findsNothing);
    expect(find.textContaining('could not be read just now'), findsNothing);
  });

  testWidgets('without a library service the list is unchanged', (
    tester,
  ) async {
    for (final library in [
      null,
      _Library(configured: false, complete: false),
    ]) {
      await _open(tester, torrents, library: library);

      expect(find.textContaining('In a library queue'), findsNothing);
      expect(_note, findsNothing);
      expect(find.textContaining('For'), findsNothing);
      expect(find.byType(TorrentRow), findsNWidgets(3));
    }
  });

  testWidgets('a long list builds only what is near the screen', (
    tester,
  ) async {
    final many = [for (var i = 0; i < 3000; i++) _torrent('Release number $i')];
    final big = _Library(
      lines: {for (var i = 1; i <= 3000; i++) _hash(i): 'For: Title $i'},
    );
    await _open(tester, many, library: big, size: const Size(400, 800));

    final rows = find.byType(TorrentRow, skipOffstage: false).evaluate().length;
    expect(rows, greaterThan(0));
    expect(rows, lessThan(40));
    expect(
      find.textContaining('For: Title', skipOffstage: false).evaluate().length,
      rows,
    );
    expect(big.asked.length, lessThan(100));
  });

  testWidgets('the torrent screen says what the torrent is for', (
    tester,
  ) async {
    await _open(
      tester,
      torrents,
      library: library,
      location: '/instances/i1/qbittorrent/torrent?hash=${_hash(1)}',
    );

    expect(find.text('For: Show, S01E02'), findsOneWidget);
  });

  testWidgets('the torrent screen of an unmatched torrent says nothing extra', (
    tester,
  ) async {
    await _open(
      tester,
      torrents,
      library: library,
      location: '/instances/i1/qbittorrent/torrent?hash=${_hash(3)}',
    );

    expect(find.text('Added.by.hand'), findsOneWidget);
    expect(find.textContaining('For'), findsNothing);
  });

  for (final (name, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('lays out at 320 dp and $scale x text, $name theme', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await _open(
          tester,
          torrents,
          library: library,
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
}
