import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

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

Future<void> _open(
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
    ..['enable'] = true;
  wire[1]
    ..['name'] = 'Alpha'
    ..['enable'] = true;
  wire.add({...wire[0], 'id': 3, 'name': 'Charlie'});
  wire.add({...wire[0], 'id': 4, 'name': 'Delta'});
  return wire;
}

Harness _harness({bool stats = true}) {
  final harness = Harness();
  harness.server.routes['GET indexer'] = jsonAnswer(_wire());
  harness.server.routes['GET indexerstatus'] = jsonAnswer([]);
  if (stats) {
    harness.server.routes['GET indexerstats'] = jsonAnswer(
      fixture('indexerstats'),
    );
  }
  return harness;
}

Finder _row(String name) => find
    .ancestor(of: find.text(name), matching: find.byType(StateAccent))
    .first;

Finder _in(String name, String text) =>
    find.descendant(of: _row(name), matching: find.text(text));

Finder _warned(String name, String text) => find.descendant(
  of: find.descendant(of: _row(name), matching: find.byType(DecoratedBox)),
  matching: find.text(text),
);

final _list = find
    .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
    .first;

void main() {
  testWidgets('shows the figures of each indexer on its own row', (
    tester,
  ) async {
    await _open(tester, _harness());

    expect(_in('Alpha', 'Last 30 days'), findsOneWidget);
    expect(_in('Alpha', 'Queries: 5'), findsOneWidget);
    expect(_in('Alpha', 'Grabs: 0'), findsOneWidget);
    expect(_in('Alpha', 'Failed: 0'), findsOneWidget);
    expect(_in('Alpha', 'Average response: 1 ms'), findsOneWidget);

    expect(_in('Bravo', 'Queries: 5'), findsOneWidget);
    expect(_in('Bravo', 'Failed: 0'), findsOneWidget);
    expect(_in('Bravo', 'Average response: slow, 2.5 s'), findsOneWidget);

    expect(_in('Charlie', 'Queries: 4'), findsOneWidget);
    expect(_in('Charlie', 'Failed: 1'), findsOneWidget);
    expect(_in('Charlie', 'Average response: 1 ms'), findsOneWidget);

    expect(_in('Delta', 'No activity in this period'), findsOneWidget);
    expect(_in('Delta', 'Last 30 days'), findsOneWidget);
    expect(
      find.descendant(
        of: _row('Delta'),
        matching: find.textContaining('Queries'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: _row('Delta'),
        matching: find.textContaining('Failed'),
      ),
      findsNothing,
    );
  });

  testWidgets('puts the warning only where there are failures or slowness', (
    tester,
  ) async {
    await _open(tester, _harness());

    expect(_warned('Charlie', 'Failed: 1'), findsOneWidget);
    expect(_warned('Bravo', 'Average response: slow, 2.5 s'), findsOneWidget);
    expect(_warned('Alpha', 'Failed: 0'), findsNothing);
    expect(_warned('Alpha', 'Average response: 1 ms'), findsNothing);
    expect(_warned('Bravo', 'Failed: 0'), findsNothing);
    expect(_warned('Charlie', 'Average response: 1 ms'), findsNothing);
    expect(
      find.descendant(
        of: _row('Charlie'),
        matching: find.byIcon(Icons.warning_amber),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _row('Alpha'),
        matching: find.byIcon(Icons.warning_amber),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: _row('Delta'),
        matching: find.byIcon(Icons.warning_amber),
      ),
      findsNothing,
    );
  });

  testWidgets('reads the statistics once, for the period, and nothing else', (
    tester,
  ) async {
    final harness = _harness();

    await _open(tester, harness);

    final asks = harness.server.requests
        .where((request) => asked(request) == 'GET indexerstats')
        .toList();
    expect(asks, hasLength(1));
    final window = indexerStatisticsWindow(DateTime.now(), 30);
    expect(asks.single.query['startDate'], [
      window.from.toUtc().toIso8601String(),
    ]);
    expect(asks.single.query['endDate'], [window.to.toUtc().toIso8601String()]);
    expect(asks.single.query.keys, {'startDate', 'endDate'});
    expect(
      harness.server.requests.map(asked).toSet(),
      everyElement(
        isIn(const {
          'GET indexer',
          'GET indexerstatus',
          'GET indexerstats',
          'GET indexer/categories',
          'GET tag',
          'GET tag/detail',
        }),
      ),
    );
    expect(
      harness.server.requests.where((request) => request.method.name != 'get'),
      isEmpty,
    );
  });

  testWidgets('speaks the figures of the right indexer on each row', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, _harness());

    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Turned on\. Charlie\..*Last 30 days, Queries: 4, Grabs: 0, '
          r'Failed: 1, Average response: 1 ms$',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Turned on\. Bravo\..*Last 30 days, Queries: 5, Grabs: 0, '
          r'Failed: 0, Average response: slow, 2\.5 s$',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Turned on\. Delta\..*Last 30 days, No activity in this period$',
        ),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('lists the rows with one warning and a retry when unread', (
    tester,
  ) async {
    final harness = _harness(stats: false);

    await _open(tester, harness);

    expect(find.byType(StateAccent), findsNWidgets(4));
    expect(
      find.textContaining('figures for the indexers could not be read'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.warning_amber), findsOneWidget);
    expect(find.text('Last 30 days'), findsNothing);
    expect(find.textContaining('Queries'), findsNothing);
    expect(find.text('No activity in this period'), findsNothing);

    harness.server.routes['GET indexerstats'] = jsonAnswer(
      fixture('indexerstats'),
    );
    await tester.tap(find.text('Read the figures again'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('figures for the indexers could not be read'),
      findsNothing,
    );
    expect(_in('Charlie', 'Failed: 1'), findsOneWidget);
    expect(
      harness.server.requests.where(
        (request) => asked(request) == 'GET indexerstats',
      ),
      hasLength(2),
    );
  });

  testWidgets('opens the Search tab with only that indexer and asks nothing', (
    tester,
  ) async {
    final harness = _harness();
    await _open(tester, harness);

    await tester.tap(
      find.descendant(
        of: _row('Charlie'),
        matching: find.text('Search this indexer'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Filters, 1 on'), findsOneWidget);
    await tester.tap(find.byTooltip('Filters, 1 on'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Charlie'))
          .selected,
      isTrue,
    );
    for (final other in ['Alpha', 'Bravo', 'Delta']) {
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, other))
            .selected,
        isFalse,
        reason: other,
      );
    }
    expect(
      harness.server.requests.where(
        (request) => asked(request).startsWith('GET search'),
      ),
      isEmpty,
    );
    expect(
      harness.server.requests.where((request) => request.method.name != 'get'),
      isEmpty,
    );
  });

  for (final look in _Look.values) {
    testWidgets('tints the warning with the warning colour in ${look.name}', (
      tester,
    ) async {
      await _open(tester, _harness(), look: look);

      final warning = _colors(look).needsAttention;
      final box = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: _in('Charlie', 'Failed: 1'),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is DecoratedBox &&
                    widget.decoration is BoxDecoration &&
                    (widget.decoration as BoxDecoration).borderRadius != null,
              ),
            )
            .first,
      );
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.color, warning.container);
      expect((decoration.border! as Border).top.color, warning.accent);
    });

    for (final scale in [2.0, 3.0]) {
      testWidgets('fits ${scale * 100}% text on 320 dp in ${look.name}', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await _open(
          tester,
          _harness(),
          size: const Size(320, 640),
          textScale: scale,
          look: look,
        );

        for (final name in ['Bravo', 'Charlie', 'Delta']) {
          await tester.scrollUntilVisible(
            find.text(name),
            300,
            scrollable: _list,
          );
          await tester.pumpAndSettle();
          expectTextFits(
            find.descendant(of: _row(name), matching: find.byType(RichText)),
          );
          for (final button in [
            'Search this indexer',
            'History of this indexer',
          ]) {
            final target = tester.getSize(
              find
                  .ancestor(
                    of: find.descendant(
                      of: _row(name),
                      matching: find.text(button),
                    ),
                    matching: find.byType(TextButton),
                  )
                  .first,
            );
            expect(target.height, greaterThanOrEqualTo(48), reason: button);
            expect(target.width, greaterThanOrEqualTo(48), reason: button);
          }
        }
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    }
  }
}
