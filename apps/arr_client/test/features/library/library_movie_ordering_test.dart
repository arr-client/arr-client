library;

import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_query.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'library_screen_test.dart'
    show addServer, closeSheet, movie, openFilters, openLibrary, shown, start;
import 'ordering_support.dart';

const _titles = ['Alpha', 'Beta', 'Delta', 'Gamma'];

ScriptedOrdering _films() => ScriptedOrdering(
  items: [
    movie('Alpha', year: 2008),
    movie('Beta', year: 2010, monitored: false),
    movie('Delta', year: 1968),
    movie('Gamma', year: 2029),
  ],
  sorts: radarrFields,
  facetNames: radarrFacets,
  facts: {
    'runtime': {
      'Alpha': const CountFact(95),
      'Beta': const CountFact(148),
      'Gamma': const CountFact(45),
    },
    'inCinemas': {
      'Alpha': DateFact(DateTime.utc(2008, 4, 10, 12)),
      'Delta': DateFact(DateTime.utc(1968, 10, 4, 12)),
    },
    'digitalRelease': {'Beta': DateFact(DateTime.utc(2010, 9, 10, 12))},
    'physicalRelease': {'Delta': DateFact(DateTime.utc(1978, 10, 24, 12))},
    'monitoredStatus': {
      'Alpha': const MovieStatusFact(
        monitored: true,
        status: MovieStatus.released,
      ),
      'Beta': const MovieStatusFact(
        monitored: false,
        status: MovieStatus.released,
      ),
      'Gamma': const MovieStatusFact(
        monitored: true,
        status: MovieStatus.announced,
      ),
    },
  },
  quick: {
    'missing': {'Delta', 'Gamma'},
    'downloaded': {'Alpha'},
    'belowCutoff': {'Alpha'},
    'released': {'Alpha', 'Beta', 'Delta'},
    'wanted': {'Delta', 'Gamma'},
  },
  facets: {
    facetGenre: {
      'Alpha': {'Animation'},
      'Beta': {'Drama', 'Crime'},
    },
    facetStudio: {
      'Alpha': {'Pixar'},
      'Beta': {'Pixar'},
      'Delta': {'Hammer'},
    },
    facetCertification: {
      'Alpha': {'G'},
      'Delta': {'NR'},
    },
    facetLanguage: {
      'Alpha': {'English'},
      'Beta': {'German'},
    },
    facetMovieStatus: {
      'Alpha': {'released'},
      'Beta': {'released'},
      'Delta': {'inCinemas'},
      'Gamma': {'announced'},
    },
    facetCollection: {
      'Delta': {'The Collection'},
    },
  },
);

Future<void> _openSort(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Sort'));
  await tester.pumpAndSettle();
}

