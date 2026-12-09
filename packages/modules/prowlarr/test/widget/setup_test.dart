import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _key = 'zqSECRETkey';
const _address = 'http://stub-host.invalid:8989/zq';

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
  Harness? harness,
  Size size = const Size(400, 3000),
  double textScale = 1,
  String tab = 'Setup',
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final opened = harness ?? Harness();
  await tester.pumpWidget(_app(opened, textScale: textScale));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.widgetWithText(Tab, tab));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(Tab, tab));
  await tester.pumpAndSettle();
  return opened;
}

String _shown(WidgetTester tester) => [
  for (final widget in tester.allWidgets)
    if (widget case Text(:final data, :final semanticsLabel))
      '$data $semanticsLabel',
].join('\n');

Color? _tint(WidgetTester tester, String title) =>
    tester.widget<ListTile>(find.widgetWithText(ListTile, title)).tileColor;

void main() {
  const colors = ItemStateColors.light;

  String application() =>
      records(fixture('applications')).single['name']! as String;
  List<String> clients() => [
    for (final record in records(fixture('downloadclient')))
      record['name']! as String,
  ];
  List<String> tags() => [
    for (final record in records(fixture('tag_detail')))
      record['label']! as String,
  ];

  testWidgets('lists the applications, download clients and tags', (
    tester,
  ) async {
    await _open(tester);

    expect(find.text('Applications'), findsOneWidget);
    expect(find.text('Download clients'), findsOneWidget);
    expect(find.text('Tags'), findsOneWidget);
    expect(find.widgetWithText(ListTile, application()), findsOneWidget);
    expect(find.text('Sonarr'), findsOneWidget);
    expect(find.text('Adds and removes indexers only'), findsOneWidget);
    expect(find.text('Tags: ${tags().first}'), findsOneWidget);
    expect(find.text('Torrent'), findsOneWidget);
    expect(find.text('Usenet'), findsOneWidget);
    expect(find.text('Priority 25'), findsOneWidget);
    expect(find.text('Priority 5'), findsOneWidget);
    expect(find.text('Turned on'), findsOneWidget);
    expect(find.text('Turned off in Prowlarr'), findsOneWidget);
    expect(find.text('Applications: $application()'), findsNothing);
    expect(find.text('Applications: ${application()}'), findsOneWidget);
    expect(find.text('Not used by anything'), findsOneWidget);
  });

  testWidgets('colours each row by what it says, with an icon and a word', (
    tester,
  ) async {
    await _open(tester);

    expect(_tint(tester, application()), colors.partial.container);
    final names = clients();
    expect(_tint(tester, names[0]), colors.unmonitored.container);
    expect(_tint(tester, names[1]), colors.downloaded.container);
    expect(_tint(tester, tags()[0]), colors.unreleased.container);
    expect(_tint(tester, tags()[1]), colors.unmonitored.container);
    for (final icon in [
      Icons.sync_alt,
      Icons.block,
      Icons.check_circle_outline,
      Icons.sell_outlined,
    ]) {
      expect(find.byIcon(icon), findsWidgets);
    }
  });

  testWidgets('shows the sync level of every kind of application', (
    tester,
  ) async {
    final base = records(fixture('applications')).single;
    final wire = [
      for (final (index, level) in ['disabled', 'fullSync', 'addOnly'].indexed)
        {
          ...base,
          'id': index + 1,
          'name': 'App $index',
          'syncLevel': level,
          'tags': <int>[],
        },
      {...base, 'id': 4, 'name': 'App 3', 'enable': false},
    ];
    final harness = Harness()
      ..server.routes['GET applications'] = jsonAnswer(wire);
    await _open(tester, harness: harness);

    expect(_tint(tester, 'App 0'), colors.unmonitored.container);
    expect(_tint(tester, 'App 1'), colors.downloaded.container);
    expect(_tint(tester, 'App 2'), colors.partial.container);
    expect(_tint(tester, 'App 3'), colors.unmonitored.container);
    expect(find.text('Sync is turned off'), findsOneWidget);
    expect(find.text('Keeps its indexers fully in step'), findsOneWidget);
    expect(find.text('Turned off in Prowlarr'), findsWidgets);
    expect(
      find.text('No tags, so it receives every indexer'),
      findsNWidgets(3),
    );
  });

  testWidgets('shows a problem Prowlarr reports for an application', (
    tester,
  ) async {
    final harness = Harness()
      ..server.routes['GET health'] = jsonAnswer([
        {
          'source': 'ApplicationStatusCheck',
          'type': 'error',
          'message':
              'Applications unavailable due to failures: ${application()}',
          'wikiUrl': 'https://redacted.invalid/1',
        },
      ]);
    await _open(tester, harness: harness);

    expect(_tint(tester, application()), colors.missing.container);
    expect(
      find.text(
        'Prowlarr reports a problem: Applications unavailable due to '
        'failures: ${application()}',
      ),
      findsOneWidget,
    );
    expect(find.text('Adds and removes indexers only'), findsOneWidget);
    expect(find.textContaining('problem with its applications'), findsNothing);
  });

  testWidgets('shows a problem with applications that names none', (
    tester,
  ) async {
    final harness = Harness()
      ..server.routes['GET health'] = jsonAnswer([
        {
          'source': 'ApplicationLongTermStatusCheck',
          'type': 'warning',
          'message': 'Applications unavailable for a long time: Elsewhere',
        },
      ]);
    await _open(tester, harness: harness);

    expect(
      find.text(
        'Prowlarr reports a problem with its applications: Applications '
        'unavailable for a long time: Elsewhere',
      ),
      findsOneWidget,
    );
    expect(_tint(tester, application()), colors.partial.container);
  });

  testWidgets('names what uses a tag, by name, and counts the rest', (
    tester,
  ) async {
    final wire = records(fixture('tag_detail'));
    wire[1]['indexerIds'] = [2, 99];
    wire[1]['indexerProxyIds'] = [1];
    wire[1]['notificationIds'] = [1, 2];
    final harness = Harness()
      ..server.routes['GET tag/detail'] = jsonAnswer(wire);
    await _open(tester, harness: harness);

    expect(find.textContaining('Indexers: redacted-'), findsOneWidget);
    expect(find.textContaining('Indexer 99'), findsOneWidget);
    expect(find.text('3 notifications or proxies'), findsOneWidget);
    expect(find.text('Not used by anything'), findsNothing);
  });

  testWidgets('says so where there is nothing set up', (tester) async {
    final harness = Harness()
      ..server.routes['GET applications'] = jsonAnswer(<Object?>[])
      ..server.routes['GET downloadclient'] = jsonAnswer(<Object?>[])
      ..server.routes['GET tag/detail'] = jsonAnswer(<Object?>[]);
    await _open(tester, harness: harness);

    expect(
      find.text(
        'No applications are set up in Prowlarr, so its indexers are not '
        'copied to any app.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Prowlarr has no download clients, so a grab from here is refused.',
      ),
      findsOneWidget,
    );
    expect(find.text('Prowlarr has no tags.'), findsOneWidget);
  });

  testWidgets('reports a section that cannot be read and reads it again', (
    tester,
  ) async {
    final harness = Harness();
    harness.server.routes['GET downloadclient'] = failedAnswer(
      const Unreachable(),
    );
    await _open(tester, harness: harness);

    expect(find.text('Download clients could not be read.'), findsOneWidget);
    expect(find.widgetWithText(ListTile, application()), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    harness.server.routes['GET downloadclient'] = jsonAnswer(
      fixture('downloadclient'),
    );
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Download clients could not be read.'), findsNothing);
    expect(find.widgetWithText(ListTile, clients().first), findsOneWidget);
  });

  testWidgets('keeps what it showed when a refresh fails', (tester) async {
    final harness = await _open(tester);

    harness.server.down = failedAnswer(const Unreachable());
    await tester.tap(find.text('Refresh'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ListTile, application()), findsOneWidget);
    expect(find.text('Applications could not be read.'), findsOneWidget);

    harness.server.down = null;
    await tester.tap(find.text('Refresh'));
    await tester.pumpAndSettle();
    expect(find.text('Applications could not be read.'), findsNothing);
  });

  testWidgets('writes nothing and starts no sync', (tester) async {
    final harness = await _open(tester);

    await tester.tap(find.text('Refresh'));
    await tester.pumpAndSettle();

    expect(harness.server.requests, isNotEmpty);
    for (final request in harness.server.requests) {
      expect(request.method, HttpMethod.get);
      expect(request.body, isNull);
      expect(request.path, isNot(contains('command')));
    }
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(Switch), findsNothing);
    expect(find.byType(IconButton), findsNothing);
  });

  testWidgets('shows, logs and stores no key, password or address', (
    tester,
  ) async {
    Map<String, Object?> seeded(Map<String, Object?> record) => {
      ...record,
      'fields': [
        {'name': 'apiKey', 'value': _key},
        {'name': 'baseUrl', 'value': _address},
        {'name': 'password', 'value': _key},
      ],
      'apiKey': _key,
      'baseUrl': _address,
      'infoLink': '$_address?apikey=$_key',
      'configContract': _key,
    };
    final harness = Harness()
      ..server.routes['GET applications'] = jsonAnswer([
        for (final r in records(fixture('applications'))) seeded(r),
      ])
      ..server.routes['GET downloadclient'] = jsonAnswer([
        for (final r in records(fixture('downloadclient'))) seeded(r),
      ])
      ..server.routes['GET tag/detail'] = jsonAnswer([
        for (final r in records(fixture('tag_detail'))) seeded(r),
      ]);
    final semantics = tester.ensureSemantics();
    await _open(tester, harness: harness);

    expect(find.widgetWithText(ListTile, application()), findsOneWidget);
    final everything = [
      _shown(tester),
      for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
        tester.getSemantics(find.byWidget(tile)).label,
    ].join('\n');
    expect(everything, isNot(contains(_key)));
    expect(everything, isNot(contains('stub-host')));
    expect(harness.logger.lines.join(), isNot(contains(_key)));
    expect(harness.cache.used, isEmpty);
    semantics.dispose();
  });

  testWidgets('puts the tag names on the indexers', (tester) async {
    final wire = records(fixture('tag_detail'));
    wire[0]['indexerIds'] = [2];
    wire[1]['indexerIds'] = [2, 1];
    final harness = Harness()
      ..server.routes['GET tag/detail'] = jsonAnswer(wire);
    await _open(tester, harness: harness, tab: 'Indexers');

    expect(find.text('Tags: ${tags()[0]}, ${tags()[1]}'), findsOneWidget);
    expect(find.text('Tags: ${tags()[1]}'), findsOneWidget);
    expect(find.byIcon(Icons.sell_outlined), findsNWidgets(2));
  });

  testWidgets('leaves the indexers as they were where tags cannot be read', (
    tester,
  ) async {
    final harness = Harness();
    harness.server.routes['GET tag/detail'] = failedAnswer(const Unreachable());
    await _open(tester, harness: harness, tab: 'Indexers');

    expect(find.textContaining('Tags:'), findsNothing);
    expect(find.text('Turned on'), findsWidgets);
  });

  testWidgets('fits 320 dp at 300 percent text, labelled and tappable', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final wire = records(fixture('applications'));
    wire[0]['name'] =
        'A very long application name that has to wrap onto many lines';
    final harness = Harness()
      ..server.routes['GET applications'] = jsonAnswer(wire)
      ..server.routes['GET health'] = jsonAnswer([
        {
          'source': 'ApplicationStatusCheck',
          'type': 'warning',
          'message':
              'Applications unavailable due to failures: ${wire[0]['name']}',
        },
      ]);
    await _open(
      tester,
      harness: harness,
      size: const Size(320, 640),
      textScale: 3,
    );

    final scrollable = find.descendant(
      of: find.byType(RefreshIndicator),
      matching: find.byType(Scrollable),
    );
    final tile = find.widgetWithText(ListTile, wire[0]['name']! as String);
    await tester.scrollUntilVisible(tile, 200, scrollable: scrollable);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expectTextFits(find.descendant(of: tile, matching: find.byType(RichText)));
    final label = tester.getSemantics(tile).label;
    expect(label, contains('Sonarr'));
    expect(label, contains('Prowlarr reports a problem'));
    expect(label, contains(tags()[0]));
    await tester.scrollUntilVisible(
      find.text('Not used by anything'),
      200,
      scrollable: find.descendant(
        of: find.byType(RefreshIndicator),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Not used by anything'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
