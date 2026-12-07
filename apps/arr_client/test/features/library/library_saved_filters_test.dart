library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../app/support.dart';
import 'library_screen_test.dart'
    show addServer, closeSheet, movie, openFilters, openLibrary, shown, start;
import 'ordering_support.dart';

const _titles = ['Alpha', 'Beta', 'Delta', 'Gamma'];

ScriptedOrdering _shows() => ScriptedOrdering(
  items: [
    movie('Alpha', year: 2000),
    movie('Beta', year: 2001),
    movie('Delta', year: 2002),
    movie('Gamma', year: 2003),
  ],
  facetNames: const [
    facetNetwork,
    facetSeriesType,
    facetYear,
    facetRootFolder,
    facetSeasonCount,
  ],
  facets: {
    facetNetwork: {
      'Alpha': {'HBO'},
      'Beta': {'Crunchyroll'},
      'Gamma': {'Crunchyroll'},
    },
    facetSeriesType: {
      'Alpha': {'standard'},
      'Beta': {'anime'},
      'Gamma': {'anime'},
      'Delta': {'daily'},
    },
    facetYear: {
      'Alpha': {'2000'},
      'Beta': {'2013'},
      'Gamma': {'2013'},
      'Delta': {'1999'},
    },
    facetRootFolder: {
      'Alpha': {'/tv'},
      'Beta': {'/anime'},
      'Gamma': {'/anime'},
      'Delta': {'/tv'},
    },
    facetSeasonCount: {
      'Alpha': {'10'},
      'Beta': {'2'},
      'Gamma': {'1'},
      'Delta': {'3'},
    },
  },
);

Finder _option(String text) => find.widgetWithText(FilterChip, text);

Future<void> _pick(WidgetTester tester, String text) async {
  await tester.ensureVisible(_option(text));
  await tester.pumpAndSettle();
  await tester.tap(_option(text));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder get _nameField => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.byType(TextField),
);

Future<void> _saveAs(WidgetTester tester, String name) async {
  await _tap(tester, find.text('Save these filters'));
  await tester.enterText(_nameField, name);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Save'));
  await tester.pumpAndSettle();
}

Future<SavedFilters> _stored(TestApp app) async {
  final home = await app.activeProfile;
  return app.services.preferences.savedFilters(home, MediaKind.movie);
}

