import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:prowlarr/src/screens/result_filter.dart';
import 'package:prowlarr/src/screens/result_kind.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

List<Object?> _categories(int id, String name) => [
  {'id': id, 'name': name, 'subCategories': <Object?>[]},
  {'id': 100000 + id, 'subCategories': <Object?>[]},
];

Map<String, Object?> _record(
  Map<String, Object?> base,
  String title, {
  Object? categories,
  bool drop = false,
  int? seeders,
}) {
  final record = {...base};
  record['title'] = title;
  record['guid'] = 'guid-$title';
  if (drop) {
    record.remove('categories');
  } else if (categories != null) {
    record['categories'] = categories;
  }
  if (seeders != null) record['seeders'] = seeders;
  return record;
}

Map<String, Object?> get _movie => records(fixture('search_mixed'))[0];

Map<String, Object?> get _movieTorrent => records(fixture('search_mixed'))[2];

Map<String, Object?> get _show => records(fixture('search_page_1'))[0];

List<Map<String, Object?>> _results() => [
  _record(_movie, 'Film'),
  _record(_movieTorrent, 'Film Two'),
  _record(_show, 'Show'),
  _record(_movieTorrent, 'Album', categories: _categories(3040, 'Audio/FLAC')),
  _record(_movie, 'Novel', categories: _categories(7020, 'Books/Ebook')),
  _record(_movieTorrent, 'Console', categories: _categories(1000, 'Console')),
  _record(
    _movie,
    'Strange',
    categories: [
      {'id': 9000, 'subCategories': <Object?>[]},
    ],
  ),
  _record(_movie, 'Mystery', drop: true),
];

Future<Release> _parsed(Map<String, Object?> record) async {
  final harness = Harness();
  harness.server.routes['GET search'] = jsonAnswer([record]);
  final page = await succeed(harness.indexers.search('a'));
  return page.single;
}

Future<Harness> _open(
  WidgetTester tester, {
  ThemeData? theme,
  double width = 400,
  double scale = 1,
  double height = 8000,
  List<Map<String, Object?>>? results,
  bool openTools = true,
}) async {
  useScreenSize(tester, width, height);
  useTextScale(tester, scale);
  final harness = Harness();
  harness.server.routes['GET search'] = jsonAnswer(results ?? _results());
  harness.server.routes['GET downloadclient'] = jsonAnswer(
    fixture('downloadclient_four'),
  );
  final screen = ProwlarrModule().routes().single;
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: theme ?? ArrTheme.light(),
        localizationsDelegates: const [
          ProwlarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        home: Builder(
          builder: (context) =>
              screen.builder(context, harness.context, const {}),
        ),
      ),
    ),
  );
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

Finder _tileOf(String title) =>
    find.descendant(of: _row(title), matching: find.byType(ResultKindTile));

Finder _chip(String name) => find.descendant(
  of: find.byKey(ValueKey('result-kind-$name')),
  matching: find.byType(ChoiceChip),
);

Future<void> _choose(WidgetTester tester, String name) async {
  await tester.tap(_chip(name));
  await tester.pumpAndSettle();
}

List<String> _shown(WidgetTester tester) => [
  for (final element in find.byType(ReleaseRow).evaluate())
    (element.widget as ReleaseRow).release.title,
];

const _all = [
  'Film',
  'Film Two',
  'Show',
  'Album',
  'Novel',
  'Console',
  'Strange',
  'Mystery',
];

