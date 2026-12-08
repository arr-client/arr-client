library;

import 'package:arr_client/features/library/filter_choices.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import 'library_screen_test.dart'
    show addServer, closeSheet, movie, openFilters, openLibrary, shown, start;
import 'ordering_support.dart';

const _count = 320;

String _group(int index) => 'Group${index.toString().padLeft(3, '0')}';

ScriptedOrdering _many({int count = _count}) => ScriptedOrdering(
  items: [movie('Alpha'), movie('Beta')],
  facetNames: const [facetReleaseGroup, facetNetwork],
  facets: {
    facetReleaseGroup: {
      'Alpha': {for (var i = 0; i < count; i += 2) _group(i)},
      'Beta': {for (var i = 1; i < count; i += 2) _group(i)},
    },
    facetNetwork: {
      'Alpha': {'HBO'},
      'Beta': {'AMC'},
    },
  },
);

Finder get _field => find.byKey(const ValueKey('facet:$facetReleaseGroup'));

Finder get _chips =>
    find.descendant(of: _field, matching: find.byType(FilterChip));

Finder _option(String text) => find.widgetWithText(FilterChip, text);

Finder get _search =>
    find.descendant(of: _field, matching: find.byType(TextField));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.ensureVisible(_search);
  await tester.pumpAndSettle();
  await tester.enterText(_search, text);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a long field shows its first values and the rest on request', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _many());
    await openLibrary(tester, app);
    await openFilters(tester);

    expect(_chips, findsNWidgets(collapsedChoiceCount));
    expect(_option('Group000, 1'), findsOneWidget);
    expect(_option('Group012, 1'), findsNothing);
    expect(_option('HBO, 1'), findsOneWidget);

    await _tap(tester, find.text('Show all 320'));
    expect(_chips, findsNWidgets(_count));

    await _tap(tester, _option('Group300, 1'));
    expect(_chips, findsNWidgets(_count));

    await _tap(tester, find.text('Show fewer'));
    expect(_chips, findsNWidgets(collapsedChoiceCount + 1));
    expect(tester.widget<FilterChip>(_option('Group300, 1')).selected, isTrue);

    await _tap(tester, _option('Group300, 1'));
    expect(_chips, findsNWidgets(collapsedChoiceCount));
    await app.stop(tester);
  });

  testWidgets('the search narrows a very long field and keeps what is chosen', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _many());
    await openLibrary(tester, app);
    await openFilters(tester);

    await _type(tester, 'group31');
    expect(_chips, findsNWidgets(10));
    expect(find.textContaining('Show all'), findsNothing);

    await _tap(tester, _option('Group317, 1'));
    expect(tester.widget<TextField>(_search).controller!.text, 'group31');

    await _type(tester, 'group2');
    expect(_chips, findsNWidgets(collapsedChoiceCount + 1));
    expect(find.text('Show all 100'), findsOneWidget);
    expect(_option('Group317, 1'), findsOneWidget);

    await _type(tester, 'nothing like it');
    expect(_chips, findsOneWidget);
    expect(find.text('No value matches.'), findsOneWidget);

    await _tap(tester, find.byTooltip('Clear the search of Release group'));
    expect(_chips, findsNWidgets(collapsedChoiceCount + 1));
    await closeSheet(tester);
    expect(shown(tester, ['Alpha', 'Beta']), ['Beta']);
    await app.stop(tester);
  });

  testWidgets('a field no longer than the limit is shown whole', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _many(count: collapsedChoiceCount));
    await openLibrary(tester, app);
    await openFilters(tester);

    expect(_chips, findsNWidgets(collapsedChoiceCount));
    expect(find.textContaining('Show all'), findsNothing);
    expect(_search, findsNothing);
    await app.stop(tester);
  });

  testWidgets('long tag and profile lists are shortened too', (tester) async {
    final app = await start(tester);
    await addServer(
      app,
      'Shows',
      ScriptedOrdering(
        items: [movie('Alpha')],
        serverOptions: [
          for (var i = 1; i <= 20; i++)
            ServerOption(
              kind: ServerOptionKind.qualityProfile,
              id: i,
              label: 'profile$i',
            ),
          for (var i = 1; i <= 40; i++)
            ServerOption(kind: ServerOptionKind.tag, id: i, label: 'tag$i'),
        ],
      ),
    );
    await openLibrary(tester, app);
    await openFilters(tester);

    expect(_option('profile12'), findsOneWidget);
    expect(_option('profile13'), findsNothing);
    expect(_option('tag13'), findsNothing);
    await _tap(tester, find.text('Show all 40'));
    expect(_option('tag40'), findsOneWidget);
    expect(_option('profile13'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('two servers may use one name for different choices', (
    tester,
  ) async {
    ScriptedOrdering server(String title, int id) => ScriptedOrdering(
      items: [movie(title)],
      facetNames: const [facetMetadataProfile],
      facets: {
        facetMetadataProfile: {
          title: {'$id'},
        },
      },
      serverOptions: [
        for (final kind in [
          ServerOptionKind.metadataProfile,
          ServerOptionKind.qualityProfile,
          ServerOptionKind.tag,
        ])
          ServerOption(kind: kind, id: id, label: 'Standard'),
      ],
    );
    final app = await start(tester);
    await addServer(app, 'Home', server('Alpha', 1));
    await addServer(app, 'Cabin', server('Beta', 2));
    await openLibrary(tester, app);
    await openFilters(tester);

    expect(tester.takeException(), isNull);
    expect(_option('Standard, 1'), findsNWidgets(2));
    expect(_option('Standard'), findsNWidgets(4));

    await _tap(tester, _option('Standard, 1').last);
    expect(tester.takeException(), isNull);
    expect(
      tester
          .widgetList<FilterChip>(_option('Standard, 1'))
          .where((chip) => chip.selected),
      hasLength(1),
    );
    await closeSheet(tester);
    expect(shown(tester, ['Alpha', 'Beta']), ['Beta']);
    await app.stop(tester);
  });

  testWidgets('the search box stays above the keyboard', (tester) async {
    final app = await start(tester, const Size(320, 640));
    await addServer(app, 'Shows', _many());
    await openLibrary(tester, app);
    await openFilters(tester);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 300 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.showKeyboard(_search);
    await tester.pumpAndSettle();

    expect(tester.getRect(_search).bottom, lessThanOrEqualTo(340));
    await app.stop(tester);
  });

  for (final (scale, trueBlack) in [(2.0, false), (2.0, true), (3.0, false)]) {
    testWidgets('hundreds of values fit at 320 dp, ${scale * 100}% text'
        '${trueBlack ? ', true black' : ''}', (tester) async {
      final app = await start(tester, const Size(320, 640));
      final semantics = tester.ensureSemantics();
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      if (trueBlack) {
        await app.services.preferences.setThemeMode(AppThemeMode.dark);
        await app.services.preferences.setTrueBlack(true);
      }
      await addServer(app, 'Shows', _many());
      await openLibrary(tester, app);
      await openFilters(tester);

      expect(find.byType(WrappingChip).evaluate().length, lessThan(30));
      final more = find.widgetWithText(TextButton, 'Show all 320');
      await tester.ensureVisible(more);
      await tester.pumpAndSettle();
      expectChipLabelsFit(['Group011, 1']);
      expect(tester.getSize(more).height, greaterThanOrEqualTo(48));
      expect(
        find.bySemanticsLabel('Show all 320 values of Release group'),
        findsOneWidget,
      );
      await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      await _type(tester, 'group31');
      expectTextFits(
        find.descendant(of: _search, matching: find.byType(RichText)),
      );
      await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      expect(tester.takeException(), isNull);
      semantics.dispose();
      await app.stop(tester);
    });
  }
}
