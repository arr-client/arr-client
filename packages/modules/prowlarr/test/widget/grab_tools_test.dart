import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:prowlarr/src/screens/grabs.dart';
import 'package:prowlarr/src/screens/prowlarr_source.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _key = 'zqSECRETkey';

const _titles = ['Alpha', 'Bravo', 'Charlie', 'Delta'];

List<Map<String, Object?>> _results([int extra = 0]) => [
  for (final (index, record) in records(fixture('search_mixed')).indexed)
    {
      ...record,
      'title': _titles[index],
      'indexer': index < 2 ? 'UsenetOne' : 'TorrentOne',
    },
  for (var index = 0; index < extra; index++)
    {
      ...records(fixture('search_mixed'))[0],
      'guid': 'http://redacted.invalid/extra$index',
      'title': 'Extra $index',
      'indexer': 'UsenetOne',
    },
];

List<Map<String, Object?>> _clients() {
  final wire = records(fixture('downloadclient_four'));
  for (final (index, name) in [
    'Stub blackhole',
    'Stub SAB',
    'Stub SAB off',
    'Stub SAB refusing',
  ].indexed) {
    wire[index]['name'] = name;
    wire[index]['fields'] = [
      {
        'name': 'apiKey',
        'label': 'API key',
        'value': _key,
        'type': 'textbox',
        'privacy': 'apiKey',
      },
    ];
    wire[index]['infoLink'] = 'https://tracker.test/?apikey=$_key';
  }
  return wire;
}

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

Widget _app(Harness harness, double textScale) {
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
        builder: (context) => screen.builder(context, harness.context, {}),
      ),
    ),
  );
}

Future<Harness> _open(
  WidgetTester tester, {
  FakeProwlarr? server,
  Size size = const Size(400, 4000),
  double textScale = 1,
  int extra = 0,
  bool openTools = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(server: server);
  harness.server.routes['GET search'] = jsonAnswer(_results(extra));
  harness.server.routes['GET downloadclient'] = jsonAnswer(_clients());
  await tester.pumpWidget(_app(harness, textScale));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).first, 'a');
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
  if (openTools) {
    await tester.tap(find.text('Filter and select'));
    await tester.pumpAndSettle();
  }
  harness.server.requests.clear();
  return harness;
}

Finder _row(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(ReleaseRow));

Finder _grabOf(String title) =>
    find.descendant(of: _row(title), matching: find.byType(TextButton));

Finder _boxOf(String title) =>
    find.descendant(of: _row(title), matching: find.byType(Checkbox));

Finder _dialogButton(String label) => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.widgetWithText(FilledButton, label),
);

List<String> _titlesShown(WidgetTester tester) => [
  for (final row in tester.widgetList<ReleaseRow>(find.byType(ReleaseRow)))
    row.release.title,
];

String _shown(WidgetTester tester) => [
  for (final widget in tester.allWidgets)
    if (widget case Text(:final data, :final semanticsLabel))
      '$data $semanticsLabel',
].join('\n');

Future<void> _settle(WidgetTester tester) => tester.pumpAndSettle();

Future<void> _selectMode(WidgetTester tester) async {
  await tester.tap(find.text('Select results to grab several'));
  await _settle(tester);
}

Future<void> _tick(WidgetTester tester, String title) async {
  await tester.ensureVisible(_boxOf(title));
  await _settle(tester);
  await tester.tap(_boxOf(title));
  await _settle(tester);
}

Future<void> _grabSelected(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(FilledButton, label));
  await _settle(tester);
}

List<Object?> _bulkBody(Harness harness) =>
    sentBody(harness.server.requests.last)! as List<Object?>;

