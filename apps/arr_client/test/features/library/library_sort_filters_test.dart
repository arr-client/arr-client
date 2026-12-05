library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_query.dart';
import 'package:arr_client/features/library/library_quick_filters.dart';
import 'package:arr_client/features/library/library_tiles.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';
import 'library_screen_test.dart'
    show addServer, movie, openLibrary, shown, start;
import 'ordering_support.dart';

const _titles = ['Alpha', 'Beta', 'Delta', 'Gamma'];

final _next = {
  'Alpha': DateFact(DateTime.utc(2026, 12, 20)),
  'Delta': DateFact(DateTime.utc(2026, 12, 8)),
  'Gamma': DateFact(DateTime.utc(2026, 12, 8)),
};

ScriptedOrdering _shows() => ScriptedOrdering(
  items: [
    movie('Alpha', year: 2000),
    movie('Beta', year: 2001, monitored: false),
    movie('Delta', year: 2002),
    movie('Gamma', year: 2003),
  ],
  facts: {
    'nextAiring': _next,
    'network': {'Alpha': const TextFact('HBO'), 'Gamma': const TextFact('AMC')},
    'seasons': {
      'Alpha': const CountFact(1),
      'Beta': const CountFact(12),
      'Gamma': const CountFact(3),
    },
    'episodeProgress': {
      'Alpha': const ProgressFact(files: 5, episodes: 10),
      'Beta': const ProgressFact(files: 0, episodes: 0),
      'Gamma': const ProgressFact(files: 9, episodes: 10),
    },
  },
  quick: {
    'continuing': {'Alpha', 'Gamma'},
    'ended': {'Beta'},
    'missing': {'Gamma', 'Delta'},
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

void _expectWhole(WidgetTester tester, Pattern text, {int count = 1}) {
  final found = find.textContaining(text);
  expect(found, findsAtLeastNWidgets(count));
  for (final element in found.evaluate()) {
    final paragraph = tester.renderObject<RenderParagraph>(
      find.byElementPredicate((candidate) => candidate == element),
    );
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: '$text is cut: ${paragraph.text.toPlainText()} ${paragraph.size}',
    );
  }
}

Future<LibraryView> _saved(TestApp app, WidgetTester tester) async {
  final home = await app.activeProfile;
  return app.services.preferences.view(home, MediaKind.movie);
}

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

void main() {
  testWidgets('a library of a service without the capability has neither', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(
      app,
      'Films',
      FakeLibrary(items: [movie('Alpha'), movie('Beta')]),
    );
    await openLibrary(tester, app);

    expect(find.byType(QuickFilters), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    await _openSort(tester);
    expect(find.byType(CheckedPopupMenuItem<LibrarySort>), findsNWidgets(6));
    for (final label in ['Title', 'Date added', 'Year', 'Size on disk']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Next airing'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('the sort menu offers every key of Sonarr', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);

    await _openSort(tester);
    final offered = <String>[];
    final menu = find.byType(CheckedPopupMenuItem<LibrarySort>);
    final labels = [
      'Title',
      'Monitored status',
      'Network',
      'Quality profile',
      'Next airing',
      'Previous airing',
      'Date added',
      'Seasons',
      'Episode progress',
      'Episode count',
      'Latest season',
      'Path',
      'Size on disk',
      'Rating',
      'Tags',
      'Year',
    ];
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
    expect(menu, findsNWidgets(labels.length + 2));
    await app.stop(tester);
  });

  testWidgets('the chips narrow the list as Sonarr\'s quick filters do', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    for (final label in [
      'All',
      'Monitored',
      'Unmonitored',
      'Continuing',
      'Ended',
      'Missing',
    ]) {
      expect(_chip(label), findsOneWidget, reason: label);
    }
    expect(shown(tester, _titles), _titles);
    expect(tester.widget<ChoiceChip>(_chip('All')).selected, isTrue);

    await _choose(tester, 'Continuing');
    expect(shown(tester, _titles), ['Alpha', 'Gamma']);
    expect(tester.widget<ChoiceChip>(_chip('Continuing')).selected, isTrue);
    expect(tester.widget<ChoiceChip>(_chip('All')).selected, isFalse);

    await _choose(tester, 'Ended');
    expect(shown(tester, _titles), ['Beta']);

    await _choose(tester, 'Missing');
    expect(shown(tester, _titles), ['Delta', 'Gamma']);
    expect((await _saved(app, tester)).filters.quick, 'missing');

    await _choose(tester, 'Unmonitored');
    expect(shown(tester, _titles), ['Beta']);
    expect((await _saved(app, tester)).filters.quick, isNull);
    expect((await _saved(app, tester)).filters.monitored, isFalse);

    await _choose(tester, 'Monitored');
    expect(shown(tester, _titles), ['Alpha', 'Delta', 'Gamma']);

    await _choose(tester, 'All');
    expect(shown(tester, _titles), _titles);
    await app.stop(tester);
  });

  testWidgets('the filter button keeps its name and counts a chip', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    expect(find.byTooltip('Filters'), findsOneWidget);

    await _choose(tester, 'Missing');

    expect(find.byTooltip('Filters, 1 on'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('the chip chosen is kept for the profile', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    await _choose(tester, 'Ended');

    await app.stop(tester);
    final again = await start(tester);
    final shows = _shows();
    await addServer(again, 'Shows', shows);
    final home = await again.activeProfile;
    await again.services.preferences.saveView(
      home,
      MediaKind.movie,
      const LibraryView(filters: LibraryFilters(quick: 'ended')),
    );
    await openLibrary(tester, again);

    expect(shown(tester, _titles), ['Beta']);
    expect(tester.widget<ChoiceChip>(_chip('Ended')).selected, isTrue);
    await again.stop(tester);
  });

  testWidgets('next airing puts those with none last, in both directions', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);

    await _chooseSort(tester, 'Next airing');
    expect(shown(tester, _titles), ['Delta', 'Gamma', 'Alpha', 'Beta']);
    expect(
      (await _saved(app, tester)).sort,
      const LibrarySort(field: 'nextAiring'),
    );

    await _chooseSort(tester, 'Descending');
    expect(shown(tester, _titles), ['Alpha', 'Delta', 'Gamma', 'Beta']);
    expect(
      (await _saved(app, tester)).sort,
      const LibrarySort(field: 'nextAiring', ascending: false),
    );
    await app.stop(tester);
  });

  testWidgets('each tile shows the one fact of the order, in grid and list', (
    tester,
  ) async {
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);

    await _chooseSort(tester, 'Next airing');
    expect(find.textContaining('2026'), findsNWidgets(3));
    expect(find.text('No next airing'), findsOneWidget);

    await _chooseSort(tester, 'Network');
    expect(find.text('HBO'), findsOneWidget);
    expect(find.text('AMC'), findsOneWidget);
    expect(find.text('No network'), findsNWidgets(2));

    await _chooseSort(tester, 'Seasons');
    expect(find.text('12 seasons'), findsOneWidget);
    expect(find.text('1 season'), findsOneWidget);

    await _chooseSort(tester, 'Episode progress');
    expect(find.textContaining('50% (5/10)'), findsOneWidget);
    expect(find.textContaining('100% (0/0)'), findsOneWidget);

    await tester.tap(find.byTooltip('Show as list'));
    await tester.pumpAndSettle();
    expect(find.textContaining('90% (9/10)'), findsOneWidget);

    await _chooseSort(tester, 'Title');
    expect(find.textContaining('/10)'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('a tile reads its fact aloud with its title and state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final app = await start(tester);
    await addServer(app, 'Shows', _shows());
    await openLibrary(tester, app);
    await _chooseSort(tester, 'Seasons');

    expect(
      find.bySemanticsLabel(RegExp(r'^Beta, .*12 seasons')),
      findsOneWidget,
    );
    await _chooseSort(tester, 'Next airing');
    expect(
      find.bySemanticsLabel(RegExp(r'^Alpha, .*Next airing .*2026')),
      findsOneWidget,
    );
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('a quick filter this version does not know is dropped', (
    tester,
  ) async {
    final app = await start(tester);
    final home = await app.activeProfile;
    await addServer(app, 'Shows', _shows());
    await app.services.preferences.saveView(
      home,
      MediaKind.movie,
      const LibraryView(filters: LibraryFilters(quick: 'trending')),
    );
    await openLibrary(tester, app);

    expect(shown(tester, _titles), _titles);
    expect(find.byTooltip('Filters'), findsOneWidget);
    expect((await _saved(app, tester)).filters.quick, isNull);
    expect(tester.widget<ChoiceChip>(_chip('All')).selected, isTrue);
    await app.stop(tester);
  });

  testWidgets('a quick filter on a service that offers none is dropped', (
    tester,
  ) async {
    final app = await start(tester);
    final home = await app.activeProfile;
    await addServer(app, 'Films', FakeLibrary(items: [movie('Alpha')]));
    await app.services.preferences.saveView(
      home,
      MediaKind.movie,
      const LibraryView(filters: LibraryFilters(quick: 'missing')),
    );
    await openLibrary(tester, app);

    expect(find.byTooltip('Filters'), findsOneWidget);
    expect((await _saved(app, tester)).filters.quick, isNull);
    await app.stop(tester);
  });

  testWidgets('zero seasons is a number and a size of nothing shows no line', (
    tester,
  ) async {
    final app = await start(tester);
    final shows = _shows();
    shows.facts['seasons']!['Delta'] = const CountFact(0);
    await addServer(app, 'Shows', shows);
    await openLibrary(tester, app);

    await _chooseSort(tester, 'Seasons');
    await _chooseSort(tester, 'Ascending');
    expect(shown(tester, _titles), ['Delta', 'Alpha', 'Gamma', 'Beta']);
    expect(find.text('0 seasons'), findsOneWidget);
    await _chooseSort(tester, 'Size on disk');
    expect(find.textContaining('Nothing'), findsNothing);
    expect(find.textContaining('No files'), findsNothing);
    await app.stop(tester);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('the chips and facts are accessible at 320 dp, '
        '${scale * 100}% text', (tester) async {
      final app = await start(tester, const Size(320, 640));
      final semantics = tester.ensureSemantics();
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await addServer(app, 'Shows', _shows());
      await openLibrary(tester, app);
      await _chooseSort(tester, 'Next airing');

      expect(tester.takeException(), isNull);
      for (final layout in ['Show as list', 'Show as grid']) {
        await tester.tap(find.byTooltip(layout));
        await tester.pumpAndSettle();
        for (final (sort, text) in [
          ('Next airing', '2026'),
          ('Episode progress', '/10)'),
          ('Network', 'HBO'),
        ]) {
          await _chooseSort(tester, sort);
          _expectWhole(tester, text);
        }
        await _chooseSort(tester, 'Next airing');
        await expectAccessibleThroughout(tester);
        for (final label in ['Missing', 'All']) {
          await _choose(tester, label);
          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(tester);
        }
      }
      semantics.dispose();
      await app.stop(tester);
    });
  }

  for (final (scale, trueBlack) in [(1.0, false), (2.0, false), (2.0, true)]) {
    testWidgets('chips and fact lines on ${scale * 100}% text'
        '${trueBlack ? ' on true black' : ''}', (tester) async {
      useScreenSize(tester, 320, 640);
      final semantics = tester.ensureSemantics();
      final entry = LibraryEntry(
        Movie(
          ref: const ItemRef(
            instanceId: 'x',
            kind: MediaKind.movie,
            remoteId: 1,
          ),
          title: 'Alpha',
          sortTitle: 'alpha',
          monitored: true,
          state: ItemState.missing,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => ListView(
                children: [
                  QuickFilters(
                    choices: quickChoices(_shows()),
                    selected: 'missing',
                    onChoose: (_) {},
                  ),
                  SizedBox(
                    height: LibraryListTile.height(context, showsFact: true),
                    child: LibraryListTile(
                      entry: entry,
                      artwork: _NoArtwork(),
                      fact: 'Dec 8, 2026',
                      onTap: () {},
                    ),
                  ),
                  SizedBox(
                    width: 100,
                    height: LibraryGridTile.height(
                      context,
                      100,
                      showsInstance: false,
                      showsFact: true,
                    ),
                    child: LibraryGridTile(
                      entry: entry,
                      artwork: _NoArtwork(),
                      width: 100,
                      fact: 'Dec 8, 2026',
                      showsFact: true,
                      onTap: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await expectAccessible(tester);
      semantics.dispose();
    });
  }
}
