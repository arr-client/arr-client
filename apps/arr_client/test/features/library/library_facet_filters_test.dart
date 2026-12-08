library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_active_filters.dart';
import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_query.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';
import '../../text_fits.dart';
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
  facets: {
    facetNetwork: {
      'Alpha': {'HBO'},
      'Beta': {'AMC'},
      'Gamma': {'AMC'},
    },
    facetGenre: {
      'Alpha': {'Drama', 'Crime'},
      'Beta': {'Drama'},
      'Gamma': {'Comedy'},
    },
    facetSeriesType: {
      'Alpha': {'standard'},
      'Beta': {'anime'},
      'Gamma': {'standard'},
      'Delta': {'daily'},
    },
    facetLanguage: {
      'Alpha': {'English'},
      'Beta': {'Japanese'},
      'Gamma': {'English'},
    },
    facetStatus: {
      'Alpha': {'continuing'},
      'Beta': {'ended'},
      'Gamma': {'ended'},
      'Delta': {'upcoming'},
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

Future<LibraryView> _saved(TestApp app) async {
  final home = await app.activeProfile;
  return app.services.preferences.view(home, MediaKind.movie);
}

Finder _removeButton(String filter) => find.descendant(
  of: find.widgetWithText(InputChip, filter),
  matching: find.byIcon(Icons.clear),
);

Future<void> _remove(WidgetTester tester, String filter) async {
  await tester.ensureVisible(_removeButton(filter));
  await tester.pumpAndSettle();
  await tester.tap(_removeButton(filter));
  await tester.pumpAndSettle();
}

List<LibraryEntry> _entries() {
  final ordering = _shows();
  return [
    for (final item in ordering.items) LibraryEntry(item, ordering: ordering),
  ];
}

List<String> _names(List<LibraryEntry> entries) => [
  for (final entry in entries) entry.item.title,
];

const _longGroup = 'VeryLongReleaseGroupNameWithoutAnySpaces';

ScriptedOrdering _grouped() => ScriptedOrdering(
  items: [movie('Alpha'), movie('Beta'), movie('Delta'), movie('Gamma')],
  facetNames: const [facetReleaseGroup, facetNetwork],
  facets: {
    facetReleaseGroup: {
      'Alpha': {'NTb', 'FLUX'},
      'Beta': {'SubsPlease'},
      'Gamma': {'FLUX', _longGroup},
    },
    facetNetwork: {
      'Alpha': {'HBO'},
      'Beta': {'Crunchyroll'},
      'Gamma': {'HBO'},
    },
  },
);

void main() {
  group('the release group predicate', () {
    final ordering = _grouped();
    final entries = [
      for (final item in ordering.items) LibraryEntry(item, ordering: ordering),
    ];

    List<String> narrowed(Map<String, Set<String>> facets) => _names(
      filterEntries(entries, LibraryFilters(facets: facets), const {'x'}),
    )..sort();

    test('a series matches any of the chosen groups among its files', () {
      expect(
        narrowed({
          facetReleaseGroup: {'FLUX'},
        }),
        ['Alpha', 'Gamma'],
      );
      expect(
        narrowed({
          facetReleaseGroup: {'NTb', 'SubsPlease'},
        }),
        ['Alpha', 'Beta'],
      );
    });

    test('it applies together with the other fields', () {
      expect(
        narrowed({
          facetReleaseGroup: {'FLUX', 'SubsPlease'},
          facetNetwork: {'HBO'},
        }),
        ['Alpha', 'Gamma'],
      );
    });

    test('a group no series has any more hides nothing', () {
      expect(
        narrowed({
          facetReleaseGroup: {'Gone'},
        }),
        _titles,
      );
    });
  });

  testWidgets('release groups are offered by name, saved and cleared', (
    tester,
  ) async {
    final app = await start(tester);
    final home = await app.activeProfile;
    await addServer(app, 'Shows', _grouped());
    await openLibrary(tester, app);
    await openFilters(tester);

    expect(find.text('Release group'), findsOneWidget);
    for (final label in ['FLUX, 2', 'NTb, 1', 'SubsPlease, 1']) {
      expect(_option(label), findsOneWidget, reason: label);
    }
    await _pick(tester, 'FLUX, 2');
    await tester.ensureVisible(find.text('Save these filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save these filters'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Flux shows',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    await closeSheet(tester);

    expect(shown(tester, _titles), ['Alpha', 'Gamma']);
    expect(
      find.widgetWithText(InputChip, 'Release group: FLUX'),
      findsOneWidget,
    );
    final stored = await app.services.preferences.savedFilters(
      home,
      MediaKind.movie,
    );
    expect(stored.items.single.filters.facets, {
      facetReleaseGroup: {'FLUX'},
    });

    await _remove(tester, 'Release group: FLUX');
    expect(shown(tester, _titles), _titles);
    await app.stop(tester);
  });

  for (final trueBlack in [false, true]) {
    testWidgets('a long release group name fits at 320 dp, 200% text'
        '${trueBlack ? ', true black' : ''}', (tester) async {
      final app = await start(tester, const Size(320, 640));
      final semantics = tester.ensureSemantics();
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      if (trueBlack) {
        await app.services.preferences.setThemeMode(AppThemeMode.dark);
        await app.services.preferences.setTrueBlack(true);
      }
      await addServer(app, 'Shows', _grouped());
      await openLibrary(tester, app);
      await openFilters(tester);
      await _pick(tester, '$_longGroup, 1');
      expectChipLabelsFit(['$_longGroup, 1']);
      await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      await closeSheet(tester);

      expect(tester.takeException(), isNull);
      await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      semantics.dispose();
      await app.stop(tester);
    });
  }

  group('the facet predicate', () {
    final entries = _entries();
    const instances = {'x'};

    List<String> narrowed(Map<String, Set<String>> facets) => _names(
      filterEntries(entries, LibraryFilters(facets: facets), instances),
    )..sort();

    test('any of the values of one field', () {
      expect(
        narrowed({
          facetNetwork: {'HBO', 'AMC'},
        }),
        ['Alpha', 'Beta', 'Gamma'],
      );
      expect(
        narrowed({
          facetGenre: {'Crime', 'Comedy'},
        }),
        ['Alpha', 'Gamma'],
      );
    });

    test('all of the fields together', () {
      expect(
        narrowed({
          facetNetwork: {'AMC'},
          facetGenre: {'Drama'},
        }),
        ['Beta'],
      );
      expect(
        narrowed({
          facetNetwork: {'HBO'},
          facetGenre: {'Comedy'},
        }),
        isEmpty,
      );
    });

    test('series type, language and status are fields too', () {
      expect(
        narrowed({
          facetSeriesType: {'anime', 'daily'},
        }),
        ['Beta', 'Delta'],
      );
      expect(
        narrowed({
          facetLanguage: {'Japanese'},
        }),
        ['Beta'],
      );
      expect(
        narrowed({
          facetStatus: {'ended', 'upcoming'},
        }),
        ['Beta', 'Delta', 'Gamma'],
      );
    });

    test('a title without a value of the field is not shown', () {
      expect(
        narrowed({
          facetNetwork: {'AMC', 'HBO'},
        }),
        isNot(contains('Delta')),
      );
    });

    test('a value no title has is ignored and hides nothing', () {
      expect(
        narrowed({
          facetNetwork: {'Gone'},
        }),
        _titles,
      );
      expect(
        narrowed({
          facetNetwork: {'Gone', 'HBO'},
        }),
        ['Alpha'],
      );
    });

    test('a field a service cannot read does not hide its titles', () {
      final plain = [LibraryEntry(movie('Alpha'))];
      expect(
        filterEntries(
          plain,
          const LibraryFilters(
            facets: {
              facetNetwork: {'HBO'},
            },
          ),
          instances,
        ),
        plain,
      );
    });

    test('counts are per value, over titles that have it', () {
      expect(facetCounts(entries, facetGenre), {
        'Drama': 2,
        'Crime': 1,
        'Comedy': 1,
      });
      expect(facetCounts(entries, facetNetwork), {'HBO': 1, 'AMC': 2});
    });
  });

  testWidgets('the sheet offers each field with a count and narrows the list', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    await openFilters(tester);

    for (final heading in [
      'Network',
      'Genre',
      'Series type',
      'Original language',
      'Series status',
    ]) {
      expect(find.text(heading), findsOneWidget, reason: heading);
    }
    for (final label in [
      'HBO, 1',
      'AMC, 2',
      'Drama, 2',
      'Crime, 1',
      'Comedy, 1',
      'Standard, 2',
      'Anime, 1',
      'Daily, 1',
      'English, 2',
      'Japanese, 1',
      'Continuing, 1',
      'Ended, 2',
      'Upcoming, 1',
    ]) {
      expect(_option(label), findsOneWidget, reason: label);
    }
    expect(find.textContaining('Deleted'), findsNothing);

    await _pick(tester, 'AMC, 2');
    expect(_option('Drama, 1'), findsOneWidget);
    expect(_option('Comedy, 1'), findsOneWidget);
    expect(_option('Crime, 0'), findsOneWidget);
    expect(tester.widget<FilterChip>(_option('AMC, 2')).selected, isTrue);

    await _pick(tester, 'HBO, 1');
    expect(find.widgetWithText(FilledButton, 'Show 3 titles'), findsOneWidget);

    await _pick(tester, 'Drama, 2');
    expect(find.widgetWithText(FilledButton, 'Show 2 titles'), findsOneWidget);
    await closeSheet(tester);
    expect(shown(tester, _titles), ['Alpha', 'Beta']);
    expect(find.byTooltip('Filters, 2 on'), findsOneWidget);

    final saved = (await _saved(app)).filters;
    expect(saved.facets, {
      facetNetwork: {'AMC', 'HBO'},
      facetGenre: {'Drama'},
    });
    await app.stop(tester);
  });

  testWidgets('the chip row shows each filter and clears it alone', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    expect(find.byType(ActiveFilterRow), findsNothing);

    await openFilters(tester);
    await _pick(tester, 'AMC, 2');
    await _pick(tester, 'Drama, 1');
    await _pick(tester, 'Anime, 1');
    await closeSheet(tester);

    expect(find.byType(ActiveFilterRow), findsOneWidget);
    for (final label in [
      'Network: AMC',
      'Genre: Drama',
      'Series type: Anime',
    ]) {
      expect(find.widgetWithText(InputChip, label), findsOneWidget);
      expect(_removeButton(label), findsOneWidget);
    }
    expect(shown(tester, _titles), ['Beta']);

    await _remove(tester, 'Series type: Anime');
    expect(find.widgetWithText(InputChip, 'Series type: Anime'), findsNothing);
    expect(shown(tester, _titles), ['Beta']);

    await _remove(tester, 'Genre: Drama');
    expect(shown(tester, _titles), ['Beta', 'Gamma']);
    expect((await _saved(app)).filters.facets, {
      facetNetwork: {'AMC'},
    });

    await _remove(tester, 'Network: AMC');
    expect(find.byType(ActiveFilterRow), findsNothing);
    expect(shown(tester, _titles), _titles);
    expect((await _saved(app)).filters.facets, isEmpty);
    await app.stop(tester);
  });

  testWidgets('the existing filters are in the chip row too', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    await openFilters(tester);
    await tester.tap(find.widgetWithText(FilterChip, 'Missing'));
    await tester.pumpAndSettle();
    await closeSheet(tester);

    expect(find.widgetWithText(InputChip, 'State: Missing'), findsOneWidget);
    await _remove(tester, 'State: Missing');
    expect(find.byType(ActiveFilterRow), findsNothing);
    await app.stop(tester);
  });

  testWidgets('no title matches: the message offers Clear filters', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    await openFilters(tester);
    await _pick(tester, 'HBO, 1');
    await _pick(tester, 'Comedy, 0');
    await closeSheet(tester);

    expect(find.text('Nothing matches these filters.'), findsOneWidget);
    expect(shown(tester, _titles), isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Clear filters'));
    await tester.pumpAndSettle();
    expect(shown(tester, _titles), _titles);
    expect((await _saved(app)).filters.facets, isEmpty);
    await app.stop(tester);
  });

  testWidgets('a saved value that vanished says so and hides nothing', (
    tester,
  ) async {
    final app = await start(tester);
    final home = await app.activeProfile;
    await addServer(app, 'Shows', _shows());
    await app.services.preferences.saveView(
      home,
      MediaKind.movie,
      const LibraryView(
        filters: LibraryFilters(
          facets: {
            facetNetwork: {'Gone'},
          },
        ),
      ),
    );
    await openLibrary(tester, app);

    expect(shown(tester, _titles), _titles);
    expect(
      find.widgetWithText(InputChip, 'Network: Gone, unavailable'),
      findsOneWidget,
    );
    await openFilters(tester);
    final chip = _option('Gone, unavailable');
    expect(chip, findsOneWidget);
    expect(tester.widget<FilterChip>(chip).selected, isTrue);
    await _pick(tester, 'Gone, unavailable');
    await closeSheet(tester);
    expect(find.byType(ActiveFilterRow), findsNothing);
    await app.stop(tester);
  });

  testWidgets('the filters are kept for the profile', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    await openFilters(tester);
    await _pick(tester, 'Japanese, 1');
    await closeSheet(tester);
    expect(shown(tester, _titles), ['Beta']);

    await app.stop(tester);
    final again = await start(tester);
    await addServer(again, 'Shows', _shows());
    final home = await again.activeProfile;
    await again.services.preferences.saveView(
      home,
      MediaKind.movie,
      const LibraryView(
        filters: LibraryFilters(
          facets: {
            facetLanguage: {'Japanese'},
          },
        ),
      ),
    );
    await openLibrary(tester, again);

    expect(shown(tester, _titles), ['Beta']);
    expect(
      find.widgetWithText(InputChip, 'Original language: Japanese'),
      findsOneWidget,
    );
    await again.stop(tester);
  });

  testWidgets('a service that reads none of these fields has none to offer', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(
      app,
      'Films',
      ScriptedOrdering(items: [movie('Alpha'), movie('Beta')]),
    );
    await openLibrary(tester, app);
    await openFilters(tester);

    for (final heading in ['Network', 'Genre', 'Series type']) {
      expect(find.text(heading), findsNothing, reason: heading);
    }
    await app.stop(tester);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('the sheet and the chip row are accessible at 320 dp, '
        '${scale * 100}% text', (tester) async {
      final app = await start(tester, const Size(320, 640));
      final semantics = tester.ensureSemantics();
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await addServer(app, 'Shows', _shows());
      await openLibrary(tester, app);
      expectChipLabelsFit(['All', 'Monitored', 'Unmonitored']);
      await openFilters(tester);
      await _pick(tester, 'AMC, 2');
      await _pick(tester, 'Anime, 1');
      expectChipLabelsFit(['AMC, 1', 'Anime, 1']);
      await expectAccessibleThroughout(tester);
      await closeSheet(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(ActiveFilterRow), findsOneWidget);
      await expectAccessibleThroughout(tester);
      semantics.dispose();
      await app.stop(tester);
    });
  }

  for (final (scale, dark, trueBlack) in [
    (1.0, false, false),
    (2.0, true, false),
    (2.0, true, true),
  ]) {
    testWidgets('the chip row on ${scale * 100}% text, '
        '${trueBlack
            ? 'true black'
            : dark
            ? 'dark'
            : 'light'}', (tester) async {
      useScreenSize(tester, 320, 640);
      final semantics = tester.ensureSemantics();
      final removed = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: Column(
              children: [
                ActiveFilterRow(
                  filters: [
                    ActiveFilter(
                      key: 'a',
                      label: 'Series status: Continuing',
                      icon: Icons.autorenew,
                      remove: (filters) => filters,
                    ),
                    ActiveFilter(
                      key: 'b',
                      label: 'Network: Gone, unavailable',
                      icon: null,
                      remove: (filters) => filters,
                    ),
                  ],
                  onRemove: (filter) => removed.add(filter.key),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expectChipLabelsFit([
        'Series status: Continuing',
        'Network: Gone, unavailable',
      ]);
      await expectAccessibleThroughout(tester, bothThemes: false);
      await _remove(tester, 'Series status: Continuing');
      expect(removed, ['a']);
      semantics.dispose();
    });
  }
}
