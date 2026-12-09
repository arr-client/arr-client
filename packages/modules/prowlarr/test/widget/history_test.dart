import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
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

Widget _app(Harness harness, {double textScale = 1}) {
  final screen = ProwlarrModule().routes().single;
  return ProviderScope(
    child: MaterialApp(
      theme: ArrTheme.light(),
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
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(server: server ?? _Server());
  await tester.pumpWidget(_app(harness, textScale: textScale));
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
}
