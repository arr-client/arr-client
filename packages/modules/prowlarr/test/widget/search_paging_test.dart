import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _full = 100;

Map<String, Object?> _row(int indexerId, String indexer, int number) => {
  ...records(fixture('search_page_1'))
      .firstWhere((record) => record['indexerId'] == indexerId),
  'indexer': indexer,
  'title': '$indexer release $number',
  'guid': 'guid-$indexerId-$number',
};

List<Map<String, Object?>> _page({
  required int first,
  required int second,
  int start = 0,
}) {
  final one = records(fixture('indexer_paging'))[0]['name']! as String;
  final two = records(fixture('indexer_paging'))[1]['name']! as String;
  return [
    for (var i = 0; i < first; i++) _row(1, one, start + i),
    for (var i = 0; i < second; i++) _row(2, two, start + i),
  ];
}

class _SlowIndexers extends _Server {
  _SlowIndexers(_Server inner, this.held) : super(pages: inner.pages);

  final Completer<void> held;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final answer = await super.send(request);
    if (asked(request) == 'GET indexer') await held.future;
    return answer;
  }
}

class _Server extends FakeProwlarr {
  _Server({this.pages = const []}) {
    routes['GET indexer'] = jsonAnswer(fixture('indexer_paging'));
  }

  final List<Object?> pages;

  List<ServiceRequest> get searches =>
      requests.where((request) => asked(request) == 'GET search').toList();

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (asked(request) == 'GET search') {
      final offset = int.tryParse(request.query['offset']?.single ?? '0')!;
      final index = offset ~/ _full;
      if (index < pages.length) routes['GET search'] = jsonAnswer(pages[index]);
    }
    return super.send(request);
  }
}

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
  WidgetTester tester,
  _Server server, {
  Size size = const Size(400, 800),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(server: server);
  await tester.pumpWidget(_app(harness, textScale: textScale));
  await tester.pumpAndSettle();
  return harness;
}

Future<void> _search(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), 'sintel');
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
}

Future<void> _toEnd(WidgetTester tester, Finder target) async {
  await tester.dragUntilVisible(
    target,
    find.byType(ListView).first,
    const Offset(0, -3000),
    maxIteration: 200,
  );
  await tester.pumpAndSettle();
}

Future<void> _toStart(WidgetTester tester, Finder target) async {
  await tester.dragUntilVisible(
    target,
    find.byType(ListView).first,
    const Offset(0, 3000),
    maxIteration: 200,
  );
  await tester.pumpAndSettle();
}

String _firstIndexer() =>
    records(fixture('indexer_paging'))[0]['name']! as String;

