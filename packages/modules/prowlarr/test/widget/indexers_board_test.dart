import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _secret = 'zqSECRETkey';

enum _Look { light, dark, trueBlack }

ThemeData _theme(_Look look) => switch (look) {
  _Look.light => ArrTheme.light(),
  _Look.dark => ArrTheme.dark(),
  _Look.trueBlack => ArrTheme.dark(trueBlack: true),
};

ItemStateColors _colors(_Look look) =>
    look == _Look.light ? ItemStateColors.light : ItemStateColors.dark;

Widget _app(Harness harness, {double textScale = 1, _Look look = _Look.light}) {
  final screen = ProwlarrModule().routes().single;
  return ProviderScope(
    child: MaterialApp(
      theme: _theme(look),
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

Future<void> _openIndexers(
  WidgetTester tester,
  Harness harness, {
  Size size = const Size(400, 3000),
  double textScale = 1,
  _Look look = _Look.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(harness, textScale: textScale, look: look));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.widgetWithText(Tab, 'Indexers'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(Tab, 'Indexers'));
  await tester.pumpAndSettle();
}

List<Map<String, Object?>> _wire() {
  final wire = records(fixture('indexer'));
  wire[0]
    ..['name'] = 'Bravo'
    ..['privacy'] = 'public'
    ..['priority'] = 30;
  wire[1]
    ..['name'] = 'Alpha'
    ..['privacy'] = 'semiPrivate'
    ..['priority'] = 5
    ..['enable'] = false;
  return wire;
}

Harness _harness({UnusedCache? cache, List<Map<String, Object?>>? wire}) {
  final harness = Harness(cache: cache);
  harness.server.routes['GET indexer'] = jsonAnswer(wire ?? _wire());
  harness.server.routes['GET indexerstatus'] = jsonAnswer([]);
  return harness;
}

final _list = find
    .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
    .first;

Color? _tint(WidgetTester tester, String name) => tester
    .widget<Material>(
      find.ancestor(of: find.text(name), matching: find.byType(Material)).first,
    )
    .color;

List<String> _order(WidgetTester tester, List<String> names) {
  final at = {
    for (final name in names)
      if (find.text(name).evaluate().isNotEmpty)
        name: tester.getTopLeft(find.text(name)).dy,
  };
  return (at.keys.toList()..sort((a, b) => at[a]!.compareTo(at[b]!)));
}

Future<void> _tapChip(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows each indexer as a coloured row with its facts', (
    tester,
  ) async {
    final harness = _harness();
    harness.server.routes['GET indexerstatus'] = jsonAnswer([
      {'indexerId': 2, 'disabledTill': '2999-01-01T00:00:00Z'},
    ]);

    await _openIndexers(tester, harness);

    expect(find.byType(StateAccent), findsNWidgets(2));
    expect(find.textContaining('Paused after failures'), findsOneWidget);
    expect(find.text('Turned off in Prowlarr'), findsOneWidget);
    expect(find.text('Torrent'), findsOneWidget);
    expect(find.text('Usenet'), findsOneWidget);
    expect(find.text('Public'), findsOneWidget);
    expect(find.text('Semi-private'), findsOneWidget);
    expect(find.text('Priority 30'), findsOneWidget);
    expect(find.text('Priority 5'), findsOneWidget);
    expect(find.text('Movies'), findsNWidgets(2));
    expect(find.text('TV'), findsNWidgets(2));
    expect(find.text('Audio'), findsNothing);
    expect(find.text('Books'), findsNothing);
    expect(find.byIcon(Icons.pause_circle_outline), findsWidgets);
    expect(find.byIcon(Icons.block), findsWidgets);
    expect(find.byIcon(Icons.lock_open), findsOneWidget);
    expect(find.byIcon(Icons.lock_clock), findsOneWidget);
  });

  for (final look in _Look.values) {
    testWidgets('tints and badges each state in ${look.name}', (tester) async {
      final harness = _harness();
      final wire = records(fixture('indexer'));
      wire[0]['name'] = 'Bravo';
      wire[1]
        ..['name'] = 'Alpha'
        ..['enable'] = false;
      wire.add({...wire[0], 'id': 3, 'name': 'Charlie'});
      harness.server.routes['GET indexer'] = jsonAnswer(wire);
      harness.server.routes['GET indexerstatus'] = jsonAnswer([
        {'indexerId': 2, 'disabledTill': '2999-01-01T00:00:00Z'},
      ]);

      await _openIndexers(tester, harness, look: look);

      final colors = _colors(look);
      expect(_tint(tester, 'Bravo'), colors.needsAttention.container);
      expect(_tint(tester, 'Alpha'), colors.unmonitored.container);
      expect(_tint(tester, 'Charlie'), colors.downloaded.container);
      final badges = tester.widgetList<StateBadge>(find.byType(StateBadge));
      expect(badges.map((badge) => badge.icon).toSet(), {
        Icons.pause_circle_outline,
        Icons.block,
        Icons.check_circle_outline,
      });
      expect(badges.map((badge) => badge.tone.accent).toSet(), {
        colors.needsAttention.accent,
        colors.unmonitored.accent,
        colors.downloaded.accent,
      });
      final word = tester.widget<Text>(find.text('Turned on'));
      expect(word.style?.color, colors.downloaded.onContainer);
      expect(find.text('Turned on'), findsOneWidget);
      expect(find.textContaining('Paused after failures'), findsOneWidget);
      expect(find.text('Turned off in Prowlarr'), findsOneWidget);
    });
  }

  testWidgets('says the state first to a screen reader, whole', (tester) async {
    final harness = _harness();
    final semantics = tester.ensureSemantics();

    await _openIndexers(tester, harness);

    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Turned off in Prowlarr\. Alpha\. Torrent, Semi-private, Priority 5, Movies, TV',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Turned on\. Bravo\. Usenet, Public, Priority 30, Movies, TV'),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('counts on, paused, off and all, and a tap filters', (
    tester,
  ) async {
    final harness = _harness();
    final wire = _wire();
    wire.add({...wire[0], 'id': 3, 'name': 'Charlie'});
    harness.server.routes['GET indexer'] = jsonAnswer(wire);
    harness.server.routes['GET indexerstatus'] = jsonAnswer([
      {'indexerId': 2, 'disabledTill': '2999-01-01T00:00:00Z'},
    ]);

    await _openIndexers(tester, harness);

    expect(find.text('All: 3'), findsOneWidget);
    expect(find.text('Turned on: 1'), findsOneWidget);
    expect(find.text('Paused: 1'), findsOneWidget);
    expect(find.text('Turned off: 1'), findsOneWidget);
    expect(find.byType(StateAccent), findsNWidgets(3));

    await _tapChip(tester, 'Paused: 1');
    expect(find.byType(StateAccent), findsOneWidget);
    expect(find.text('Bravo'), findsOneWidget);
    expect(find.text('Paused: 1'), findsOneWidget);

    await _tapChip(tester, 'Turned off: 1');
    expect(find.byType(StateAccent), findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget);

    await _tapChip(tester, 'Turned off: 1');
    expect(find.byType(StateAccent), findsNWidgets(3));
  });

  testWidgets('counts a time in the past as turned on', (tester) async {
    final harness = _harness();
    harness.server.routes['GET indexerstatus'] = jsonAnswer([
      {'indexerId': 2, 'disabledTill': '2001-01-01T00:00:00Z'},
    ]);

    await _openIndexers(tester, harness);

    expect(find.text('Paused: 0'), findsOneWidget);
    expect(find.text('Turned on: 1'), findsOneWidget);
  });

  testWidgets('sorts by name, priority and state, and finds by name', (
    tester,
  ) async {
    final harness = _harness();
    final wire = _wire();
    wire.add({...wire[0], 'id': 3, 'name': 'Charlie', 'priority': 5});
    harness.server.routes['GET indexer'] = jsonAnswer(wire);
    const names = ['Alpha', 'Bravo', 'Charlie'];

    await _openIndexers(tester, harness);
    expect(_order(tester, names), ['Alpha', 'Bravo', 'Charlie']);

    await _tapChip(tester, 'Priority');
    expect(_order(tester, names), ['Alpha', 'Charlie', 'Bravo']);

    await _tapChip(tester, 'State');
    expect(_order(tester, names), ['Bravo', 'Charlie', 'Alpha']);

    await tester.enterText(find.byType(TextField), 'ch');
    await tester.pumpAndSettle();
    expect(find.byType(StateAccent), findsOneWidget);
    expect(find.text('Charlie'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'nothing');
    await tester.pumpAndSettle();
    expect(find.text('No indexer matches these choices.'), findsOneWidget);
    await tester.tap(find.text('Show every indexer'));
    await tester.pumpAndSettle();
    expect(find.byType(StateAccent), findsNWidgets(3));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
  });

  testWidgets('keeps the sort and the state for next time', (tester) async {
    final cache = UnusedCache();
    final first = _harness(cache: cache);
    final wire = _wire();
    wire.add({...wire[0], 'id': 3, 'name': 'Charlie', 'priority': 5});
    first.server.routes['GET indexer'] = jsonAnswer(wire);
    await _openIndexers(tester, first);
    await _tapChip(tester, 'Priority');
    await _tapChip(tester, 'Turned on: 2');
    await tester.pumpWidget(const SizedBox());

    final second = _harness(cache: cache);
    second.server.routes['GET indexer'] = jsonAnswer(wire);
    await _openIndexers(tester, second);

    expect(find.byType(StateAccent), findsNWidgets(2));
    expect(find.text('Alpha'), findsNothing);
    expect(_order(tester, ['Bravo', 'Charlie']), ['Charlie', 'Bravo']);
    final saved = jsonDecode(cache.documents['prowlarr.indexers.view']!.value);
    expect(saved, {'sort': 'priority', 'state': 'working'});
  });

  testWidgets('ignores a saved choice it cannot read', (tester) async {
    for (final body in ['[', '[]', '{"sort":"x","state":"y"}']) {
      final cache = UnusedCache();
      cache.documents['prowlarr.indexers.view'] = Cached(
        body,
        fetchedAt: DateTime.utc(2026),
      );
      await _openIndexers(tester, _harness(cache: cache));

      expect(find.byType(StateAccent), findsNWidgets(2), reason: body);
      expect(_order(tester, ['Alpha', 'Bravo']), ['Alpha', 'Bravo']);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('still works when the saved choice cannot be read or written', (
    tester,
  ) async {
    final cache = UnusedCache()..documentFailure = Exception('disk');
    final harness = _harness(cache: cache);

    await _openIndexers(tester, harness);
    await _tapChip(tester, 'Priority');

    expect(find.byType(StateAccent), findsNWidgets(2));
    expect(_order(tester, ['Alpha', 'Bravo']), ['Alpha', 'Bravo']);
    expect(tester.takeException(), isNull);
  });

  group('without the server', () {
    testWidgets('keeps the last list and says how old it is', (tester) async {
      final cache = UnusedCache();
      await _openIndexers(tester, _harness(cache: cache));
      expect(cache.documents.keys, contains('prowlarr.indexers'));
      await tester.pumpWidget(const SizedBox());
      cache.documents['prowlarr.indexers'] = Cached(
        cache.documents['prowlarr.indexers']!.value,
        fetchedAt: DateTime.now().subtract(const Duration(hours: 3)),
      );
      final offline = _harness(cache: cache);
      offline.server.down = failedAnswer(const Unreachable());

      await _openIndexers(tester, offline);

      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.textContaining('3 hours'), findsOneWidget);
      expect(find.byType(StateAccent), findsNWidgets(2));
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Priority 30'), findsOneWidget);
      expect(find.text('Public'), findsOneWidget);
    });

    testWidgets('shows the failure when nothing was kept', (tester) async {
      final harness = _harness();
      harness.server.down = failedAnswer(const Unreachable());

      await _openIndexers(tester, harness);

      expect(find.byType(StateAccent), findsNothing);
      expect(find.byType(StaleNotice), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('shows the failure when what was kept is unreadable', (
      tester,
    ) async {
      final cache = UnusedCache();
      cache.documents['prowlarr.indexers'] = Cached(
        '[{',
        fetchedAt: DateTime.utc(2026),
      );
      final harness = _harness(cache: cache);
      harness.server.down = failedAnswer(const Unreachable());

      await _openIndexers(tester, harness);

      expect(find.byType(StateAccent), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('replaces the kept list by the next good one', (tester) async {
      final cache = UnusedCache();
      final harness = _harness(cache: cache);
      await _openIndexers(tester, harness);
      final wire = _wire()..removeLast();
      harness.server.routes['GET indexer'] = jsonAnswer(wire);

      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();

      expect(decodeNames(cache), ['Bravo']);
    });

    testWidgets('keeps nothing of a setting, a key or an address', (
      tester,
    ) async {
      final wire = _wire();
      for (final record in wire) {
        record['indexerUrls'] = ['https://tracker.test/$_secret/'];
        record['infoLink'] = 'https://tracker.test/$_secret';
        record['fields'] = [
          {'name': 'passkey', 'value': _secret},
        ];
      }
      final cache = UnusedCache();

      await _openIndexers(tester, _harness(cache: cache, wire: wire));

      for (final document in cache.documents.values) {
        expect(document.value, isNot(contains(_secret)));
        expect(document.value, isNot(contains('tracker.test')));
      }
      expect(find.textContaining(_secret), findsNothing);
    });
  });

  testWidgets('shows 200 indexers, and filters them', (tester) async {
    final wire = [
      for (var id = 1; id <= 200; id++)
        {
          ...records(fixture('indexer')).first,
          'id': id,
          'name': 'Indexer ${id.toString().padLeft(3, '0')}',
          'enable': id % 3 != 0,
          'priority': id % 50,
        },
    ];
    final harness = _harness(wire: wire);
    harness.server.routes['GET indexerstatus'] = jsonAnswer([
      for (var id = 1; id <= 200; id += 5)
        {'indexerId': id, 'disabledTill': '2999-01-01T00:00:00Z'},
    ]);

    await _openIndexers(tester, harness, size: const Size(400, 800));

    expect(find.text('All: 200'), findsOneWidget);
    expect(find.text('Turned off: 66'), findsOneWidget);
    await tester.drag(_list, const Offset(0, -1000000));
    await tester.pumpAndSettle();
    expect(find.text('Indexer 200'), findsOneWidget);
    await tester.drag(_list, const Offset(0, 100000));
    await tester.pumpAndSettle();
    await _tapChip(tester, 'Turned off: 66');
    expect(find.text('Indexer 003'), findsOneWidget);
    expect(find.text('Indexer 001'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits 300% text on 320 dp with long names', (tester) async {
    final longName = List.filled(12, 'Extraordinarylongindexername').join(' ');
    final wire = _wire();
    wire[0]['name'] = longName;
    wire[0]['capabilities'] = {
      'categories': [
        for (final id in [2000, 3000, 5000, 7000])
          {'id': id, 'name': 'c', 'subCategories': <Object?>[]},
      ],
    };
    final harness = _harness(wire: wire);
    harness.server.routes['GET indexerstatus'] = jsonAnswer([
      {
        'indexerId': 2,
        'disabledTill': '2999-01-01T00:00:00Z',
        'mostRecentFailure': '2026-11-26T21:34:29Z',
      },
    ]);
    final semantics = tester.ensureSemantics();

    await _openIndexers(
      tester,
      harness,
      size: const Size(320, 640),
      textScale: 3,
    );

    expectChipLabelsFit([
      'All: 2',
      'Turned on: 0',
      'Paused: 1',
      'Turned off: 1',
      'Name',
      'Priority',
      'State',
    ]);
    await tester.scrollUntilVisible(
      find.text(longName),
      300,
      scrollable: _list,
    );
    expect(tester.takeException(), isNull);
    expect(find.text(longName), findsOneWidget);
    expectTextFits(
      find.descendant(
        of: find.byType(StateAccent),
        matching: find.byType(RichText),
      ),
    );
    await tester.scrollUntilVisible(find.text('Alpha'), 300, scrollable: _list);
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });

  testWidgets('keeps the choice of one indexer free of the board controls', (
    tester,
  ) async {
    final harness = _harness();
    final screen = ProwlarrModule().routes().single;
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ArrTheme.light(),
          localizationsDelegates: const [
            ProwlarrLocalizations.delegate,
            ...uiLocalizationsDelegates,
          ],
          home: Builder(
            builder: (context) =>
                screen.builder(context, harness.context, {'indexer': '2'}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(StateAccent), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Show all indexers'), findsOneWidget);
    await tester.tap(find.text('Show all indexers'));
    await tester.pumpAndSettle();
    expect(find.byType(StateAccent), findsNWidgets(2));
    expect(find.byType(TextField), findsOneWidget);
  });
}

List<String> decodeNames(UnusedCache cache) => [
  for (final record in jsonDecode(
    cache.documents['prowlarr.indexers']!.value,
  ) as List<Object?>)
    (record! as Map<String, Object?>)['name']! as String,
];