void main() {
  group('the kind of a result', () {
    for (final (name, categories, kind) in <(String, Object?, ResultKind?)>[
      ('2040', _categories(2040, 'Movies/HD'), ResultKind.movies),
      ('5040', _categories(5040, 'TV/HD'), ResultKind.tv),
      ('3010', _categories(3010, 'Audio/MP3'), ResultKind.audio),
      ('7020', _categories(7020, 'Books/Ebook'), ResultKind.books),
      ('1000', _categories(1000, 'Console'), ResultKind.other),
      ('4000', _categories(4000, 'PC'), ResultKind.other),
      ('6000', _categories(6000, 'XXX'), ResultKind.other),
      ('8000', _categories(8000, 'Other'), ResultKind.other),
      (
        'an id the app does not know',
        [
          {'id': 9000},
        ],
        ResultKind.other,
      ),
      (
        'only a custom id',
        [
          {'id': 102040},
        ],
        ResultKind.other,
      ),
      (
        'the first known id by server order',
        [
          {'id': 102040},
          {'id': 5040},
          {'id': 2040},
        ],
        ResultKind.tv,
      ),
      ('an empty list', <Object?>[], null),
      (
        'no id at all',
        [
          {'name': 'x'},
        ],
        null,
      ),
      ('not a list', 'text', null),
    ]) {
      test('$name is $kind', () async {
        final release = await _parsed(
          _record(_movie, 'T', categories: categories),
        );

        expect(kindOf(release), kind);
      });
    }

    test('a result with no categories field has no kind', () async {
      final release = await _parsed(_record(_movie, 'T', drop: true));

      expect(kindOf(release), isNull);
    });

    test('the recorded fixtures carry movies and TV', () async {
      expect(kindOf(await _parsed(_movie)), ResultKind.movies);
      expect(kindOf(await _parsed(_show)), ResultKind.tv);
      for (final name in ['search_audio', 'search_tv', 'search']) {
        for (final record in records(fixture(name))) {
          expect(kindOf(await _parsed(record)), isNotNull, reason: name);
        }
      }
    });

    test('counts only the results that have a kind', () async {
      final releases = [for (final record in _results()) await _parsed(record)];

      expect(kindCounts(releases), {
        ResultKind.movies: 2,
        ResultKind.tv: 1,
        ResultKind.audio: 1,
        ResultKind.books: 1,
        ResultKind.other: 2,
      });
    });

    test('the filter keeps one kind and drops the results with none', () async {
      final releases = [for (final record in _results()) await _parsed(record)];
      const filter = ResultFilter(kind: ResultKind.movies);

      expect(filter.active, isTrue);
      expect(filter.apply(releases).map((one) => one.title), [
        'Film',
        'Film Two',
      ]);
      expect(const ResultFilter().apply(releases), hasLength(8));
      expect(filter, const ResultFilter(kind: ResultKind.movies));
      expect(
        filter.hashCode,
        const ResultFilter(kind: ResultKind.movies).hashCode,
      );
      expect(filter, isNot(const ResultFilter(kind: ResultKind.tv)));
      expect(
        filter.withProtocol(DownloadProtocol.usenet).kind,
        ResultKind.movies,
      );
      expect(filter.withWords('a').kind, ResultKind.movies);
      expect(filter.withHideDead(hide: true).kind, ResultKind.movies);
      expect(filter.withKind(null).active, isFalse);
    });
  });

  group('the tile', () {
    testWidgets('names the kind of each result and leaves one without', (
      tester,
    ) async {
      await _open(tester);

      for (final (title, word) in [
        ('Film', 'Movies'),
        ('Film Two', 'Movies'),
        ('Show', 'TV'),
        ('Album', 'Audio'),
        ('Novel', 'Books'),
        ('Console', 'Other'),
        ('Strange', 'Other'),
      ]) {
        expect(_tileOf(title), findsOneWidget, reason: title);
        expect(
          find.descendant(of: _tileOf(title), matching: find.text(word)),
          findsOneWidget,
          reason: title,
        );
      }
      expect(_tileOf('Mystery'), findsNothing);
      expect(
        find.descendant(of: _row('Mystery'), matching: find.text('Other')),
        findsNothing,
      );
    });

    testWidgets('keeps the categories line and the seeder badge', (
      tester,
    ) async {
      await _open(tester);

      expect(
        find.descendant(
          of: _row('Album'),
          matching: find.text('Categories: Audio/FLAC'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _row('Show'), matching: find.text('No seeders')),
        findsOneWidget,
      );
      expect(_tileOf('Show'), findsOneWidget);
    });

    testWidgets('has an icon and a word and no state colour', (tester) async {
      await _open(tester);

      final tile = _tileOf('Film');
      expect(
        find.descendant(of: tile, matching: find.byIcon(Icons.movie_outlined)),
        findsOneWidget,
      );
      final decoration =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: tile,
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      final state = ItemStateColors.ofContext(tester.element(tile));
      final reserved = {
        for (final tone in [
          state.missing,
          state.downloading,
          state.downloaded,
          state.partial,
          state.needsAttention,
        ]) ...[tone.container, tone.onContainer, tone.accent],
      };
      final colours = {
        decoration.color,
        (decoration.border! as Border).top.color,
        for (final text in tester.widgetList<Text>(
          find.descendant(of: tile, matching: find.byType(Text)),
        ))
          text.style?.color,
        for (final icon in tester.widgetList<Icon>(
          find.descendant(of: tile, matching: find.byType(Icon)),
        ))
          icon.color,
      };
      expect(colours.intersection(reserved), isEmpty);
    });

    testWidgets('is read once by TalkBack, before the title', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(tester);

      final label = tester
          .getSemantics(
            find
                .descendant(
                  of: _row('Film'),
                  matching: find.byType(MergeSemantics),
                )
                .first,
          )
          .label;

      expect(label, startsWith('Movies'));
      expect(
        'Movies'.allMatches(label.replaceAll('Movies/HD', '')),
        hasLength(1),
      );
      expect(label.indexOf('Film'), greaterThan(label.indexOf('Movies')));
      semantics.dispose();
    });
  });

  group('the kind chips', () {
    testWidgets('list only the kinds present, with counts of what was found', (
      tester,
    ) async {
      await _open(tester);

      expect(find.text('All kinds'), findsOneWidget);
      for (final (key, text) in [
        ('movies', 'Movies 2'),
        ('tv', 'TV 1'),
        ('audio', 'Audio 1'),
        ('books', 'Books 1'),
        ('other', 'Other 2'),
      ]) {
        expect(
          find.descendant(
            of: find.byKey(ValueKey('result-kind-$key')),
            matching: find.text(text),
          ),
          findsOneWidget,
          reason: key,
        );
      }
      expect(find.text('8 results'), findsOneWidget);
      expect(find.textContaining('the indexers are not asked'), findsOneWidget);
    });

    testWidgets('leave out a kind no result has', (tester) async {
      await _open(
        tester,
        results: [_results()[0], _results()[1], _results()[2]],
      );

      expect(find.byKey(const ValueKey('result-kind-movies')), findsOneWidget);
      expect(find.byKey(const ValueKey('result-kind-tv')), findsOneWidget);
      expect(find.byKey(const ValueKey('result-kind-audio')), findsNothing);
      expect(find.byKey(const ValueKey('result-kind-books')), findsNothing);
      expect(find.byKey(const ValueKey('result-kind-other')), findsNothing);
    });

    testWidgets('are not offered when every result is of one kind', (
      tester,
    ) async {
      await _open(tester, results: [_results()[0], _results()[1]]);

      expect(find.text('All kinds'), findsNothing);
      expect(find.byKey(const ValueKey('result-kind-movies')), findsNothing);
      expect(_tileOf('Film'), findsOneWidget);
    });

    testWidgets('narrow the list on the device and ask nothing', (
      tester,
    ) async {
      final harness = await _open(tester);

      await _choose(tester, 'movies');
      expect(_shown(tester), ['Film', 'Film Two']);
      expect(find.text('2 of 8 results shown'), findsOneWidget);

      await _choose(tester, 'other');
      expect(_shown(tester), ['Console', 'Strange']);

      await _choose(tester, 'tv');
      expect(_shown(tester), ['Show']);

      await tester.tap(find.widgetWithText(ChoiceChip, 'All kinds'));
      await tester.pumpAndSettle();
      expect(_shown(tester), _all);
      expect(find.text('8 results'), findsOneWidget);
      expect(harness.server.requests, isEmpty);
    });

    testWidgets('keep their counts of the found results while others filter', (
      tester,
    ) async {
      await _open(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Usenet'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('result-kind-movies')),
          matching: find.text('Movies 2'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('combine with the protocol, Hide dead and the words', (
      tester,
    ) async {
      await _open(tester);

      await _choose(tester, 'movies');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Torrent'));
      await tester.pumpAndSettle();
      expect(_shown(tester), ['Film Two']);
      expect(find.text('1 of 8 results shown'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'All protocols'));
      await tester.pumpAndSettle();
      await _choose(tester, 'tv');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Hide dead'));
      await tester.pumpAndSettle();
      expect(_shown(tester), isEmpty);
      expect(find.text('0 of 8 results shown'), findsOneWidget);
      expect(find.text('1 result with no seeders hidden'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Hide dead'));
      await tester.pumpAndSettle();
      await _choose(tester, 'movies');
      await tester.enterText(
        find.widgetWithText(TextField, 'Words in the title or indexer'),
        'two',
      );
      await tester.pumpAndSettle();
      expect(_shown(tester), ['Film Two']);
    });

    testWidgets('say why nothing shows and clear everything', (tester) async {
      final harness = await _open(tester);
      final words = find.widgetWithText(
        TextField,
        'Words in the title or indexer',
      );

      await _choose(tester, 'books');
      await tester.enterText(words, 'film');
      await tester.pumpAndSettle();

      expect(_shown(tester), isEmpty);
      expect(
        find.text(
          'No found result of kind Books matches the filters. They are '
          'hidden, not lost.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Show all results'));
      await tester.pumpAndSettle();

      expect(_shown(tester), _all);
      expect(tester.widget<TextField>(words).controller!.text, isEmpty);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'All kinds'))
            .selected,
        isTrue,
      );
      expect(harness.server.requests, isEmpty);
    });

    testWidgets('keep a chosen kind that a new search no longer finds', (
      tester,
    ) async {
      final harness = await _open(tester);
      await _choose(tester, 'books');

      harness.server.routes['GET search'] = jsonAnswer([
        _results()[0],
        _results()[2],
      ]);
      await tester.enterText(find.byType(TextField).first, 'b');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(_shown(tester), isEmpty);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('result-kind-books')),
          matching: find.text('Books 0'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'All kinds'));
      await tester.pumpAndSettle();
      expect(_shown(tester), ['Film', 'Show']);
    });

    testWidgets('are buttons that say the kind, the count and the choice', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _open(tester);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Movies, 2 results')),
        isSemantics(
          label: 'Movies, 2 results',
          isButton: true,
          isSelected: false,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
          hasEnabledState: true,
          isEnabled: true,
        ),
      );
      expect(find.bySemanticsLabel('Books, 1 result'), findsOneWidget);

      await _choose(tester, 'movies');

      expect(
        tester.getSemantics(find.bySemanticsLabel('Movies, 2 results')),
        isSemantics(
          label: 'Movies, 2 results',
          isButton: true,
          isSelected: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
          hasEnabledState: true,
          isEnabled: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('are at least 48 dp high', (tester) async {
      await _open(tester);

      for (final name in ['movies', 'tv', 'audio', 'books', 'other']) {
        expect(
          tester.getSize(_chip(name)).height,
          greaterThanOrEqualTo(48),
          reason: name,
        );
      }
    });
  });

  group('selecting', () {
    Future<void> tick(WidgetTester tester, String title) async {
      final box = find.descendant(
        of: _row(title),
        matching: find.byType(Checkbox),
      );
      await tester.ensureVisible(box);
      await tester.tap(box);
      await tester.pumpAndSettle();
    }

    testWidgets('keeps a hidden result selected and says how many', (
      tester,
    ) async {
      await _open(tester);
      await tester.tap(find.text('Select results to grab several'));
      await tester.pumpAndSettle();
      await tick(tester, 'Film');
      await tick(tester, 'Show');
      expect(find.text('2 results selected'), findsOneWidget);

      await _choose(tester, 'tv');

      expect(find.text('1 result selected'), findsOneWidget);
      expect(
        find.text(
          '1 selected result is hidden by the filters and is not grabbed '
          'until it is shown again',
        ),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'All kinds'));
      await tester.pumpAndSettle();

      expect(find.text('2 results selected'), findsOneWidget);
      expect(find.textContaining('hidden by the filters'), findsNothing);
    });

    testWidgets('ticking under a kind does not drop the hidden ones', (
      tester,
    ) async {
      await _open(tester);
      await tester.tap(find.text('Select results to grab several'));
      await tester.pumpAndSettle();
      await tick(tester, 'Film');
      await _choose(tester, 'tv');
      await tick(tester, 'Show');

      expect(find.text('1 result selected'), findsOneWidget);
      expect(
        find.textContaining('1 selected result is hidden'),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'All kinds'));
      await tester.pumpAndSettle();

      expect(find.text('2 results selected'), findsOneWidget);
    });

    testWidgets('grabs only what is shown', (tester) async {
      final harness = await _open(tester);
      harness.server.routes['POST search/bulk'] = jsonAnswer(
        fixture('bulk_two'),
      );
      await tester.tap(find.text('Select results to grab several'));
      await tester.pumpAndSettle();
      await tick(tester, 'Film');
      await tick(tester, 'Show');
      await _choose(tester, 'tv');

      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Grab 1 result'),
            )
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('keep sorting working under a kind', (tester) async {
      await _open(tester);
      await _choose(tester, 'movies');

      await tester.tap(find.byType(ReleaseSortButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seeders').last, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(_shown(tester), ['Film Two', 'Film']);
      expect(find.text('2 of 8 results shown'), findsOneWidget);
    });
  });

  group('at 320 dp', () {
    for (var step = 4; step <= 12; step++) {
      final scale = step / 4;
      testWidgets('${scale * 100}% text keeps the tiles and chips whole', (
        tester,
      ) async {
        await _open(tester, width: narrowWidth, scale: scale);

        expect(tester.takeException(), isNull);
        expectChipLabelsFit([
          'All kinds',
          'Movies 2',
          'TV 1',
          'Audio 1',
          'Books 1',
          'Other 2',
        ]);
        expect(find.byType(ResultKindTile), findsWidgets);
        expectTextFits(
          find.descendant(
            of: find.byType(ResultKindTile),
            matching: find.byType(RichText),
          ),
        );
        expectTextFits(
          find.descendant(
            of: find.byType(ReleaseRow),
            matching: find.byType(RichText),
          ),
        );
      });
    }

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets('${scale * 100}% text in $name passes', (tester) async {
          final semantics = tester.ensureSemantics();
          await _open(tester, theme: theme, width: narrowWidth, scale: scale);

          final surface = Theme.of(tester.element(find.byType(Scaffold).first))
              .colorScheme
              .surface;
          if (name == 'light') {
            expect(surface.computeLuminance(), greaterThan(0.5));
          } else {
            expect(surface.computeLuminance(), lessThan(0.05));
          }
          if (name == 'true black') {
            expect(surface, const Color(0xFF000000));
          }
          await _choose(tester, 'other');
          await tester.tap(find.widgetWithText(ChoiceChip, 'All kinds'));
          await tester.pumpAndSettle();
          expect(_tileOf('Film'), findsOneWidget);
          await expectAccessibleThroughout(
            tester,
            scrollable: find
                .descendant(
                  of: find.byType(ListView).hitTestable().first,
                  matching: find.byType(Scrollable),
                )
                .first,
            bothThemes: false,
            pages: 100,
          );
          semantics.dispose();
        });
      }
    }
  });

  group('a long list', () {
    testWidgets('builds only the rows near the screen', (tester) async {
      final many = [
        for (var index = 0; index < 300; index++)
          _record(
            index.isEven ? _movie : _show,
            'Row $index',
            categories: index.isEven
                ? _categories(2040, 'Movies/HD')
                : _categories(5040, 'TV/HD'),
          ),
      ];
      await _open(tester, height: 640, results: many, openTools: false);

      expect(
        find.byType(ReleaseRow, skipOffstage: false).evaluate().length,
        lessThan(30),
      );
      expect(find.byType(ReleaseRow, skipOffstage: false), findsWidgets);

      await tester.tap(find.text('Filter and select'));
      await tester.pumpAndSettle();
      await _choose(tester, 'movies');

      expect(find.text('150 of 300 results shown'), findsOneWidget);
      expect(
        find.byType(ReleaseRow, skipOffstage: false).evaluate().length,
        lessThan(30),
      );
      expect(
        find.byType(ResultKindTile, skipOffstage: false).evaluate().length,
        lessThan(30),
      );
    });
  });
}
