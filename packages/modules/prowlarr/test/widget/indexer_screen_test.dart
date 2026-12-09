import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _key = 'zqSECRETkey';

List<Map<String, Object?>> _results() => [
  for (final (index, record) in records(fixture('search')).indexed)
    {
      ...record,
      'title': ['Alpha', 'Charlie', 'Bravo'][index],
      'size': [100, 300, 200][index],
      'guid': 'https://tracker.test/$index?passkey=$_key',
      'infoUrl': 'https://tracker.test/info?passkey=$_key',
      'commentUrl': 'https://tracker.test/comment?passkey=$_key',
      'downloadUrl': 'http://server.test/1/download?apikey=$_key',
      'magnetUrl': 'magnet:?xt=urn:btih:0&tr=$_key',
    },
];

class _Server extends FakeProwlarr {
  final held = <String, Completer<void>>{};

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final answer = await super.send(request);
    await held[asked(request)]?.future;
    return answer;
  }
}

Widget _app(
  Harness harness, {
  double textScale = 1,
  Map<String, String> parameters = const {},
}) {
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
            screen.builder(context, harness.context, parameters),
      ),
    ),
  );
}

Future<Harness> _open(
  WidgetTester tester, {
  FakeProwlarr? server,
  Size size = const Size(400, 3000),
  double textScale = 1,
  Map<String, String> parameters = const {},
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(server: server);
  harness.server.routes['GET search'] = jsonAnswer(_results());
  await tester.pumpWidget(
    _app(harness, textScale: textScale, parameters: parameters),
  );
  await tester.pumpAndSettle();
  return harness;
}

Future<void> _search(WidgetTester tester, [String term = 'a']) async {
  await tester.enterText(find.byType(TextField).first, term);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
}

Future<void> _grab(WidgetTester tester, String title) async {
  await tester.tap(_grabOf(title));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, 'Grab'),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _grabOf(String title) => find.descendant(
  of: find.ancestor(of: find.text(title), matching: find.byType(ReleaseRow)),
  matching: find.byType(TextButton),
);

List<String> _titles(WidgetTester tester) => [
  for (final row in tester.widgetList<ReleaseRow>(find.byType(ReleaseRow)))
    row.release.title,
];

String _shown(WidgetTester tester) => [
  for (final widget in tester.allWidgets)
    if (widget case Text(:final data, :final semanticsLabel))
      '$data $semanticsLabel',
].join('\n');

void main() {
  testWidgets('searches only when asked, for a term', (tester) async {
    final harness = await _open(tester);

    expect(
      find.textContaining('Search your indexers by title.'),
      findsOneWidget,
    );
    await _search(tester, '  ');
    expect(harness.server.requests, isEmpty);

    await _search(tester);
    expect(harness.server.sent, ['GET search']);
    expect(find.text('3 results'), findsOneWidget);
    expect(_titles(tester), ['Alpha', 'Charlie', 'Bravo']);
    expect(find.textContaining('Size: '), findsNWidgets(3));
    expect(find.textContaining('Age: '), findsNWidgets(3));
    expect(find.textContaining('Indexer: '), findsNWidgets(3));
    expect(find.textContaining('Seeders: '), findsNWidgets(2));
    expect(find.textContaining('Score'), findsNothing);
  });

  testWidgets('shows, logs and stores nothing of a key', (tester) async {
    final harness = await _open(tester);
    harness.server.routes['POST search'] = failedAnswer(
      const ServerError(statusCode: 500),
      status: 500,
      body: '{"message":"$_key"}',
    );

    await _search(tester);
    await _grab(tester, 'Alpha');

    expect(_shown(tester), isNot(contains(_key)));
    expect(_shown(tester), isNot(contains('tracker.test')));
    expect(harness.logger.lines.join(), isNot(contains(_key)));
    expect(harness.cache.used, isEmpty);
  });

  testWidgets('sorts the results', (tester) async {
    await _open(tester);
    await _search(tester);

    await tester.tap(find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Size').last);
    await tester.pumpAndSettle();
    expect(_titles(tester), ['Charlie', 'Bravo', 'Alpha']);

    await tester.tap(find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ascending'));
    await tester.pumpAndSettle();
    expect(_titles(tester), ['Alpha', 'Bravo', 'Charlie']);
  });

  testWidgets('does not search when the filters change, it offers to', (
    tester,
  ) async {
    final harness = await _open(tester);
    await _search(tester);
    final indexer = records(fixture('indexer')).first;
    final name = indexer['name']! as String;
    expect(find.text('Search again'), findsNothing);

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, name));
    await tester.pumpAndSettle();
    final category = tester.widget<FilterChip>(find.byType(FilterChip).at(2));
    category.onSelected!(true);
    await tester.pumpAndSettle();
    harness.server.requests.clear();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(harness.server.sent, isNot(contains('GET search')));
    expect(find.byType(ReleaseRow), findsNWidgets(3));
    expect(
      find.textContaining('may count against their limits'),
      findsOneWidget,
    );
    expect(find.byTooltip('Filters, 2 on'), findsOneWidget);

    await tester.tap(find.text('Search again'));
    await tester.pumpAndSettle();

    final query = harness.server.requests.single.query;
    expect(query['indexerIds'], ['${indexer['id']}']);
    expect(query['categories'], hasLength(1));
    expect(find.text('Search again'), findsNothing);

    final semantics = tester.ensureSemantics();
    final button = tester.getSemantics(find.byTooltip('Filters, 2 on'));
    expect(button.tooltip, 'Filters, 2 on');
    expect(button.label, isEmpty);
    semantics.dispose();
  });

  testWidgets('offers no new search when the filters are put back', (
    tester,
  ) async {
    final harness = await _open(tester);
    await _search(tester);
    harness.server.requests.clear();

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Movie'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Text'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Search again'), findsNothing);
    expect(harness.server.sent, isNot(contains('GET search')));
  });

  for (final (label, type) in const [
    ('Text', 'search'),
    ('Movie', 'movie'),
    ('TV', 'tv'),
    ('Audio', 'audio'),
    ('Book', 'book'),
  ]) {
    testWidgets('searches as $type when $label is chosen', (tester) async {
      final harness = await _open(tester);

      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      expect(find.textContaining('may find fewer results'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, label));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(harness.server.sent, isNot(contains('GET search')));
      harness.server.requests.clear();
      await _search(tester);

      final request = harness.server.requests.single;
      expect(request.query['type'], [type]);
      expect(
        find.byTooltip(type == 'search' ? 'Filters' : 'Filters, 1 on'),
        findsOneWidget,
      );
    });
  }

  testWidgets('clearing the filters takes the kind off too', (tester) async {
    final harness = await _open(tester);

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Book'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    harness.server.requests.clear();
    await _search(tester);

    expect(harness.server.requests.single.query['type'], ['search']);
  });

  testWidgets('shows the facts a result carries and leaves out the rest', (
    tester,
  ) async {
    final harness = await _open(tester);
    harness.server.routes['GET search'] = jsonAnswer(<Map<String, Object?>>[
      {
        'guid': 'g1',
        'indexerId': 1,
        'indexer': 'Idx',
        'title': 'Full',
        'protocol': 'torrent',
        'size': 100,
        'ageHours': 5,
        'files': 3,
        'grabs': 21,
        'publishDate': '2026-11-01T12:00:00Z',
        'indexerFlags': ['freeleech', 'halfleech', 'mystery'],
        'categories': [
          {'id': 3000, 'name': 'Audio', 'subCategories': <Object?>[]},
          {'id': 103000, 'subCategories': <Object?>[]},
          {'id': 3010, 'name': 'Audio/MP3', 'subCategories': <Object?>[]},
        ],
      },
      {
        'guid': 'g2',
        'indexerId': 1,
        'indexer': 'Idx',
        'title': 'Bare',
        'protocol': 'usenet',
        'files': 0,
        'grabs': 0,
        'publishDate': 'not a date',
        'indexerFlags': [],
        'categories': [],
      },
    ]);

    await _search(tester);

    final full = find.ancestor(
      of: find.text('Full'),
      matching: find.byType(ReleaseRow),
    );
    final bare = find.ancestor(
      of: find.text('Bare'),
      matching: find.byType(ReleaseRow),
    );
    String within(Finder row) => [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: row, matching: find.byType(Text)),
      ))
        text.data,
    ].join('\n');
    final shown = within(full);
    expect(shown, contains('Categories: Audio, Audio/MP3'));
    expect(shown, contains('3 files'));
    expect(shown, contains('Grabbed 21 times'));
    expect(shown, contains('Published: '));
    expect(shown, contains('Flags: Freeleech, Half leech'));
    expect(shown, isNot(contains('mystery')));
    final hidden = within(bare);
    for (final fact in [
      'Categories',
      'file',
      'Grabbed',
      'Published',
      'Flags',
    ]) {
      expect(hidden, isNot(contains(fact)), reason: fact);
    }
  });

  testWidgets('says what a search costs before and while it runs', (
    tester,
  ) async {
    final server = _Server();
    await _open(tester, server: server);
    expect(find.textContaining('asks every chosen indexer'), findsOneWidget);
    server.held['GET search'] = Completer();

    await tester.enterText(find.byType(TextField).first, 'a');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();

    expect(find.textContaining('Asking every chosen indexer'), findsOneWidget);
    server.held.remove('GET search')!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('fits the kinds, facts and notice at 300% on 320 dp', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, size: const Size(320, 640), textScale: 3);
    await _search(tester);

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Audio'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Audio'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Search again'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('says that nothing was found and what that leaves out', (
    tester,
  ) async {
    final harness = await _open(tester);
    harness.server.routes['GET search'] = jsonAnswer(<Object?>[]);

    await _search(tester);

    expect(find.textContaining('left out without a warning'), findsOneWidget);
  });

  testWidgets('words a refused search itself', (tester) async {
    final harness = await _open(tester);
    harness.server.routes['GET search'] = failedAnswer(
      const Validation(['tracker.test $_key']),
      status: 400,
    );

    await _search(tester);

    expect(find.textContaining('Prowlarr refused the search'), findsOneWidget);
    expect(_shown(tester), isNot(contains(_key)));
    harness.server.routes['GET search'] = jsonAnswer(_results());
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byType(ReleaseRow), findsNWidgets(3));
  });

  testWidgets('grabs once and does not claim a download', (tester) async {
    final harness = await _open(tester);
    await _search(tester);
    harness.server.requests.clear();

    await _grab(tester, 'Alpha');

    expect(harness.server.sent, ['GET downloadclient', 'POST search']);
    expect(
      find.text(
        'Home accepted the grab of Alpha. Check the download client to see '
        'that the download started.',
      ),
      findsOneWidget,
    );
    expect(find.text('Grab accepted'), findsOneWidget);
    expect(_grabOf('Alpha'), findsNothing);
  });

  for (final (failure, message) in const <(ServiceFailure, String)>[
    (NotFound(), 'This search result has expired. Search again.'),
    (
      Conflict(['Getting release from indexer failed']),
      'Prowlarr could not get the download from the indexer, so nothing was '
          'sent to a download client.',
    ),
    (
      Conflict(['Download client rejected release: duplicate']),
      'The download client rejected it: duplicate',
    ),
    (
      Conflict(['Download client rejected release:']),
      'The download client rejected it.',
    ),
    (
      Conflict(['The indexer is mentioned here']),
      'Prowlarr refused the grab: The indexer is mentioned here',
    ),
    (
      Conflict(['Is your download client reachable']),
      'Prowlarr refused the grab: Is your download client reachable',
    ),
    (Conflict(['Something else']), 'Prowlarr refused the grab: Something else'),
    (Conflict(), 'Prowlarr refused the grab and gave no reason.'),
    (
      ServerError(statusCode: 500),
      'Prowlarr failed to hand it to a download client. There may be no '
          'download client for this kind of result, the client may not be '
          'reachable, or Prowlarr may have failed otherwise.',
    ),
    (Validation([_key]), 'Prowlarr refused the grab.'),
  ]) {
    testWidgets('words the refusal ${failure.runtimeType} $message', (
      tester,
    ) async {
      final harness = await _open(tester);
      harness.server.routes['POST search'] = failedAnswer(failure);
      await _search(tester);

      await _grab(tester, 'Alpha');

      expect(find.textContaining(message), findsOneWidget);
      expect(find.textContaining('Try another'), findsNothing);
      expect(_shown(tester), isNot(contains(_key)));
      expect(harness.server.sent, [
        'GET search',
        'GET downloadclient',
        'POST search',
      ]);
      expect(_grabOf('Alpha'), findsOneWidget);
    });
  }

  for (final failure in const <ServiceFailure>[
    Conflict(['Download client rejected release: duplicate']),
    ServerError(statusCode: 500),
  ]) {
    testWidgets('shows the refusal ${failure.runtimeType} at 320 dp and 200%', (
      tester,
    ) async {
      final harness = await _open(
        tester,
        size: const Size(320, 3000),
        textScale: 2,
      );
      harness.server.routes['POST search'] = failedAnswer(failure);
      await _search(tester);

      await _grab(tester, 'Alpha');

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Alpha: '), findsOneWidget);
    });
  }

  testWidgets('confirms before repeating a grab of unknown outcome', (
    tester,
  ) async {
    final harness = await _open(tester);
    harness.server.routes['POST search'] = failedAnswer(const OutcomeUnknown());
    await _search(tester);
    harness.server.requests.clear();

    await _grab(tester, 'Alpha');
    expect(find.textContaining('It was not sent again.'), findsOneWidget);
    await tester.tap(_grabOf('Alpha'));
    await tester.pumpAndSettle();

    expect(find.text('Grab this result again?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(
      harness.server.sent.where((it) => it == 'POST search'),
      hasLength(1),
    );

    await tester.tap(_grabOf('Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grab again'));
    await tester.pumpAndSettle();
    expect(
      harness.server.sent.where((it) => it == 'POST search'),
      hasLength(2),
    );
  });

  testWidgets('keeps the results while the indexers are shown', (tester) async {
    final harness = await _open(tester);
    await _search(tester);
    harness.server.requests.clear();

    await tester.tap(find.widgetWithText(Tab, 'Indexers'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Search'));
    await tester.pumpAndSettle();

    expect(find.byType(ReleaseRow), findsNWidgets(3));
    expect(harness.server.sent, isNot(contains('GET search')));
  });

  testWidgets('keeps the place in the results, for that query only', (
    tester,
  ) async {
    await _open(tester, size: const Size(400, 600));
    await _search(tester);
    double place() => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position
        .pixels;

    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    final left = place();
    expect(left, greaterThan(0));

    await tester.tap(find.widgetWithText(Tab, 'Indexers'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Search'));
    await tester.pumpAndSettle();
    expect(place(), left);

    await _search(tester, 'b');
    expect(place(), 0);
  });

  testWidgets('nothing is grabbed from results being searched again', (
    tester,
  ) async {
    final server = _Server();
    await _open(tester, server: server);
    await _search(tester);
    server.held['GET search'] = Completer();

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.enterText(find.byType(TextField).first, 'a');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();

    expect(tester.widget<TextButton>(_grabOf('Alpha')).onPressed, isNull);
    server.held.remove('GET search')!.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<TextButton>(_grabOf('Alpha')).onPressed, isNotNull);
  });

  testWidgets('lists the indexers read only, with what is known of failures', (
    tester,
  ) async {
    final harness = await _open(tester);
    final indexers = records(fixture('indexer'));
    indexers.last['enable'] = false;
    harness.server.routes['GET indexer'] = jsonAnswer(indexers);
    harness.server.routes['GET indexerstatus'] = jsonAnswer([
      {
        'indexerId': 2,
        'disabledTill': '2999-01-01T00:00:00Z',
        'mostRecentFailure': '2026-11-26T21:34:29Z',
      },
    ]);

    await tester.tap(find.widgetWithText(Tab, 'Indexers'));
    await tester.pumpAndSettle();

    expect(find.textContaining('may still have failed'), findsOneWidget);
    expect(find.text('Turned off in Prowlarr'), findsOneWidget);
    expect(find.text('Turned on'), findsNothing);
    expect(find.textContaining('Paused after failures'), findsOneWidget);
    expect(find.textContaining('Last failure: '), findsOneWidget);
    expect(
      harness.server.requests.map((request) => request.method),
      everyElement(HttpMethod.get),
    );

    harness.server.down = failedAnswer(const Unreachable());
    await tester.tap(find.text('Refresh'));
    await tester.pumpAndSettle();
    expect(find.byType(StaleNotice), findsOneWidget);
    expect(find.textContaining('Paused after failures'), findsOneWidget);
  });

  Future<void> openIndexers(WidgetTester tester) async {
    await tester.ensureVisible(find.widgetWithText(Tab, 'Indexers'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Indexers'));
    await tester.pumpAndSettle();
  }

  Icon iconOf(WidgetTester tester, Finder text) => tester.widget<Icon>(
    find
        .descendant(
          of: find.ancestor(of: text, matching: find.byType(Row)).first,
          matching: find.byType(Icon),
        )
        .first,
  );

  testWidgets('shows a paused indexer as paused, not as turned on', (
    tester,
  ) async {
    final harness = await _open(tester);
    harness.server.routes['GET indexerstatus'] = jsonAnswer([
      {'indexerId': 2, 'disabledTill': '2999-01-01T00:00:00Z'},
    ]);
    final semantics = tester.ensureSemantics();

    await openIndexers(tester);

    expect(find.textContaining('Paused after failures'), findsOneWidget);
    expect(find.text('Turned on'), findsOneWidget);
    const colours = ItemStateColors.light;
    final paused = iconOf(tester, find.textContaining('Paused'));
    expect(paused.icon, Icons.pause_circle_outline);
    expect(paused.color, colours.needsAttention.accent);
    expect(
      iconOf(tester, find.text('Turned on')).color,
      colours.downloaded.accent,
    );
    expect(
      find.bySemanticsLabel(RegExp('Paused after failures')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('shows a turned off indexer as off, even if paused', (
    tester,
  ) async {
    final harness = await _open(tester);
    final indexers = records(fixture('indexer'));
    indexers.first['enable'] = false;
    harness.server.routes['GET indexer'] = jsonAnswer(indexers);
    harness.server.routes['GET indexerstatus'] = jsonAnswer([
      {'indexerId': 2, 'disabledTill': '2999-01-01T00:00:00Z'},
    ]);

    await openIndexers(tester);

    expect(find.text('Turned off in Prowlarr'), findsOneWidget);
    expect(find.textContaining('Paused after failures'), findsNothing);
    expect(
      iconOf(tester, find.text('Turned off in Prowlarr')).color,
      ItemStateColors.light.unmonitored.accent,
    );
  });

  testWidgets('keeps the indexers when the status cannot be read', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      size: const Size(320, 3000),
      textScale: 3,
    );
    harness.server.routes['GET indexerstatus'] = failedAnswer(
      const ServerError(statusCode: 500),
      status: 500,
    );
    final names = [
      for (final record in records(fixture('indexer')))
        record['name']! as String,
    ];

    await openIndexers(tester);

    expect(
      find.textContaining('failure status could not be read'),
      findsOneWidget,
    );
    for (final name in names) {
      await tester.scrollUntilVisible(
        find.text(name),
        200,
        scrollable: find
            .descendant(
              of: find.byType(StateScaffold<List<Indexer>>),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text(name), findsOneWidget);
    }
    expect(find.byType(StateScaffold<List<Indexer>>), findsOneWidget);
    expect(tester.takeException(), isNull);

    harness.server.routes['GET indexerstatus'] = jsonAnswer([
      {'indexerId': 2, 'disabledTill': '2999-01-01T00:00:00Z'},
    ]);
    harness.server.requests.clear();
    await tester.scrollUntilVisible(
      find.text('Read the failure status again'),
      -200,
      scrollable: find
          .descendant(
            of: find.byType(StateScaffold<List<Indexer>>),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(find.text('Read the failure status again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read the failure status again'));
    await tester.pumpAndSettle();

    expect(harness.server.sent, contains('GET indexerstatus'));
    expect(
      find.textContaining('failure status could not be read'),
      findsNothing,
    );
    expect(find.textContaining('Paused after failures'), findsOneWidget);
  });

  testWidgets('still offers the indexers as a filter without the status', (
    tester,
  ) async {
    final harness = await _open(tester);
    harness.server.routes['GET indexerstatus'] = failedAnswer(
      const ServerError(statusCode: 500),
      status: 500,
    );
    final name = records(fixture('indexer')).first['name']! as String;

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilterChip, name), findsOneWidget);
  });

  testWidgets('skips an unreadable status record and shows the rest', (
    tester,
  ) async {
    final harness = await _open(tester);
    harness.server.routes['GET indexerstatus'] = jsonAnswer([
      {'disabledTill': '2999-01-01T00:00:00Z'},
      {'indexerId': 2, 'disabledTill': '2999-01-01T00:00:00Z'},
    ]);

    await openIndexers(tester);

    expect(
      find.textContaining('failure status could not be read'),
      findsNothing,
    );
    expect(find.textContaining('Paused after failures'), findsOneWidget);
  });

  testWidgets('fits large text on a small phone and is labelled', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, size: const Size(320, 640), textScale: 2);
    await _search(tester);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(FilterChip), findsNothing);
    await tester.ensureVisible(find.widgetWithText(Tab, 'Indexers'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Indexers'));
    await tester.pumpAndSettle();
    expect(find.textContaining('may still have failed'), findsOneWidget);

    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('shows the whole of each tab label at large text', (
    tester,
  ) async {
    await _open(tester, size: const Size(320, 640), textScale: 2);

    for (final label in const ['Search', 'Indexers']) {
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(label), matching: find.byType(RichText)),
      );
      expect(
        text.size.width,
        greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity)),
        reason: label,
      );
    }
  });

  testWidgets('shows the whole of each filter label at large text', (
    tester,
  ) async {
    final server = FakeProwlarr();
    final indexers = records(fixture('indexer'));
    const name = 'Torrentleech Unabridged Archive';
    indexers.first['name'] = name;
    server.routes['GET indexer'] = jsonAnswer(indexers);
    await _open(
      tester,
      server: server,
      size: const Size(320, 3000),
      textScale: 3,
    );

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();

    expectChipLabelsFit([name]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens on the indexers of the statistics, one of them', (
    tester,
  ) async {
    final harness = await _open(tester, parameters: const {'indexer': '1'});
    final names = [for (final record in records(fixture('indexer'))) record];
    final wanted = names.firstWhere((record) => record['id'] == 1);
    final other = names.firstWhere((record) => record['id'] == 2);

    expect(find.text(wanted['name']! as String), findsOneWidget);
    expect(find.text(other['name']! as String), findsNothing);
    expect(find.text('Show all indexers'), findsOneWidget);
    expect(harness.server.sent, isNot(contains('GET search')));

    await tester.tap(find.text('Show all indexers'));
    await tester.pumpAndSettle();

    expect(find.text(wanted['name']! as String), findsOneWidget);
    expect(find.text(other['name']! as String), findsOneWidget);
    expect(find.text('Show all indexers'), findsNothing);
  });

  testWidgets('opens on the search without a chosen indexer', (tester) async {
    await _open(tester, parameters: const {'indexer': 'x'});

    expect(
      find.textContaining('Search your indexers by title.'),
      findsOneWidget,
    );
    expect(find.text('Show all indexers'), findsNothing);
  });

  testWidgets('says nothing for an indexer the server no longer lists', (
    tester,
  ) async {
    await _open(tester, parameters: const {'indexer': '99'});

    expect(find.textContaining('may still have failed'), findsOneWidget);
    expect(find.text('Show all indexers'), findsOneWidget);
    expect(find.text('Turned on'), findsNothing);
  });

  testWidgets('follows a new indexer chosen while it is open', (tester) async {
    final harness = Harness();
    harness.server.routes['GET search'] = jsonAnswer(_results());
    final names = {
      for (final record in records(fixture('indexer')))
        record['id']! as int: record['name']! as String,
    };
    final choice = ValueNotifier<Map<String, String>>(const {'indexer': '1'});
    addTearDown(choice.dispose);
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final screen = ProwlarrModule().routes().single;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ArrTheme.light(),
          localizationsDelegates: const [
            ProwlarrLocalizations.delegate,
            ...uiLocalizationsDelegates,
          ],
          home: ValueListenableBuilder(
            valueListenable: choice,
            builder: (context, parameters, _) =>
                screen.builder(context, harness.context, parameters),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(names[1]!), findsOneWidget);
    expect(find.text(names[2]!), findsNothing);

    await tester.tap(find.widgetWithText(Tab, 'Search'));
    await tester.pumpAndSettle();
    choice.value = const {'indexer': '2'};
    await tester.pumpAndSettle();

    expect(find.text(names[2]!), findsOneWidget);
    expect(find.text(names[1]!), findsNothing);
    expect(find.text('Show all indexers'), findsOneWidget);
  });

  testWidgets(
    'follows a new indexer chosen while the Indexers tab is showing',
    (tester) async {
      final harness = Harness();
      harness.server.routes['GET search'] = jsonAnswer(_results());
      final names = {
        for (final record in records(fixture('indexer')))
          record['id']! as int: record['name']! as String,
      };
      final choice = ValueNotifier<Map<String, String>>(const {'indexer': '1'});
      addTearDown(choice.dispose);
      tester.view.physicalSize = const Size(400, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final screen = ProwlarrModule().routes().single;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ArrTheme.light(),
            localizationsDelegates: const [
              ProwlarrLocalizations.delegate,
              ...uiLocalizationsDelegates,
            ],
            home: ValueListenableBuilder(
              valueListenable: choice,
              builder: (context, parameters, _) =>
                  screen.builder(context, harness.context, parameters),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(names[1]!), findsOneWidget);
      expect(find.text(names[2]!), findsNothing);

      choice.value = const {'indexer': '2'};
      await tester.pumpAndSettle();

      expect(find.text(names[2]!), findsOneWidget);
      expect(find.text(names[1]!), findsNothing);
      expect(find.text('Show all indexers'), findsOneWidget);
    },
  );
}
