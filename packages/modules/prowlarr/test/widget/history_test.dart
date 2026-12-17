import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _key = 'zqSECRETkey';
const _typed = 'Ünïcode & <b>tags</b> 100%';

class _Server extends FakeProwlarr {
  final pages = <String, Object?>{};
  final holds = <String, Completer<void>>{};

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (asked(request) == 'GET history') {
      requests.add(request);
      final page = request.query['page']?.single ?? '1';
      final hold = holds[page];
      if (hold != null) await hold.future;
      final body = pages[page];
      return down ?? (body == null ? routes['GET history']! : jsonAnswer(body));
    }
    return super.send(request);
  }

  List<ServiceRequest> get historyRequests =>
      requests.where((r) => asked(r) == 'GET history').toList();
}

List<Map<String, Object?>> _rows() =>
    records((fixture('history')! as Map)['records']);

Map<String, Object?> _page(
  List<Map<String, Object?>> rows, {
  int pageSize = 50,
  int? total,
}) => {
  'page': 1,
  'pageSize': pageSize,
  'totalRecords': total ?? rows.length,
  'records': rows,
};

Widget _app(Harness harness, {double textScale = 1, bool trueBlack = false}) {
  final screen = ProwlarrModule().routes().single;
  return ProviderScope(
    child: MaterialApp(
      theme: ArrTheme.light(),
      darkTheme: ArrTheme.dark(trueBlack: trueBlack),
      localizationsDelegates: const [
        ProwlarrLocalizations.delegate,
        ...uiLocalizationsDelegates,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Builder(
        builder: (context) =>
            screen.builder(context, harness.context, const {}),
      ),
    ),
  );
}

Future<Harness> _open(
  WidgetTester tester, {
  _Server? server,
  Size size = const Size(400, 3000),
  double textScale = 1,
  bool trueBlack = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(server: server ?? _Server());
  await tester.pumpWidget(
    _app(harness, textScale: textScale, trueBlack: trueBlack),
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.widgetWithText(Tab, 'History'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(Tab, 'History'));
  await tester.pumpAndSettle();
  return harness;
}

String _shown(WidgetTester tester) => [
  for (final widget in tester.allWidgets)
    if (widget case Text(:final data, :final semanticsLabel))
      '$data $semanticsLabel',
].join('\n');

void main() {
  const colors = ItemStateColors.light;

  testWidgets(
    'lists the events newest first, each in the colour of its outcome',
    (tester) async {
      final rows = _rows();
      rows[0]['data'] = {
        ...(rows[0]['data']! as Map<String, Object?>),
        'query': _typed,
      };
      rows[1]['successful'] = false;
      rows[3]['eventType'] = 'indexerRss';
      final server = _Server()..pages['1'] = _page(rows, total: 4);
      await _open(tester, server: server);

      final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
      expect(tiles, hasLength(4));
      expect(find.text(_typed, skipOffstage: false), findsNothing);
      expect(find.text('Searched for: $_typed'), findsOneWidget);
      expect(tiles.map((tile) => tile.tileColor), [
        colors.downloaded.container,
        colors.missing.container,
        colors.downloading.container,
        colors.unmonitored.container,
      ]);
      expect(
        [for (final tile in tiles) (tile.title! as Text).data],
        ['Searches', 'Searches', 'Grabs', 'RSS'],
      );
      expect(find.text('Succeeded'), findsNWidgets(3));
      expect(find.text('Failed'), findsOneWidget);
      expect(find.textContaining('Release: '), findsOneWidget);
      expect(find.textContaining('Download client: '), findsOneWidget);
      expect(find.textContaining('1 result'), findsWidgets);
      expect(find.textContaining('Indexer: redacted-64'), findsNWidgets(4));
    },
  );

  testWidgets('shows the raw name of an event it does not know', (
    tester,
  ) async {
    final rows = _rows();
    rows[0]['eventType'] = 'indexerTeleport';
    rows[1]['eventType'] = null;
    final server = _Server()..pages['1'] = _page(rows, total: 4);
    await _open(tester, server: server);

    expect(find.text('indexerTeleport'), findsOneWidget);
    expect(find.text('Unknown event'), findsOneWidget);
  });

  testWidgets('names an indexer Prowlarr no longer lists by its number', (
    tester,
  ) async {
    final rows = _rows();
    rows[0]['indexerId'] = 77;
    final server = _Server()..pages['1'] = _page(rows, total: 4);
    await _open(tester, server: server);

    expect(find.text('Indexer 77'), findsOneWidget);
  });

  testWidgets('shows, logs and stores nothing of an address or a key', (
    tester,
  ) async {
    final rows = _rows();
    for (final row in rows) {
      row['data'] = {
        ...(row['data']! as Map<String, Object?>),
        'url': 'http://tracker.test/api?apikey=$_key&t=search',
        'host': 'tracker.test',
      };
    }
    final server = _Server()..pages['1'] = _page(rows, total: 4);
    final harness = await _open(tester, server: server);

    expect(_shown(tester), isNot(contains(_key)));
    expect(_shown(tester), isNot(contains('tracker.test')));
    expect(harness.logger.lines.join(), isNot(contains(_key)));
    expect(harness.cache.used, isEmpty);
    for (final request in harness.server.requests) {
      expect(request.method, HttpMethod.get);
      expect(request.body, isNull);
    }
  });

  testWidgets('says so where there is no history', (tester) async {
    final server = _Server()..pages['1'] = _page([]);
    await _open(tester, server: server);

    expect(find.text('Prowlarr has no history yet.'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('filters by kind, by failure and by indexer', (tester) async {
    final harness = await _open(tester);
    final server = harness.server as _Server;
    expect(
      server.historyRequests.single.query.keys,
      isNot(contains('eventType')),
    );

    await tester.tap(find.widgetWithText(ChoiceChip, 'Grabs'));
    await tester.pumpAndSettle();
    expect(server.historyRequests.last.query['eventType'], ['1']);

    await tester.tap(find.widgetWithText(FilterChip, 'Failures only'));
    await tester.pumpAndSettle();
    expect(server.historyRequests.last.query['successful'], ['false']);
    expect(server.historyRequests.last.query['eventType'], ['1']);

    await tester.tap(find.widgetWithText(TextButton, 'Indexers'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'redacted-23'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(server.historyRequests.last.query['indexerIds'], ['2']);
    expect(find.text('Indexers, 1 chosen'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    final last = server.historyRequests.last.query;
    expect(last.keys, isNot(contains('eventType')));
    expect(last.keys, isNot(contains('successful')));
    expect(last.keys, isNot(contains('indexerIds')));
  });

  testWidgets('says that the filters leave nothing', (tester) async {
    final server = _Server();
    await _open(tester, server: server);
    server.pages['1'] = _page([]);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Sign-ins'));
    await tester.pumpAndSettle();

    expect(find.text('No history matches these filters.'), findsOneWidget);
  });

  testWidgets('opens the history of one indexer from the indexers board', (
    tester,
  ) async {
    final server = _Server();
    final harness = Harness(server: server);
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(harness));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Indexers'));
    await tester.pumpAndSettle();
    expect(server.historyRequests, isEmpty);

    await tester.tap(find.text('History of this indexer').first);
    await tester.pumpAndSettle();

    expect(server.historyRequests.last.query['indexerIds'], ['2']);
    expect(find.text('Indexers, 1 chosen'), findsOneWidget);
    expect(find.byType(ListTile), findsWidgets);
  });

  testWidgets('reads older events on request and keeps what it has', (
    tester,
  ) async {
    final rows = _rows();
    final server = _Server()
      ..pages['1'] = _page(rows.sublist(0, 2), pageSize: 2, total: 4);
    await _open(tester, server: server);
    expect(find.byType(ListTile), findsNWidgets(2));

    server.pages['2'] = _page(rows.sublist(2), pageSize: 2, total: 4);
    await tester.tap(find.text('Show older'));
    await tester.pumpAndSettle();

    expect(server.historyRequests.last.query['page'], ['2']);
    expect(find.byType(ListTile), findsNWidgets(4));
    expect(find.text('Show older'), findsNothing);
  });

  testWidgets('a refresh during a read of older events is not overwritten', (
    tester,
  ) async {
    final rows = _rows();
    final server = _Server()
      ..pages['1'] = _page(rows.sublist(0, 2), pageSize: 2, total: 4);
    await _open(tester, server: server);
    final hold = server.holds['2'] = Completer<void>();
    server.pages['2'] = _page(rows.sublist(2), pageSize: 2, total: 4);
    await tester.tap(find.text('Show older'));
    await tester.pump();

    server.pages['1'] = _page(rows.sublist(0, 1), pageSize: 2, total: 4);
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNWidgets(1));

    hold.complete();
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNWidgets(1));
  });

  testWidgets('applies the indexers once the sheet is closed', (tester) async {
    final harness = await _open(tester);
    final server = harness.server as _Server;
    await tester.tap(find.widgetWithText(TextButton, 'Indexers'));
    await tester.pumpAndSettle();
    final before = server.historyRequests.length;
    await tester.tap(find.widgetWithText(FilterChip, 'redacted-23'));
    await tester.pumpAndSettle();
    expect(server.historyRequests.length, before);
    await tester.tap(find.widgetWithText(FilterChip, 'redacted-23'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(server.historyRequests.length, before);

    await tester.tap(find.widgetWithText(TextButton, 'Indexers'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'redacted-23'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(server.historyRequests.length, before + 1);
    expect(server.historyRequests.last.query['indexerIds'], ['2']);
  });

  testWidgets('keeps the events when older ones cannot be read', (
    tester,
  ) async {
    final rows = _rows();
    final server = _Server()
      ..pages['1'] = _page(rows.sublist(0, 2), pageSize: 2, total: 4);
    await _open(tester, server: server);

    server.down = failedAnswer(const Unreachable());
    await tester.tap(find.text('Show older'));
    await tester.pumpAndSettle();

    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.text('Older events could not be read.'), findsOneWidget);

    server.down = null;
    server.pages['2'] = _page(rows.sublist(2), pageSize: 2, total: 4);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNWidgets(4));
  });

  testWidgets('keeps the last page with its age when a read fails', (
    tester,
  ) async {
    final server = _Server();
    await _open(tester, server: server);
    expect(find.byType(ListTile), findsNWidgets(4));

    server.down = failedAnswer(const Unreachable());
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.byType(ListTile), findsNWidgets(4));
    expect(find.textContaining('minute'), findsWidgets);
    expect(find.text('Retry'), findsOneWidget);

    server.down = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsNothing);
    expect(find.byType(ListTile), findsNWidgets(4));
  });

  testWidgets('says why when there is nothing to show yet', (tester) async {
    final server = _Server()..down = failedAnswer(const Unreachable());
    await _open(tester, server: server);

    expect(find.byType(ListTile), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Grabs'), findsOneWidget);
  });

  testWidgets('fits 320 dp at 300 percent text, labelled and tappable', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final rows = _rows();
    rows[0]['data'] = {
      ...(rows[0]['data']! as Map<String, Object?>),
      'query':
          'A very long search text that has to wrap onto many lines $_typed',
    };
    rows[1]['successful'] = false;
    final server = _Server()..pages['1'] = _page(rows, total: 8, pageSize: 4);
    await _open(
      tester,
      server: server,
      size: const Size(320, 640),
      textScale: 3,
    );

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expectChipLabelsFit([
      'All',
      'Grabs',
      'Searches',
      'RSS',
      'Sign-ins',
      'Info',
    ]);
    final texts = find.descendant(
      of: find.byType(ListTile),
      matching: find.byType(RichText),
    );
    expectTextFits(texts);
    await tester.scrollUntilVisible(
      find.text('Show older'),
      200,
      scrollable: find.descendant(
        of: find.byType(RefreshIndicator),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Show older'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(TextButton, 'Indexers'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Indexers'));
    await tester.pumpAndSettle();
    expect(find.text('History of these indexers'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('keeps the filter chip row inside half the screen', (
    tester,
  ) async {
    await _open(tester, size: const Size(320, 640), textScale: 3);

    final chips = tester.getRect(find.widgetWithText(ChoiceChip, 'All'));
    expect(chips.top, lessThan(320 + 120));
    expect(find.byType(ListTile), findsWidgets);
    expect(tester.takeException(), isNull);
    final box = tester.renderObject<RenderBox>(find.byType(ListView).last);
    expect(box.size.height, greaterThan(100));
  });

  List<Map<String, Object?>> asked() {
    final rows = _rows();
    Map<String, Object?> data(int index) =>
        rows[index]['data']! as Map<String, Object?>;
    rows[0]['data'] = {
      ...data(0),
      'source': 'Sonarr/4.0.9.2244 (ubuntu 22.04)',
      'queryType': 'tv-search',
      'elapsedTime': '12000',
    };
    rows[1]['data'] = {
      ...data(1),
      'source': 'Lidarr/2.1.0',
      'queryType': 'music',
      'elapsedTime': '1500',
    };
    rows[2]['data'] = {...data(2), 'source': 'sonarr/3.0.0'};
    rows[3]['data'] = {
      ...data(3)
        ..remove('source')
        ..remove('queryType'),
      'elapsedTime': 'soon',
    };
    return rows;
  }

  testWidgets(
    'says who asked, what kind of search it was and how long it took',
    (tester) async {
      final server = _Server()..pages['1'] = _page(asked(), total: 4);
      await _open(tester, server: server);

      final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
      String lines(int index) {
        final subtitle = tiles[index].subtitle! as Column;
        return [
          for (final child in subtitle.children)
            if (child case Text(:final data?)) data,
        ].join('|');
      }

      expect(lines(0), contains('Asked by Sonarr'));
      expect(lines(0), contains('TV search'));
      expect(lines(1), contains('Asked by Lidarr'));
      expect(lines(1), contains('Music search'));
      expect(lines(2), contains('Asked by sonarr'));
      expect(lines(3), isNot(contains('Asked by')));
      expect(lines(3), isNot(contains('search')));
      expect(find.text('Slow: took 12 s'), findsOneWidget);
      expect(find.text('Took 1.5 s'), findsOneWidget);
      expect(find.textContaining('Took 0'), findsNothing);
      expect(find.textContaining('soon'), findsNothing);
      expect(find.byIcon(Icons.warning_amber), findsOneWidget);
      expect(find.byIcon(Icons.timer_outlined), findsOneWidget);
      expect(find.textContaining('4.0.9'), findsNothing);
    },
  );

  testWidgets('shows nothing of a source or a kind that is not a plain name', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    const attacks = [
      'Sonarr (apikey=abcdef)',
      'passkey=0123456789abcdef0123456789abcdef',
      'me@example.com',
      '192.168.1.5',
      'user:pass@host/x',
      '\u202eSonarr\u202c',
      'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.dozjgNryP4J3jVmNHl0w5N',
    ];
    final rows = _rows();
    for (final (index, row) in rows.indexed) {
      row['data'] = {
        ...(row['data']! as Map<String, Object?>),
        'source': attacks[index],
        'queryType': attacks[index + 3],
      };
    }
    final server = _Server()..pages['1'] = _page(rows, total: 4);
    await _open(tester, server: server);

    final shown = _shown(tester);
    final labels = [
      for (final node in tester.allWidgets)
        if (node case Semantics(:final properties)) properties.label ?? '',
    ].join('\n');
    for (final attack in attacks) {
      expect(shown, isNot(contains(attack)));
      expect(labels, isNot(contains(attack)));
    }
    expect(shown, isNot(contains('0123456789abcdef')));
    expect(find.textContaining('Asked by'), findsNothing);
    expect(find.text('Asked by'), findsNothing);
    expect(find.byType(FilterChip, skipOffstage: false), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('keeps the name of a chosen app when a reload drops it', (
    tester,
  ) async {
    final server = _Server()..pages['1'] = _page(asked(), total: 4);
    await _open(tester, server: server);
    await tester.tap(find.widgetWithText(FilterChip, 'Lidarr'));
    await tester.pumpAndSettle();

    server.pages['1'] = _page([
      for (final row in _rows())
        {
          ...row,
          'data': {
            ...(row['data']! as Map<String, Object?>),
            'source': 'Other',
          },
        },
    ], total: 4);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Searches'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilterChip, 'Lidarr'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'lidarr'), findsNothing);
  });

  testWidgets('leaves a field out where the server did not send it', (
    tester,
  ) async {
    final rows = _rows();
    for (final row in rows) {
      row['data'] = {
        for (final entry in (row['data']! as Map<String, Object?>).entries)
          if (!const {'source', 'queryType', 'elapsedTime'}.contains(entry.key))
            entry.key: entry.value,
      };
    }
    final server = _Server()..pages['1'] = _page(rows, total: 4);
    await _open(tester, server: server);

    expect(find.textContaining('Asked by'), findsNothing);
    expect(find.textContaining('search'), findsNothing);
    expect(find.textContaining('Took'), findsNothing);
    expect(find.text('Asked by'), findsNothing);
  });

  testWidgets('filters the loaded events by the app that asked', (
    tester,
  ) async {
    final server = _Server()..pages['1'] = _page(asked(), total: 50);
    await _open(tester, server: server);
    final reads = server.historyRequests.length;

    expect(find.text('Asked by'), findsOneWidget);
    expect(find.text('4 of 4 loaded'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Sonarr'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Lidarr'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'sonarr'), findsNothing);

    await tester.tap(find.widgetWithText(FilterChip, 'Lidarr'));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.text('Asked by Lidarr'), findsOneWidget);
    expect(find.text('1 of 4 loaded'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'Sonarr'));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNWidgets(3));
    expect(find.text('3 of 4 loaded'), findsOneWidget);
    expect(server.historyRequests, hasLength(reads));

    await tester.tap(find.widgetWithText(FilterChip, 'Lidarr'));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.text('2 of 4 loaded'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNWidgets(4));
    expect(find.text('4 of 4 loaded'), findsOneWidget);
    expect(server.historyRequests, hasLength(reads));
  });

  testWidgets('offers no app filter where no event names an app', (
    tester,
  ) async {
    final rows = _rows();
    for (final row in rows) {
      (row['data']! as Map<String, Object?>).remove('source');
    }
    final server = _Server()..pages['1'] = _page(rows, total: 4);
    await _open(tester, server: server);

    expect(find.text('Asked by'), findsNothing);
    expect(find.textContaining('loaded'), findsNothing);
  });

  for (final (name, trueBlack) in [('dark', false), ('true black', true)]) {
    testWidgets(
      'is really $name with the app filter at 320 dp and 300 percent',
      (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final semantics = tester.ensureSemantics();
        final rows = asked();
        rows[0]['data'] = {
          ...(rows[0]['data']! as Map<String, Object?>),
          'source': 'Long-Application-Name-Without-Spaces/1.0 and more text',
        };
        final server = _Server()
          ..pages['1'] = _page(rows, total: 8, pageSize: 4);
        await _open(
          tester,
          server: server,
          size: const Size(320, 640),
          textScale: 3,
          trueBlack: trueBlack,
        );

        final theme = Theme.of(tester.element(find.byType(ListTile).first));
        expect(theme.brightness, Brightness.dark);
        expect(
          theme.scaffoldBackgroundColor.computeLuminance(),
          lessThan(0.05),
        );
        if (trueBlack) {
          expect(theme.scaffoldBackgroundColor, const Color(0xFF000000));
        }
        expectTextFits(
          find.descendant(
            of: find.byType(ListTile),
            matching: find.byType(RichText),
          ),
        );
        expectTextFits(
          find.descendant(
            of: find.byType(FilterChip),
            matching: find.byType(RichText),
          ),
        );
        await expectAccessibleThroughout(
          tester,
          scrollable: find
              .descendant(
                of: find.byType(RefreshIndicator),
                matching: find.byType(Scrollable),
              )
              .first,
          bothThemes: false,
        );
        expect(tester.takeException(), isNull);
        semantics.dispose();
      },
    );
  }

  testWidgets('keeps a slow time readable at 320 dp and 300 percent text', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final server = _Server()..pages['1'] = _page(asked(), total: 4);
    await _open(
      tester,
      server: server,
      size: const Size(320, 640),
      textScale: 3,
    );

    expect(find.text('Slow: took 12 s'), findsOneWidget);
    expectTextFits(find.text('Slow: took 12 s'));
    await expectAccessibleThroughout(
      tester,
      scrollable: find
          .descendant(
            of: find.byType(RefreshIndicator),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    semantics.dispose();
  });
}
