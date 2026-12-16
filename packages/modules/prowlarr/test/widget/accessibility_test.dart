import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _largest = 3.0;

List<Map<String, Object?>> _results() => [
  for (final (index, record) in records(fixture('search')).indexed)
    {
      ...record,
      'title': [
        'Alpha.Very.Long.Release.Name.2160p.WEB-DL.DDP5.1.Atmos.HDR10-GROUP',
        'Charlie',
        'Bravo',
      ][index],
    },
];

Future<Harness> _open(
  WidgetTester tester, {
  Map<String, String> parameters = const {},
  void Function(Harness harness)? prepare,
}) async {
  useScreenSize(tester, narrowWidth, 640);
  useTextScale(tester, _largest);
  final harness = Harness();
  harness.server.routes['GET search'] = jsonAnswer(_results());
  prepare?.call(harness);
  final screen = ProwlarrModule().routes().single;
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: ArrTheme.light(),
        darkTheme: ArrTheme.dark(),
        localizationsDelegates: const [
          ProwlarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        home: Builder(
          builder: (context) =>
              screen.builder(context, harness.context, parameters),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return harness;
}

Future<void> _search(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).first, 'a');
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
}

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.widgetWithText(Tab, label));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(Tab, label));
  await tester.pumpAndSettle();
}

void _mixedIndexers(Harness harness) {
  final indexers = records(fixture('indexer'));
  indexers.last['enable'] = false;
  indexers.first['name'] = 'Torrentleech Unabridged Archive';
  harness.server.routes['GET indexer'] = jsonAnswer(indexers);
  harness.server.routes['GET indexerstatus'] = jsonAnswer([
    {
      'indexerId': 1,
      'disabledTill': '2999-01-01T00:00:00Z',
      'mostRecentFailure': '2026-11-26T21:34:29Z',
    },
  ]);
}

Finder _list() => find
    .descendant(
      of: find.byType(ListView).hitTestable().first,
      matching: find.byType(Scrollable),
    )
    .first;

void main() {
  testWidgets('the search screen is accessible at 300% on 320 dp', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, prepare: _mixedIndexers);
    await expectAccessibleThroughout(tester);
    await _search(tester);
    await expectAccessibleThroughout(tester, scrollable: _list());
    semantics.dispose();
  });

  testWidgets('the search filters are accessible at 300% on 320 dp', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, prepare: _mixedIndexers);
    await _search(tester);
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await expectAccessibleThroughout(tester, pages: 100);
    semantics.dispose();
  });

  testWidgets('the indexer list is accessible at 300% on 320 dp', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, prepare: _mixedIndexers);
    await _tab(tester, 'Indexers');
    for (final word in const [
      'All',
      'Turned on',
      'Paused',
      'Turned off in Prowlarr',
    ]) {
      expect(
        find.bySemanticsLabel(RegExp('^Show $word: \\d+')),
        findsOneWidget,
      );
    }
    await expectAccessibleThroughout(tester, scrollable: _list());
    semantics.dispose();
  });

  testWidgets('the page of one indexer is accessible at 300% on 320 dp', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(
      tester,
      parameters: const {'indexer': '1'},
      prepare: _mixedIndexers,
    );
    await expectAccessibleThroughout(tester, scrollable: _list());
    semantics.dispose();
  });

  testWidgets('the tab labels are whole at 300% on 320 dp', (tester) async {
    await _open(tester);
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
}