void main() {
  testWidgets('sends the limit and says nothing when nothing is cut off', (
    tester,
  ) async {
    final server = _Server(pages: [_page(first: 3, second: 2)]);
    await _open(tester, server);

    await _search(tester);

    expect(server.searches, hasLength(1));
    expect(server.searches.single.query['limit'], ['$_full']);
    expect(server.searches.single.query.keys, isNot(contains('offset')));
    expect(find.text('5 results'), findsOneWidget);
    expect(find.textContaining('cut off'), findsNothing);
    expect(find.textContaining('Show the next'), findsNothing);
  });

  testWidgets('says which indexer sent a full page and offers the next, once', (
    tester,
  ) async {
    final server = _Server(
      pages: [
        _page(first: _full, second: 4),
        _page(first: 3, second: 0, start: _full),
      ],
    );
    await _open(tester, server);

    await _search(tester);
    await _toEnd(tester, find.text('Show the next $_full'));

    expect(
      find.textContaining('${_firstIndexer()} sent $_full results'),
      findsOneWidget,
    );
    expect(find.textContaining('may be cut off'), findsOneWidget);
    expect(
      find.textContaining('Nothing is asked until you press it.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('This asks only ${_firstIndexer()} again'),
      findsOneWidget,
    );
    expect(server.searches, hasLength(1));

    await tester.tap(find.text('Show the next $_full'));
    await tester.pumpAndSettle();

    expect(server.searches, hasLength(2));
    final query = server.searches.last.query;
    expect(query['limit'], ['$_full']);
    expect(query['offset'], ['$_full']);
    expect(query['indexerIds'], ['1']);
    expect(query['query'], ['sintel']);
    await _toStart(tester, find.text('107 results'));
    expect(find.text('107 results'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(server.searches, hasLength(2));
    await _toEnd(tester, find.textContaining('release ${_full + 2}'));
    expect(find.textContaining('cut off'), findsNothing);
    expect(find.textContaining('Show the next'), findsNothing);
  });

  testWidgets('does not ask for a page by itself when it is shown', (
    tester,
  ) async {
    final server = _Server(
      pages: [_page(first: _full, second: _full)],
    );
    await _open(tester, server);

    await _search(tester);
    await _toEnd(tester, find.text('Show the next $_full'));
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();

    expect(server.searches, hasLength(1));
    expect(
      find.textContaining('${_firstIndexer()}, '),
      findsAtLeastNWidgets(1),
    );
  });

  testWidgets('does not append a result it already has', (tester) async {
    final first = _page(first: _full, second: 0);
    final server = _Server(pages: [first, first.take(2).toList()]);
    await _open(tester, server);

    await _search(tester);
    await _toEnd(tester, find.text('Show the next $_full'));
    await tester.tap(find.text('Show the next $_full'));
    await tester.pumpAndSettle();

    await _toStart(tester, find.text('$_full results'));
    expect(find.text('$_full results'), findsOneWidget);
  });

  testWidgets('offers no page where the indexer does not support them', (
    tester,
  ) async {
    final wire = records(fixture('indexer_paging'));
    wire[0]['supportsPagination'] = false;
    final server = _Server(pages: [_page(first: _full, second: 0)]);
    server.routes['GET indexer'] = jsonAnswer(wire);
    await _open(tester, server);

    await _search(tester);
    await _toEnd(tester, find.textContaining('Narrow the search'));

    expect(find.textContaining('may be cut off'), findsOneWidget);
    expect(
      find.textContaining('cannot send more than the first $_full'),
      findsOneWidget,
    );
    expect(find.textContaining('Show the next'), findsNothing);
    expect(server.searches, hasLength(1));
  });

  testWidgets('offers no page when the indexers could not be read', (
    tester,
  ) async {
    final server = _Server(pages: [_page(first: _full, second: 0)]);
    server.routes['GET indexer'] = failedAnswer(
      const ServerError(statusCode: 500),
      status: 500,
    );
    await _open(tester, server);

    await _search(tester);
    await _toEnd(tester, find.textContaining('could not read whether'));

    expect(find.textContaining('may be cut off'), findsOneWidget);
    expect(find.textContaining('Show the next'), findsNothing);
    expect(server.searches, hasLength(1));
  });

  testWidgets(
    'asks only the indexers that supports pages and sent a full page',
    (tester) async {
      final wire = records(fixture('indexer_paging'));
      wire[1]['supportsPagination'] = false;
      final server = _Server(
        pages: [
          _page(first: _full, second: _full),
          _page(first: 1, second: 0),
        ],
      );
      server.routes['GET indexer'] = jsonAnswer(wire);
      await _open(tester, server);

      await _search(tester);
      await _toEnd(tester, find.text('Show the next $_full'));
      await tester.tap(find.text('Show the next $_full'));
      await tester.pumpAndSettle();

      expect(server.searches.last.query['indexerIds'], ['1']);
    },
  );

  testWidgets('keeps an indexer that was cut off and not asked again', (
    tester,
  ) async {
    final wire = records(fixture('indexer_paging'));
    wire[1]['supportsPagination'] = false;
    final other = wire[1]['name']! as String;
    final server = _Server(
      pages: [
        _page(first: _full, second: _full),
        _page(first: 3, second: 0, start: _full),
      ],
    );
    server.routes['GET indexer'] = jsonAnswer(wire);
    await _open(tester, server);

    await _search(tester);
    await _toEnd(tester, find.text('Show the next $_full'));
    await tester.tap(find.text('Show the next $_full'));
    await tester.pumpAndSettle();
    await _toEnd(tester, find.textContaining('Narrow the search'));

    expect(find.textContaining('$other sent $_full results'), findsOneWidget);
    expect(find.textContaining('Show the next'), findsNothing);
    expect(server.searches, hasLength(2));
  });

  testWidgets('asks for a second next page at offset 200', (tester) async {
    final server = _Server(
      pages: [
        _page(first: _full, second: 0),
        _page(first: _full, second: 0, start: _full),
        _page(first: 5, second: 0, start: 2 * _full),
      ],
    );
    await _open(tester, server);

    await _search(tester);
    await _toEnd(tester, find.text('Show the next $_full'));
    await tester.tap(find.text('Show the next $_full'));
    await tester.pumpAndSettle();
    await _toEnd(tester, find.text('Show the next $_full'));
    await tester.tap(find.text('Show the next $_full'));
    await tester.pumpAndSettle();

    expect(server.searches, hasLength(3));
    expect(server.searches[1].query['offset'], ['100']);
    expect(server.searches[2].query['offset'], ['200']);
    expect(server.searches[2].query['indexerIds'], ['1']);
    await _toStart(tester, find.text('205 results'));
    expect(find.text('205 results'), findsOneWidget);
  });

  testWidgets('asks the next page with the filters of the results shown', (
    tester,
  ) async {
    final server = _Server(
      pages: [
        _page(first: _full, second: 0),
        _page(first: 2, second: 0, start: _full),
      ],
    );
    await _open(tester, server);
    await _search(tester);
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Audio'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Audio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await _toEnd(tester, find.text('Show the next $_full'));
    await tester.tap(find.text('Show the next $_full'));
    await tester.pumpAndSettle();

    expect(server.searches, hasLength(2));
    expect(server.searches.last.query['type'], ['search']);
    expect(server.searches.last.query['offset'], ['100']);
  });

  testWidgets('says nothing about more while the indexers are being read', (
    tester,
  ) async {
    final server = _Server(pages: [_page(first: _full, second: 0)]);
    final held = Completer<void>();
    final slow = _SlowIndexers(server, held);
    await _open(tester, slow);

    await _search(tester);
    await _toEnd(tester, find.textContaining('may be cut off'));

    expect(find.textContaining('could not read whether'), findsNothing);
    expect(find.textContaining('Show the next'), findsNothing);
    held.complete();
    await tester.pumpAndSettle();
    await _toEnd(tester, find.text('Show the next $_full'));
  });

  testWidgets('keeps the results and the page when the next page fails', (
    tester,
  ) async {
    final server = _Server(pages: [_page(first: _full, second: 0)]);
    await _open(tester, server);
    await _search(tester);
    await _toEnd(tester, find.text('Show the next $_full'));
    server.routes['GET search'] = failedAnswer(
      const ServerError(statusCode: 500),
      status: 500,
    );
    server.pages.clear();

    await tester.tap(find.text('Show the next $_full'));
    await tester.pumpAndSettle();

    expect(server.searches, hasLength(2));
    await _toStart(tester, find.text('$_full results'));
    expect(find.text('$_full results'), findsOneWidget);
  });

  testWidgets('fits the cut-off note and button at 300% on 320 dp', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final server = _Server(pages: [_page(first: _full, second: 0)]);
    await _open(tester, server, size: const Size(320, 640), textScale: 3);
    await _search(tester);
    await _toEnd(tester, find.text('Show the next $_full'));

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(tester.takeException(), isNull);
    final button = find.text('Show the next $_full');
    final size = tester.getSize(button);
    expect(size.width, lessThanOrEqualTo(320));
    semantics.dispose();
  });
}