void main() {
  group('result filters', () {
    testWidgets('keep the results of one protocol and ask nothing', (
      tester,
    ) async {
      final harness = await _open(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Torrent'));
      await _settle(tester);
      expect(_titlesShown(tester), ['Charlie', 'Delta']);
      expect(find.text('2 of 4 results shown'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Usenet'));
      await _settle(tester);
      expect(_titlesShown(tester), ['Alpha', 'Bravo']);

      await tester.tap(find.widgetWithText(ChoiceChip, 'All protocols'));
      await _settle(tester);
      expect(_titlesShown(tester), _titles);
      expect(find.text('4 results'), findsOneWidget);
      expect(harness.server.requests, isEmpty);
    });

    testWidgets('keep results holding every word, in title or indexer', (
      tester,
    ) async {
      final harness = await _open(tester);
      final words = find.widgetWithText(
        TextField,
        'Words in the title or indexer',
      );

      await tester.enterText(words, 'ALP');
      await _settle(tester);
      expect(_titlesShown(tester), ['Alpha']);

      await tester.enterText(words, 'torrentone  del');
      await _settle(tester);
      expect(_titlesShown(tester), ['Delta']);

      await tester.enterText(words, 'torrentone nothing');
      await _settle(tester);
      expect(_titlesShown(tester), isEmpty);
      expect(
        find.text(
          'No found result matches the filters. They are hidden, '
          'not lost.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Show all results'));
      await _settle(tester);
      expect(_titlesShown(tester), _titles);
      expect(tester.widget<TextField>(words).controller!.text, isEmpty);
      expect(harness.server.requests, isEmpty);
    });

    testWidgets('only offer the grab of what they show', (tester) async {
      final harness = await _open(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Torrent'));
      await _settle(tester);

      expect(_grabOf('Alpha'), findsNothing);
      expect(_grabOf('Charlie'), findsOneWidget);
      expect(harness.server.requests, isEmpty);
    });
  });

  group('grabbing one result', () {
    testWidgets('sends nothing until it is confirmed', (tester) async {
      final harness = await _open(tester);

      await tester.tap(_grabOf('Alpha'));
      await _settle(tester);
      expect(find.text('Grab this result?'), findsOneWidget);
      expect(harness.server.sent, isNot(contains('POST search')));

      await tester.tap(find.text('Cancel'));
      await _settle(tester);
      expect(harness.server.sent, isNot(contains('POST search')));
    });

    testWidgets('asks again when its outcome became unknown meanwhile', (
      tester,
    ) async {
      final harness = await _open(tester);
      harness.server.routes['POST search'] = failedAnswer(
        const OutcomeUnknown(),
      );
      final release = (await succeed(harness.indexers.search('a')))[0];
      harness.server.requests.clear();

      await tester.tap(_grabOf('Alpha'));
      await _settle(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AlertDialog)),
      );
      final source = ProwlarrSource(
        instanceId: instanceId,
        provider: harness.indexers,
        history: harness.history,
        setup: harness.setup,
        logger: harness.logger,
        cache: harness.cache,
      );
      await container.read(grabsProvider.notifier).grab(source, release);
      harness.server.requests.clear();

      await tester.tap(_dialogButton('Grab'));
      await _settle(tester);

      expect(harness.server.sent, isNot(contains('POST search')));
      expect(find.text('Grab this result again?'), findsOneWidget);
    });

    testWidgets('offers the clients that are on and of its protocol', (
      tester,
    ) async {
      await _open(tester);

      await tester.tap(_grabOf('Alpha'));
      await _settle(tester);

      expect(find.text('Prowlarr chooses'), findsOneWidget);
      expect(find.text('Stub SAB, priority 1'), findsOneWidget);
      expect(find.text('Stub SAB refusing, priority 5'), findsOneWidget);
      expect(find.text('Stub SAB off, priority 9'), findsNothing);
      expect(find.text('Stub blackhole, priority 1'), findsNothing);
      expect(find.textContaining(_key), findsNothing);
    });

    testWidgets('offers a torrent result only a torrent client', (
      tester,
    ) async {
      await _open(tester);

      await tester.tap(_grabOf('Charlie'));
      await _settle(tester);

      expect(find.text('Stub blackhole, priority 1'), findsOneWidget);
      expect(find.textContaining('Stub SAB'), findsNothing);
    });

    testWidgets('leaves the client to Prowlarr unless one is chosen', (
      tester,
    ) async {
      final harness = await _open(tester);

      await tester.tap(_grabOf('Alpha'));
      await _settle(tester);
      await tester.tap(_dialogButton('Grab'));
      await _settle(tester);

      expect(sentBody(harness.server.requests.last), {
        'guid': _results()[0]['guid'],
        'indexerId': _results()[0]['indexerId'],
      });
      expect(
        find.text(
          'Home accepted the grab of Alpha. Check the download client to see '
          'that the download started.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('sends the chosen client and names it in the answer', (
      tester,
    ) async {
      final harness = await _open(tester);

      await tester.tap(_grabOf('Alpha'));
      await _settle(tester);
      await tester.tap(find.text('Stub SAB refusing, priority 5'));
      await _settle(tester);
      await tester.tap(_dialogButton('Grab'));
      await _settle(tester);

      expect(sentBody(harness.server.requests.last), {
        'guid': _results()[0]['guid'],
        'indexerId': _results()[0]['indexerId'],
        'downloadClientId': 6,
      });
      expect(
        find.text(
          'Home accepted the grab of Alpha for the download client Stub SAB '
          'refusing. Check the download client to see that the download '
          'started.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('names the chosen client in a refusal, sent once', (
      tester,
    ) async {
      final harness = await _open(tester);
      harness.server.routes['POST search'] = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
        body: jsonEncode(fixture('grab_client_refused')),
      );

      await tester.tap(_grabOf('Alpha'));
      await _settle(tester);
      await tester.tap(find.text('Stub SAB, priority 1'));
      await _settle(tester);
      await tester.tap(_dialogButton('Grab'));
      await _settle(tester);

      expect(
        find.textContaining('Download client chosen: Stub SAB.'),
        findsOneWidget,
      );
      expect(
        harness.server.sent.where((it) => it == 'POST search'),
        hasLength(1),
      );
    });

    testWidgets('says so when the clients cannot be read', (tester) async {
      final harness = await _open(tester);
      harness.server.routes['GET downloadclient'] = failedAnswer(
        const ServerError(statusCode: 500),
      );

      await tester.tap(_grabOf('Alpha'));
      await _settle(tester);

      expect(
        find.text(
          'The app could not read the download clients, so Prowlarr chooses.',
        ),
        findsOneWidget,
      );
      expect(find.byType(RadioListTile<int?>), findsNothing);
      await tester.tap(_dialogButton('Grab'));
      await _settle(tester);
      expect(
        (sentBody(harness.server.requests.last)! as Map).keys,
        unorderedEquals(['guid', 'indexerId']),
      );
    });

    testWidgets('says so when no client takes the protocol', (tester) async {
      final harness = await _open(tester);
      harness.server.routes['GET downloadclient'] = jsonAnswer([_clients()[0]]);

      await tester.tap(_grabOf('Alpha'));
      await _settle(tester);

      expect(
        find.text(
          'No turned-on download client takes this protocol, so Prowlarr is '
          'likely to refuse the grab.',
        ),
        findsOneWidget,
      );
      expect(find.byType(RadioListTile<int?>), findsNothing);
    });

    testWidgets('offers no client for a result of unknown protocol', (
      tester,
    ) async {
      final harness = await _open(tester);
      final wire = _results();
      wire[0]['protocol'] = 'unknown';
      harness.server.routes['GET search'] = jsonAnswer(wire);
      await tester.enterText(find.byType(TextField).first, 'b');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await _settle(tester);

      await tester.tap(_grabOf('Alpha'));
      await _settle(tester);

      expect(
        find.text(
          'Prowlarr did not say the protocol of this result, so no client '
          'can be chosen here.',
        ),
        findsOneWidget,
      );
      expect(find.byType(RadioListTile<int?>), findsNothing);
    });

    testWidgets('shows nothing of a key in a client', (tester) async {
      await _open(tester);

      await tester.tap(_grabOf('Alpha'));
      await _settle(tester);
      await tester.tap(find.text('Stub SAB, priority 1'));
      await _settle(tester);

      expect(_shown(tester), isNot(contains(_key)));
    });

    testWidgets('does not lose the choice when the clients are read late', (
      tester,
    ) async {
      final server = _Server();
      final harness = await _open(tester, server: server);
      server.held['GET downloadclient'] = Completer();

      await tester.tap(_grabOf('Alpha'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Reading the download clients.'), findsOneWidget);

      server.held.remove('GET downloadclient')!.complete();
      await _settle(tester);
      expect(find.text('Stub SAB, priority 1'), findsOneWidget);
      expect(harness.server.sent, ['GET downloadclient']);
    });
  });

  group('grabbing several results', () {
    Future<void> pickTwo(WidgetTester tester) async {
      await _selectMode(tester);
      await _tick(tester, 'Alpha');
      await _tick(tester, 'Charlie');
    }

    testWidgets('selects results and counts them, and asks nothing', (
      tester,
    ) async {
      final harness = await _open(tester);

      await _selectMode(tester);
      expect(find.text('0 results selected'), findsOneWidget);
      expect(find.byType(Checkbox), findsNWidgets(4));
      expect(
        find.widgetWithText(FilledButton, 'Grab 0 results'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Grab 0 results'),
            )
            .onPressed,
        isNull,
      );

      await _tick(tester, 'Alpha');
      expect(find.text('1 result selected'), findsOneWidget);
      await _tick(tester, 'Charlie');
      expect(find.text('2 results selected'), findsOneWidget);
      expect(harness.server.sent.toSet(), {'GET downloadclient'});

      await tester.tap(find.text('Select none'));
      await _settle(tester);
      expect(find.text('0 results selected'), findsOneWidget);
      await tester.tap(find.text('Select all shown'));
      await _settle(tester);
      expect(find.text('4 results selected'), findsOneWidget);
      await tester.tap(find.text('Stop selecting'));
      await _settle(tester);
      expect(find.byType(Checkbox), findsNothing);
      expect(_grabOf('Alpha'), findsOneWidget);
    });

    testWidgets('selects only what the filters show', (tester) async {
      await _open(tester);

      await _selectMode(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Torrent'));
      await _settle(tester);
      await tester.tap(find.text('Select all shown'));
      await _settle(tester);
      expect(find.text('2 results selected'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'All protocols'));
      await _settle(tester);
      expect(find.text('2 results selected'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Usenet'));
      await _settle(tester);
      expect(find.text('0 results selected'), findsOneWidget);
    });

    testWidgets('never holds more than ten, whatever the filter hid', (
      tester,
    ) async {
      await _open(tester, extra: 10);
      final words = find.widgetWithText(
        TextField,
        'Words in the title or indexer',
      );

      await _selectMode(tester);
      await tester.enterText(words, 'extra');
      await _settle(tester);
      await tester.tap(find.text('Select all shown'));
      await _settle(tester);
      expect(find.text('10 results selected'), findsOneWidget);

      await tester.enterText(words, 'alpha');
      await _settle(tester);

      expect(find.text('0 results selected'), findsOneWidget);
      expect(
        find.text(
          '10 selected results are hidden by the filters and are not '
          'grabbed until they are shown again',
        ),
        findsOneWidget,
      );
      expect(tester.widget<Checkbox>(_boxOf('Alpha')).onChanged, isNull);

      await tester.enterText(words, '');
      await _settle(tester);

      expect(find.text('10 results selected'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Grab 10 results'),
            )
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('confirms with the count, the titles and the clients', (
      tester,
    ) async {
      final harness = await _open(tester);
      await pickTwo(tester);

      await _grabSelected(tester, 'Grab 2 results');

      expect(find.text('Grab 2 results?'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('Alpha\nCharlie'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('in one request, once'), findsOneWidget);
      expect(
        find.text(
          'Usenet, 1 result: Prowlarr chooses among Stub SAB, Stub SAB refusing.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Torrent, 1 result: Prowlarr chooses among Stub blackhole.'),
        findsOneWidget,
      );
      expect(harness.server.sent, isNot(contains('POST search/bulk')));

      await tester.tap(find.text('Cancel'));
      await _settle(tester);
      expect(harness.server.sent, isNot(contains('POST search/bulk')));
      expect(find.text('2 results selected'), findsOneWidget);
    });

    testWidgets('sends one request and lists every result', (tester) async {
      final harness = await _open(tester);
      harness.server.routes['POST search/bulk'] = jsonAnswer(
        fixture('bulk_partial'),
      );
      await _selectMode(tester);
      await _tick(tester, 'Alpha');
      await _tick(tester, 'Delta');

      await _grabSelected(tester, 'Grab 2 results');
      await tester.tap(_dialogButton('Grab 2'));
      await _settle(tester);

      expect(
        harness.server.sent.where((it) => it == 'POST search/bulk'),
        hasLength(1),
      );
      expect(_bulkBody(harness), [
        {
          'guid': _results()[0]['guid'],
          'indexerId': _results()[0]['indexerId'],
        },
        {
          'guid': _results()[3]['guid'],
          'indexerId': _results()[3]['indexerId'],
        },
      ]);
      expect(find.text('Result of the grab'), findsOneWidget);
      expect(find.text('Home accepted 1 of 2 results.'), findsOneWidget);
      expect(find.textContaining('Not reported as grabbed.'), findsOneWidget);
      expect(
        find.textContaining('Accepted. Check the download client'),
        findsOneWidget,
      );
      expect(
        find.textContaining('For some, the outcome is unknown.'),
        findsOneWidget,
      );
      expect(_shown(tester), isNot(contains(_key)));

      await tester.tap(find.text('Close'));
      await _settle(tester);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.text('Grab accepted'), findsOneWidget);
      expect(
        find.textContaining('may or may not have reached Prowlarr'),
        findsOneWidget,
      );
    });

    testWidgets('a refused bulk is not sent and may be grabbed again', (
      tester,
    ) async {
      final harness = await _open(tester);
      harness.server.routes['POST search/bulk'] = failedAnswer(
        const Validation(['redacted']),
        status: 400,
        body: jsonEncode(fixture('bulk_refused')),
      );
      await pickTwo(tester);

      await _grabSelected(tester, 'Grab 2 results');
      await tester.tap(_dialogButton('Grab 2'));
      await _settle(tester);

      expect(find.text('Home accepted 0 of 2 results.'), findsOneWidget);
      expect(
        find.text('Prowlarr refused the request and grabbed none of them.'),
        findsNWidgets(2),
      );
      expect(
        find.textContaining('For some, the outcome is unknown.'),
        findsNothing,
      );
      await tester.tap(find.text('Close'));
      await _settle(tester);
      expect(_grabOf('Alpha'), findsOneWidget);
      expect(_grabOf('Charlie'), findsOneWidget);
      expect(
        harness.server.sent.where((it) => it == 'POST search/bulk'),
        hasLength(1),
      );
    });

    testWidgets('an unreached Prowlarr is not sent', (tester) async {
      final harness = await _open(tester);
      harness.server.routes['POST search/bulk'] = failedAnswer(
        const Unreachable(connectionFailed: true),
      );
      await pickTwo(tester);

      await _grabSelected(tester, 'Grab 2 results');
      await tester.tap(_dialogButton('Grab 2'));
      await _settle(tester);

      expect(find.textContaining('Not sent: '), findsNWidgets(2));
      expect(
        find.textContaining('For some, the outcome is unknown.'),
        findsNothing,
      );
    });

    testWidgets('an unknown outcome is never sent again', (tester) async {
      final harness = await _open(tester);
      harness.server.routes['POST search/bulk'] = failedAnswer(
        const OutcomeUnknown(),
      );
      await pickTwo(tester);

      await _grabSelected(tester, 'Grab 2 results');
      await tester.tap(_dialogButton('Grab 2'));
      await _settle(tester);

      expect(find.text('Home accepted 0 of 2 results.'), findsOneWidget);
      expect(find.textContaining('Outcome unknown.'), findsNWidgets(2));
      expect(
        find.textContaining('For some, the outcome is unknown.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Close'));
      await _settle(tester);

      await _selectMode(tester);
      expect(
        find.text(
          'An earlier grab of this is of unknown outcome. Grab it alone to '
          'repeat it.',
        ),
        findsNWidgets(2),
      );
      expect(tester.widget<Checkbox>(_boxOf('Alpha')).onChanged, isNull);
      expect(tester.widget<Checkbox>(_boxOf('Charlie')).onChanged, isNull);
      await tester.tap(find.text('Select all shown'));
      await _settle(tester);
      expect(find.text('2 results selected'), findsOneWidget);
      await _grabSelected(tester, 'Grab 2 results');
      await tester.tap(_dialogButton('Grab 2'));
      await _settle(tester);
      await tester.tap(find.text('Close'));
      await _settle(tester);

      expect(
        harness.server.sent.where((it) => it == 'POST search/bulk'),
        hasLength(2),
      );
      expect(_bulkBody(harness), hasLength(2));
      expect(
        [for (final item in _bulkBody(harness)) (item! as Map)['guid']],
        [_results()[1]['guid'], _results()[3]['guid']],
      );
    });

    for (final failure in const <ServiceFailure>[
      ServerError(statusCode: 500),
      NotFound(),
    ]) {
      testWidgets('treats ${failure.runtimeType} as unknown, not as refused', (
        tester,
      ) async {
        final harness = await _open(tester);
        harness.server.routes['POST search/bulk'] = failedAnswer(failure);
        await pickTwo(tester);

        await _grabSelected(tester, 'Grab 2 results');
        await tester.tap(_dialogButton('Grab 2'));
        await _settle(tester);

        expect(find.textContaining('Outcome unknown.'), findsNWidgets(2));
        expect(find.textContaining('Not sent: '), findsNothing);
      });
    }

    testWidgets('keeps the rows busy while the answer is awaited', (
      tester,
    ) async {
      final server = _Server();
      final harness = await _open(tester, server: server);
      server.routes['POST search/bulk'] = jsonAnswer(fixture('bulk_partial'));
      server.held['POST search/bulk'] = Completer();
      await _selectMode(tester);
      await _tick(tester, 'Charlie');
      await _tick(tester, 'Delta');

      await _grabSelected(tester, 'Grab 2 results');
      await tester.tap(_dialogButton('Grab 2'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Sending the grab'), findsNWidgets(2));
      expect(find.byType(Checkbox), findsNWidgets(2));
      server.held.remove('POST search/bulk')!.complete();
      await _settle(tester);
      expect(
        harness.server.sent.where((it) => it == 'POST search/bulk'),
        hasLength(1),
      );
    });

    testWidgets('takes at most ten results', (tester) async {
      await _open(tester, extra: 8);

      await _selectMode(tester);
      await tester.tap(find.text('Select all shown'));
      await _settle(tester);

      expect(find.text('10 results selected'), findsOneWidget);
      expect(
        find.text('At most 10 results can be grabbed in one go.'),
        findsWidgets,
      );
      expect(
        find.text('At most 10 results can be grabbed in one go.'),
        findsAtLeastNWidgets(3),
      );
      final enabled = [
        for (final box in tester.widgetList<Checkbox>(find.byType(Checkbox)))
          if (box.onChanged != null) box,
      ];
      expect(enabled.where((box) => box.value != true), isEmpty);
    });

    testWidgets('does not offer a result no turned-on client takes', (
      tester,
    ) async {
      final harness = await _open(tester);
      harness.server.routes['GET downloadclient'] = jsonAnswer([_clients()[1]]);

      await _selectMode(tester);

      expect(tester.widget<Checkbox>(_boxOf('Alpha')).onChanged, isNotNull);
      expect(tester.widget<Checkbox>(_boxOf('Charlie')).onChanged, isNull);
      expect(
        find.text(
          'No turned-on download client takes this protocol, so it cannot be '
          'grabbed.',
        ),
        findsNWidgets(2),
      );
    });

    testWidgets('does not offer a result of unknown protocol', (tester) async {
      final harness = await _open(tester);
      final wire = _results();
      wire[0]['protocol'] = 'unknown';
      harness.server.routes['GET search'] = jsonAnswer(wire);
      await tester.enterText(find.byType(TextField).first, 'b');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await _settle(tester);

      await _selectMode(tester);

      expect(tester.widget<Checkbox>(_boxOf('Alpha')).onChanged, isNull);
      expect(
        find.textContaining('so it cannot be grabbed with others'),
        findsOneWidget,
      );
    });

    testWidgets('leaves select mode on a new search', (tester) async {
      await _open(tester);
      await pickTwo(tester);

      await tester.enterText(find.byType(TextField).first, 'b');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await _settle(tester);

      expect(find.byType(Checkbox), findsNothing);
    });

    testWidgets('cannot be selected from results being searched again', (
      tester,
    ) async {
      final server = _Server();
      await _open(tester, server: server);
      server.held['GET search'] = Completer();

      await tester.enterText(find.byType(TextField).first, 'a');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();

      final start = find.ancestor(
        of: find.text('Select results to grab several'),
        matching: find.byWidgetPredicate((widget) => widget is TextButton),
      );
      expect(tester.widget<TextButton>(start).onPressed, isNull);
      server.held.remove('GET search')!.complete();
      await _settle(tester);
      expect(tester.widget<TextButton>(start).onPressed, isNotNull);
    });

    testWidgets('says that the sent ones are not sent again', (tester) async {
      final harness = await _open(tester);
      harness.server.routes['POST search/bulk'] = jsonAnswer(
        fixture('bulk_two'),
      );
      await pickTwo(tester);
      await _grabSelected(tester, 'Grab 2 results');
      await tester.tap(_dialogButton('Grab 2'));
      await _settle(tester);
      await tester.tap(find.text('Close'));
      await _settle(tester);

      await _selectMode(tester);
      await tester.tap(find.text('Select all shown'));
      await _settle(tester);

      expect(find.text('2 results selected'), findsOneWidget);
      expect(find.text('Grab accepted'), findsNWidgets(2));
    });
  });

  group('on a small screen with large text', () {
    const size = Size(320, 8000);

    testWidgets('shows the filters, the selection and the dialogs', (
      tester,
    ) async {
      final harness = await _open(tester, size: size, textScale: 3);
      harness.server.routes['POST search/bulk'] = jsonAnswer(
        fixture('bulk_partial'),
      );

      await _selectMode(tester);
      await _tick(tester, 'Alpha');
      await _tick(tester, 'Delta');
      expect(tester.takeException(), isNull);
      expectTextFits(find.byType(RichText));

      await _grabSelected(tester, 'Grab 2 results');
      expect(tester.takeException(), isNull);
      expectTextFits(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(RichText),
        ),
      );
      await tester.tap(_dialogButton('Grab 2'));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expectTextFits(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(RichText),
        ),
      );
    });

    testWidgets('shows the choice of a client', (tester) async {
      await _open(tester, size: size, textScale: 3);

      await tester.ensureVisible(_grabOf('Alpha'));
      await _settle(tester);
      await tester.tap(_grabOf('Alpha'));
      await _settle(tester);

      expect(tester.takeException(), isNull);
      expectTextFits(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(RichText),
        ),
      );
    });

    testWidgets('shows the filter chips and the empty filter', (tester) async {
      await _open(tester, size: size, textScale: 3);

      await tester.enterText(
        find.widgetWithText(TextField, 'Words in the title or indexer'),
        'nothing',
      );
      await _settle(tester);

      expect(tester.takeException(), isNull);
      expectChipLabelsFit(['All protocols', 'Torrent', 'Usenet']);
    });
  });

  group('for a screen reader', () {
    testWidgets('names the checkbox and the count', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(tester);

      await _selectMode(tester);
      await _tick(tester, 'Alpha');

      expect(
        tester.getSemantics(find.bySemanticsLabel('Select: Alpha')),
        isSemantics(
          label: 'Select: Alpha',
          hasCheckedState: true,
          isChecked: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Select: Bravo')),
        isSemantics(
          label: 'Select: Bravo',
          hasCheckedState: true,
          isChecked: false,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester
            .getSemantics(find.text('1 result selected'))
            .flagsCollection
            .isLiveRegion,
        isTrue,
      );
      semantics.dispose();
    });

    testWidgets('reads the answer of a batch as a title and its results', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final harness = await _open(tester);
      harness.server.routes['POST search/bulk'] = jsonAnswer(
        fixture('bulk_partial'),
      );
      await _selectMode(tester);
      await _tick(tester, 'Alpha');
      await _tick(tester, 'Delta');
      await _grabSelected(tester, 'Grab 2 results');
      await tester.tap(_dialogButton('Grab 2'));
      await _settle(tester);

      final label = tester
          .getSemantics(
            find
                .ancestor(
                  of: find.text('Alpha').last,
                  matching: find.byType(MergeSemantics),
                )
                .first,
          )
          .label;

      expect(label, contains('Alpha'));
      expect(label, contains('Not reported as grabbed.'));
      semantics.dispose();
    });
  });
}