Future<void> _chooseSort(WidgetTester tester, String label) async {
  await _openSort(tester);
  final item = find.widgetWithText(CheckedPopupMenuItem<LibrarySort>, label);
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

Future<void> _choose(WidgetTester tester, String label) async {
  await tester.ensureVisible(_chip(label));
  await tester.pumpAndSettle();
  await tester.tap(_chip(label));
  await tester.pumpAndSettle();
}

Finder _option(String text) => find.widgetWithText(FilterChip, text);

void main() {
  testWidgets('the sort menu offers every key of Radarr', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Films', _films());
    await openLibrary(tester, app);

    await _openSort(tester);
    final labels = [
      'Title',
      'Monitored status',
      'Date added',
      'Year',
      'Size on disk',
      'Rating',
      'Runtime',
      'In cinemas',
      'Digital release',
      'Physical release',
      'Quality profile',
      'Tags',
      'Path',
    ];
    final offered = <String>[];
    for (final label in labels) {
      final item = find.widgetWithText(
        CheckedPopupMenuItem<LibrarySort>,
        label,
      );
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      if (item.evaluate().isNotEmpty) offered.add(label);
    }

    expect(offered, labels);
    expect(
      find.byType(CheckedPopupMenuItem<LibrarySort>),
      findsNWidgets(labels.length + 2),
    );
    await app.stop(tester);
  });

  testWidgets('the chips narrow the list as Radarr\'s quick filters do', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Films', _films());
    await openLibrary(tester, app);
    for (final label in [
      'All',
      'Monitored',
      'Unmonitored',
      'Missing',
      'Downloaded',
      'Below cutoff',
      'Released',
      'Wanted',
    ]) {
      expect(_chip(label), findsOneWidget, reason: label);
    }
    expect(find.widgetWithText(ChoiceChip, 'Continuing'), findsNothing);

    await _choose(tester, 'Downloaded');
    expect(shown(tester, _titles), ['Alpha']);
    await _choose(tester, 'Below cutoff');
    expect(shown(tester, _titles), ['Alpha']);
    await _choose(tester, 'Released');
    expect(shown(tester, _titles), ['Alpha', 'Beta', 'Delta']);
    await _choose(tester, 'Wanted');
    expect(shown(tester, _titles), ['Delta', 'Gamma']);
    await _choose(tester, 'Missing');
    expect(shown(tester, _titles), ['Delta', 'Gamma']);
    final home = await app.activeProfile;
    expect(
      (await app.services.preferences.view(
        home,
        MediaKind.movie,
      )).filters.quick,
      'missing',
    );
    await _choose(tester, 'Unmonitored');
    expect(shown(tester, _titles), ['Beta']);
    await _choose(tester, 'All');
    expect(shown(tester, _titles), _titles);
    await app.stop(tester);
  });

  testWidgets('a quick filter of another service is dropped', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Films', _films());
    final home = await app.activeProfile;
    await app.services.preferences.saveView(
      home,
      MediaKind.movie,
      const LibraryView(filters: LibraryFilters(quick: 'continuing')),
    );
    await openLibrary(tester, app);

    expect(shown(tester, _titles), _titles);
    expect(tester.widget<ChoiceChip>(_chip('All')).selected, isTrue);
    await app.stop(tester);
  });

  testWidgets('the filter sheet offers the six movie facets', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Films', _films());
    await openLibrary(tester, app);
    await openFilters(tester);

    for (final heading in [
      'Genre',
      'Studio',
      'Certification',
      'Original language',
      'Movie status',
      'Collection',
    ]) {
      expect(find.text(heading), findsOneWidget, reason: heading);
    }
    expect(find.text('Series status'), findsNothing);
    expect(find.text('Network'), findsNothing);

    await tester.ensureVisible(_option('Pixar, 2'));
    await tester.tap(_option('Pixar, 2'));
    await tester.pumpAndSettle();
    await closeSheet(tester);
    expect(shown(tester, _titles), ['Alpha', 'Beta']);

    await openFilters(tester);
    for (final label in ['Released, 2', 'In cinemas, 0', 'Announced, 0']) {
      await tester.ensureVisible(_option(label));
      expect(_option(label), findsOneWidget, reason: label);
    }
    await tester.ensureVisible(_option('The Collection, 0'));
    expect(_option('The Collection, 0'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('each tile shows the one fact of the order', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Films', _films());
    await openLibrary(tester, app);

    await _chooseSort(tester, 'Runtime');
    expect(find.text('1 h 35 min'), findsOneWidget);
    expect(find.text('2 h 28 min'), findsOneWidget);
    expect(find.text('45 min'), findsOneWidget);
    expect(find.text('No runtime'), findsOneWidget);

    await _chooseSort(tester, 'In cinemas');
    expect(find.textContaining('2008'), findsWidgets);
    expect(find.text('No cinema date'), findsNWidgets(2));

    await _chooseSort(tester, 'Digital release');
    expect(find.text('No digital release'), findsNWidgets(3));

    await _chooseSort(tester, 'Physical release');
    expect(find.text('No physical release'), findsNWidgets(3));
    expect(find.textContaining('1978'), findsOneWidget);

    await _chooseSort(tester, 'Monitored status');
    expect(find.text('Monitored, Released'), findsOneWidget);
    expect(find.text('Not monitored, Released'), findsOneWidget);
    expect(find.text('Monitored, Announced'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a movie without a value is last in both directions', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Films', _films());
    await openLibrary(tester, app);

    await _chooseSort(tester, 'In cinemas');
    expect(shown(tester, _titles).take(2), ['Alpha', 'Delta']);
    await _chooseSort(tester, 'Ascending');
    expect(shown(tester, _titles).take(2), ['Delta', 'Alpha']);
    await app.stop(tester);
  });

  testWidgets('a tile reads its fact aloud with its title', (tester) async {
    final semantics = tester.ensureSemantics();
    final app = await start(tester);
    await addServer(app, 'Films', _films());
    await openLibrary(tester, app);

    await _chooseSort(tester, 'Runtime');
    expect(
      find.bySemanticsLabel(RegExp(r'^Beta, .*Runtime 2 h 28 min')),
      findsOneWidget,
    );
    await _chooseSort(tester, 'In cinemas');
    expect(
      find.bySemanticsLabel(RegExp(r'^Alpha, .*In cinemas .*2008')),
      findsOneWidget,
    );
    semantics.dispose();
    await app.stop(tester);
  });

  for (final (scale, trueBlack) in [(1.0, true), (2.0, false), (2.0, true)]) {
    testWidgets('the movie chips, facts and facets are accessible on '
        '${scale * 100}% text at 320 dp${trueBlack ? ', true black' : ''}', (
      tester,
    ) async {
      useTextScale(tester, scale);
      final app = await start(tester, const Size(320, 640));
      if (trueBlack) {
        await app.services.preferences.setThemeMode(AppThemeMode.dark);
        await app.services.preferences.setTrueBlack(true);
      }
      await addServer(app, 'Films', _films());
      final semantics = tester.ensureSemantics();
      await openLibrary(tester, app);

      for (final sort in ['Runtime', 'In cinemas', 'Monitored status']) {
        await _chooseSort(tester, sort);
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      }
      for (final label in ['Downloaded', 'Wanted', 'All']) {
        await _choose(tester, label);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
      }
      await openFilters(tester);
      await expectAccessibleThroughout(
        tester,
        bothThemes: !trueBlack,
        scrollable: find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(Scrollable),
        ),
      );
      semantics.dispose();
      await app.stop(tester);
    });
  }

  test('the chips are the generic ones and the movie ones', () {
    expect(quickChoices(_films()), [
      quickAll,
      quickMonitored,
      quickUnmonitored,
      'missing',
      'downloaded',
      'belowCutoff',
      'released',
      'wanted',
    ]);
  });

  test('a movie sort with no fact is ordered by title', () {
    final entries = [
      for (final item in _films().items) LibraryEntry(item, ordering: _films()),
    ];
    final sorted = sortEntries(entries, const LibrarySort(field: 'runtime'));

    expect(
      [for (final entry in sorted) entry.item.title],
      ['Gamma', 'Alpha', 'Beta', 'Delta'],
    );
  });
}