void main() {
  testWidgets('the sheet offers year, root folder and seasons by value', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    await openFilters(tester);

    for (final heading in ['Year', 'Root folder', 'Seasons']) {
      expect(find.text(heading), findsOneWidget, reason: heading);
    }
    for (final label in [
      '2013, 2',
      '2000, 1',
      '1999, 1',
      '/tv, 2',
      '/anime, 2',
      '10, 1',
      '1, 1',
    ]) {
      expect(_option(label), findsOneWidget, reason: label);
    }
    final years = [
      for (final label in ['2013, 2', '2000, 1', '1999, 1'])
        tester.getTopLeft(_option(label)),
    ];
    int position(Offset at) => (at.dy * 10000 + at.dx).round();
    expect(position(years[0]) < position(years[1]), isTrue);
    expect(position(years[1]) < position(years[2]), isTrue);

    await _pick(tester, '2013, 2');
    await _pick(tester, '/anime, 2');
    await closeSheet(tester);
    expect(shown(tester, _titles), ['Beta', 'Gamma']);
    await app.stop(tester);
  });

  testWidgets('without a filter there is nothing to save', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    await openFilters(tester);

    expect(find.text('Saved filters'), findsNothing);
    expect(find.text('Save these filters'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('a filter is saved under a name, chosen and removed', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    await openFilters(tester);
    await _pick(tester, 'Anime, 2');
    await _pick(tester, 'Crunchyroll, 2');

    await _tap(tester, find.text('Save these filters'));
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
          .onPressed,
      isNull,
    );
    await tester.enterText(_nameField, '  Anime shows ');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    final chip = _option('Anime shows');
    expect(chip, findsOneWidget);
    expect(tester.widget<FilterChip>(chip).selected, isTrue);
    final stored = (await _stored(app)).items.single;
    expect(stored.name, 'Anime shows');
    expect(stored.filters.facets, {
      facetSeriesType: {'anime'},
      facetNetwork: {'Crunchyroll'},
    });

    await _tap(tester, find.text('Clear filters'));
    expect(shown(tester, _titles), isNotEmpty);
    expect(tester.widget<FilterChip>(chip).selected, isFalse);

    await _tap(tester, chip);
    expect(tester.widget<FilterChip>(chip).selected, isTrue);
    await closeSheet(tester);
    expect(shown(tester, _titles), ['Beta', 'Gamma']);

    await openFilters(tester);
    await _tap(tester, find.byTooltip('Delete saved filter Anime shows'));
    expect(_option('Anime shows'), findsNothing);
    expect((await _stored(app)).isEmpty, isTrue);
    await app.stop(tester);
  });

  testWidgets('saving under a name in use replaces that filter', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    await openFilters(tester);
    await _pick(tester, 'Anime, 2');
    await _saveAs(tester, 'Mine');
    await _pick(tester, 'Anime, 2');
    await _pick(tester, 'Daily, 1');
    await _saveAs(tester, 'mine');

    final items = (await _stored(app)).items;
    expect(items.length, 1);
    expect(items.single.name, 'mine');
    expect(items.single.filters.facets, {
      facetSeriesType: {'daily'},
    });
    await app.stop(tester);
  });

  testWidgets('applying a saved filter keeps the search text', (tester) async {
    final app = await start(tester);
    final home = await app.activeProfile;
    await addServer(app, 'Shows', _shows());
    await app.services.preferences.saveSavedFilters(
      home,
      MediaKind.movie,
      const SavedFilters([
        SavedFilter(
          name: 'Anime',
          filters: LibraryFilters(
            facets: {
              facetSeriesType: {'anime'},
            },
          ),
        ),
      ]),
    );
    await app.services.preferences.saveView(
      home,
      MediaKind.movie,
      const LibraryView(filters: LibraryFilters(text: 'ta')),
    );
    await openLibrary(tester, app);
    expect(shown(tester, _titles), ['Beta', 'Delta']);

    await openFilters(tester);
    await _tap(tester, _option('Anime'));
    await closeSheet(tester);
    expect(shown(tester, _titles), ['Beta']);
    final view = await app.services.preferences.view(home, MediaKind.movie);
    expect(view.filters.text, 'ta');
    await app.stop(tester);
  });

  testWidgets('a saved value that vanished says so and hides nothing', (
    tester,
  ) async {
    final app = await start(tester);
    final home = await app.activeProfile;
    await addServer(app, 'Shows', _shows());
    await app.services.preferences.saveSavedFilters(
      home,
      MediaKind.movie,
      const SavedFilters([
        SavedFilter(
          name: 'Old network',
          filters: LibraryFilters(
            facets: {
              facetNetwork: {'Gone'},
            },
          ),
        ),
      ]),
    );
    await openLibrary(tester, app);
    await openFilters(tester);
    await _tap(tester, _option('Old network'));

    expect(_option('Gone, unavailable'), findsOneWidget);
    await closeSheet(tester);
    expect(shown(tester, _titles), _titles);
    expect(
      find.widgetWithText(InputChip, 'Network: Gone, unavailable'),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('the saved filters belong to the profile', (tester) async {
    final app = await start(tester);
    final home = await app.activeProfile;
    await addServer(app, 'Shows', _shows());
    await app.services.preferences.saveSavedFilters(
      home,
      MediaKind.movie,
      const SavedFilters([
        SavedFilter(name: 'Kept', filters: LibraryFilters(monitored: true)),
      ]),
    );
    await openLibrary(tester, app);
    await openFilters(tester);
    expect(_option('Kept'), findsOneWidget);
    await app.stop(tester);

    final again = await start(tester);
    await addServer(again, 'Shows', _shows());
    await again.services.preferences.saveSavedFilters(
      await again.activeProfile,
      MediaKind.movie,
      const SavedFilters(),
    );
    await openLibrary(tester, again);
    await openFilters(tester);
    expect(_option('Kept'), findsNothing);
    await again.stop(tester);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('the saved filters are accessible at 320 dp, '
        '${scale * 100}% text', (tester) async {
      final app = await start(tester, const Size(320, 640));
      final semantics = tester.ensureSemantics();
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final home = await app.activeProfile;
      await addServer(app, 'Shows', _shows());
      await app.services.preferences.saveSavedFilters(
        home,
        MediaKind.movie,
        const SavedFilters([
          SavedFilter(
            name: 'Anime on Crunchyroll that are missing',
            filters: LibraryFilters(
              states: {ItemState.missing},
              facets: {
                facetNetwork: {'Crunchyroll'},
              },
            ),
          ),
        ]),
      );
      await openLibrary(tester, app);
      await openFilters(tester);
      await _pick(tester, 'Anime, 2');
      await tester.ensureVisible(find.text('Save these filters'));
      await tester.pumpAndSettle();
      await expectAccessibleThroughout(tester);
      expect(
        tester
            .getSize(
              find.byTooltip(
                'Delete saved filter Anime on Crunchyroll that are missing',
              ),
            )
            .height,
        greaterThanOrEqualTo(48),
      );
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Save these filters'));
      await tester.pumpAndSettle();
      await tester.enterText(_nameField, 'Mine');
      await tester.pumpAndSettle();
      await expectAccessibleThroughout(tester);
      expect(tester.takeException(), isNull);
      semantics.dispose();
      await app.stop(tester);
    });
  }
}
