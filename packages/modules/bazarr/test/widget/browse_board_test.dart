import 'dart:convert';

import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

class _Library extends FakeBazarr {
  _Library({this.series = const [], this.movies = const []});

  List<Map<String, Object?>> series;
  List<Map<String, Object?>> movies;

  Result<ServiceResponse, HttpError> _slice(
    List<Map<String, Object?>> all,
    ServiceRequest request,
  ) {
    final query = queryOf(request);
    final start = int.parse(query['start']!);
    final length = int.parse(query['length']!);
    return jsonAnswer({
      'data': all.skip(start).take(length).toList(),
      'total': all.length,
    });
  }

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final plain = await super.send(request);
    if (down != null) return plain;
    return switch (asked(request)) {
      'GET series' when series.isNotEmpty => _slice(series, request),
      'GET movies' when movies.isNotEmpty => _slice(movies, request),
      _ => plain,
    };
  }
}

List<Map<String, Object?>> _more() => [
  for (var index = 0; index < 120; index++)
    {
      ...records('series').first,
      'episodeMissingCount': 0,
      'sonarrSeriesId': 100 + index,
      'title': 'T$index',
    },
];

const _main = '/instances/$instanceId/bazarr/subtitles';

List<Map<String, Object?>> _mixed() {
  final noProfile = records('series_no_profile');
  for (final (index, record) in noProfile.indexed) {
    record['sonarrSeriesId'] = 10 + index;
  }
  final series = records('series');
  series.last['episodeFileCount'] = 2;
  return [...series, ...noProfile];
}

Future<Harness> _open(
  WidgetTester tester, {
  FakeBazarr? server,
  FakeCache? cache,
  Size size = const Size(400, 3000),
  double textScale = 1,
  ThemeData? theme,
  bool series = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(latest, server, cache);
  final module = BazarrModule();
  final router = GoRouter(
    initialLocation: _main,
    routes: [
      for (final screen in module.routes())
        GoRoute(
          path: '/instances/:instanceId/${screen.path}',
          builder: (context, state) => screen.builder(
            context,
            harness.context,
            {...state.pathParameters, ...state.uri.queryParameters},
          ),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        theme: theme ?? ArrTheme.light(),
        localizationsDelegates: const [
          BazarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Browse'));
  await tester.tap(find.text('Browse'));
  await tester.pumpAndSettle();
  if (series) {
    await tester.tap(find.widgetWithText(ChoiceChip, 'Series'));
    await tester.pumpAndSettle();
  }
  return harness;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _row(String word) =>
    find.bySemanticsLabel(RegExp('^$word: .*[.]')).first;

Future<void> _showMore(WidgetTester tester) async {
  final more = find.text('Show more');
  for (var step = 0; step < 60 && more.evaluate().isEmpty; step++) {
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pump();
  }
  await _tap(tester, more);
}

Future<void> _toTop(WidgetTester tester) async {
  for (var step = 0; step < 200; step++) {
    await tester.drag(find.byType(ListView).last, const Offset(0, 600));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

String _spoken(WidgetTester tester, Finder row) =>
    tester.getSemantics(row).label;

void main() {
  testWidgets('tints each series by what is missing, with icon and words', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _open(tester, server: _Library(series: _mixed()));

    expect(find.text('Missing 4'), findsOneWidget);
    expect(find.text('Complete'), findsOneWidget);
    expect(find.text('No language profile'), findsNWidgets(2));
    expect(find.byIcon(Icons.error_outline), findsWidgets);
    expect(find.byIcon(Icons.check_circle_outline), findsWidgets);
    expect(find.byIcon(Icons.block), findsWidgets);
    expect(find.text('0 of 4 episodes have every subtitle'), findsOneWidget);
    expect(find.text('No episode files'), findsNWidgets(2));
    expect(
      find.text('Bazarr never searches a title with no language profile.'),
      findsNWidgets(2),
    );
    expect(find.textContaining('Last aired'), findsWidgets);
    expect(harness.server.sent, containsAllInOrder(['GET series']));
    expect(
      harness.server.requests.where((r) => r.method != HttpMethod.get),
      isEmpty,
    );
    semantics.dispose();
  });

  testWidgets('does not call a series with no episode files complete', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, server: _Library(series: records('series')));

    expect(find.text('Complete'), findsNothing);
    expect(find.text('No episode files'), findsOneWidget);
    expect(find.byIcon(Icons.folder_off_outlined), findsWidgets);
    expect(find.widgetWithText(FilterChip, 'Complete 0'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'No files 1'), findsOneWidget);
    expect(
      _spoken(tester, _row('No episode files')),
      startsWith('No episode files: '),
    );

    await _tap(tester, find.widgetWithText(FilterChip, 'Complete 0'));
    expect(find.text('No episode files'), findsNothing);
    await _tap(tester, find.widgetWithText(FilterChip, 'Complete 0'));
    await _tap(tester, find.widgetWithText(FilterChip, 'No files 1'));
    expect(find.text('Missing 4'), findsNothing);
    expect(find.text('No episode files'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('says what the figures cover while titles are not loaded', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, server: _Library(series: _more()));

    expect(
      find.textContaining('Counts, filters and the name box'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Complete: 50 of the 50 titles loaded'),
      findsOneWidget,
    );
    expect(find.byTooltip('All: 50 of the 50 titles loaded'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('says it for a kept list when Bazarr is down', (tester) async {
    final cache = FakeCache();
    await _open(
      tester,
      server: _Library(series: _more()),
      cache: cache,
    );
    final down = _Library(series: _more())
      ..down = failedAnswer(const Unreachable());
    await _open(tester, server: down, cache: cache);

    expect(find.text('50 of 120 loaded'), findsOneWidget);
    expect(
      find.textContaining('Counts, filters and the name box'),
      findsOneWidget,
    );
  });

  testWidgets('says the state first to a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, server: _Library(series: _mixed()));

    final missing = _spoken(tester, _row('Missing 4'));
    expect(missing, startsWith('Missing 4: '));
    expect(missing, contains('0 of 4 episodes have every subtitle'));
    expect(
      _spoken(tester, _row('No language profile')),
      startsWith('No language profile: '),
    );
    expect(_spoken(tester, _row('Complete')), startsWith('Complete: '));
    semantics.dispose();
  });

  testWidgets('summarises, and a figure filters the list', (tester) async {
    await _open(tester, server: _Library(series: _mixed()));

    expect(find.widgetWithText(FilterChip, 'All 4'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Complete 1'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Missing 1'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'No profile 2'), findsOneWidget);

    await _tap(tester, find.widgetWithText(FilterChip, 'No profile 2'));
    expect(find.text('No language profile'), findsNWidgets(2));
    expect(find.text('Complete'), findsNothing);
    expect(find.text('Missing 4'), findsNothing);

    await _tap(tester, find.widgetWithText(FilterChip, 'Missing 1'));
    expect(find.text('Missing 4'), findsOneWidget);
    expect(find.text('No language profile'), findsNothing);

    await _tap(tester, find.widgetWithText(FilterChip, 'Missing 1'));
    expect(find.text('No language profile'), findsNWidgets(2));
    expect(find.text('Complete'), findsOneWidget);
  });

  testWidgets('sorts by name, most missing and last aired', (tester) async {
    final library = _Library(series: _mixed());
    await _open(tester, server: library);

    double top(String word) => tester.getTopLeft(find.text(word).first).dy;

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Most missing'));
    expect(top('Missing 4'), lessThan(top('Complete')));

    final unsearched = find.text('No language profile');
    double at(Finder finder) => tester.getTopLeft(finder).dy;

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Last aired'));
    expect(at(unsearched.first), lessThan(top('Missing 4')));
    expect(top('Missing 4'), lessThan(at(unsearched.last)));
    expect(at(unsearched.last), lessThan(top('Complete')));

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Name'));
    expect(at(unsearched.first), lessThan(top('Missing 4')));
    expect(top('Missing 4'), lessThan(top('Complete')));
    expect(top('Complete'), lessThan(at(unsearched.last)));
  });

  testWidgets('offers no last aired sort for movies', (tester) async {
    await _open(tester, series: false);

    expect(find.widgetWithText(ChoiceChip, 'Most missing'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Last aired'), findsNothing);
    expect(find.textContaining('Missing: '), findsWidgets);
    expect(find.text('Missing 3'), findsNWidgets(2));
    expect(find.text('Missing 4'), findsNWidgets(2));
  });

  testWidgets('finds a title by part of its name', (tester) async {
    final library = _Library(series: _mixed());
    await _open(tester, server: library);
    final target = records('series').first['title']! as String;

    await tester.enterText(find.byType(TextField), target.toUpperCase());
    await tester.pumpAndSettle();
    expect(find.text('Missing 4'), findsOneWidget);
    expect(find.text('Complete'), findsNothing);

    await tester.enterText(find.byType(TextField), 'no such name');
    await tester.pumpAndSettle();
    expect(find.text('Nothing loaded matches.'), findsOneWidget);

    await _tap(tester, find.text('Show every title'));
    expect(find.text('Nothing loaded matches.'), findsNothing);
    expect(find.text('Complete'), findsOneWidget);
    expect(find.text('No language profile'), findsNWidgets(2));
  });

  testWidgets('shows the total and what is loaded', (tester) async {
    final all = [
      for (var index = 0; index < 120; index++)
        {
          ...records('series').last,
          'sonarrSeriesId': 100 + index,
          'title': 'T$index',
        },
    ];
    final library = _Library(series: all);
    await _open(tester, server: library);

    expect(find.text('50 of 120 loaded'), findsOneWidget);
    expect(
      find.textContaining('Counts, filters and the name box work'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilterChip, 'All 50'), findsOneWidget);

    await _showMore(tester);
    await _toTop(tester);
    expect(find.text('100 of 120 loaded'), findsOneWidget);

    await _showMore(tester);
    await _toTop(tester);
    expect(find.text('120 titles'), findsOneWidget);
    expect(find.textContaining('Counts, filters'), findsNothing);
    expect(find.text('Show more'), findsNothing);
  });

  testWidgets('builds only the rows in view for 200 titles', (tester) async {
    final all = [
      for (var index = 0; index < 200; index++)
        {
          ...records('series').first,
          'sonarrSeriesId': 100 + index,
          'title': 'T$index',
        },
    ];
    await _open(
      tester,
      server: _Library(series: all),
      size: const Size(400, 800),
    );
    for (var more = 0; more < 3; more++) {
      await _showMore(tester);
    }

    await _toTop(tester);
    expect(find.text('200 titles'), findsOneWidget);
    expect(find.byType(StateBadge).evaluate().length, lessThan(40));
  });

  testWidgets('keeps the sort and the state for next time', (tester) async {
    final cache = FakeCache();
    await _open(
      tester,
      server: _Library(series: _mixed()),
      cache: cache,
    );
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Most missing'));
    await _tap(tester, find.widgetWithText(FilterChip, 'Missing 1'));

    final saved = cache.documents['bazarr.browse.view.episode']!.value;
    expect(jsonDecode(saved), {'sort': 'missing', 'coverage': 'missing'});
    expect(cache.documents.keys, isNot(contains('bazarr.browse.view.movie')));

    await _open(
      tester,
      server: _Library(series: _mixed()),
      cache: cache,
    );
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Most missing'))
          .selected,
      isTrue,
    );
    expect(find.text('Complete'), findsNothing);
    expect(find.text('Missing 4'), findsOneWidget);
  });

  testWidgets('works when the saved view cannot be read', (tester) async {
    final cache = FakeCache()..documentFailure = Exception('disk');
    await _open(
      tester,
      server: _Library(series: _mixed()),
      cache: cache,
    );

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Most missing'));
    expect(find.text('Missing 4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the last list for when Bazarr is down', (tester) async {
    final cache = FakeCache();
    await _open(
      tester,
      server: _Library(series: _mixed()),
      cache: cache,
    );

    final saved = cache.documents['bazarr.browse.titles.episode']!.value;
    expect(saved, isNot(contains('redacted/')));
    expect(saved, isNot(contains('path')));

    final down = _Library(series: _mixed())
      ..down = failedAnswer(const Unreachable());
    await _open(tester, server: down, cache: cache);

    expect(find.text('Missing 4'), findsOneWidget);
    expect(find.text('No language profile'), findsNWidgets(2));
    expect(find.widgetWithText(FilterChip, 'All 4'), findsOneWidget);
    expect(find.textContaining('Refresh'), findsWidgets);
  });

  testWidgets('shows an error when Bazarr is down and nothing was kept', (
    tester,
  ) async {
    final down = _Library(series: _mixed())
      ..down = failedAnswer(const Unreachable());
    await _open(tester, server: down);

    expect(find.text('Complete'), findsNothing);
    expect(find.byType(FilterChip), findsNothing);
  });

  testWidgets('opens the series from its row', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, server: _Library(series: _mixed()));

    await _tap(tester, find.text('Missing 4'));

    expect(find.text('Browse'), findsNothing);
    semantics.dispose();
  });

  for (final (name, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('fits 320 dp at $scale x text in the $name theme', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await _open(
          tester,
          server: _Library(series: _mixed()),
          size: const Size(320, 640),
          textScale: scale,
          theme: theme,
        );

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });
    }
  }

  testWidgets('fits long names and every state at 320 dp and 300% text', (
    tester,
  ) async {
    final long = _mixed();
    for (final record in long) {
      record['title'] =
          'A very long title that goes on and on ${record['title']}';
    }
    await _open(
      tester,
      server: _Library(series: long),
      size: const Size(320, 3000),
      textScale: 3,
    );

    expectChipLabelsFit(['Most missing', 'Last aired', 'Name']);
    expectTextFits(find.byType(Text));
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows a profile-less movie as never searched', (tester) async {
    final movies = records('movies');
    movies.first['profileId'] = null;
    await _open(tester, server: _Library(movies: movies), series: false);

    expect(find.text('No language profile'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'No profile 1'), findsOneWidget);
  });

  testWidgets('names the profile of each row after one read of profiles', (
    tester,
  ) async {
    final movies = records('movies');
    movies.last['profileId'] = 2;
    final harness = await _open(
      tester,
      server: _Library(movies: movies),
      series: false,
    );

    expect(find.text('Language profile: redacted-1'), findsNWidgets(2));
    expect(find.text('Language profile: redacted-2'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(StateAccent),
        matching: find.byIcon(Icons.translate),
      ),
      findsNWidgets(3),
    );
    expect(
      harness.server.sent.where((r) => r == 'GET system/languages/profiles'),
      hasLength(1),
    );
  });

  testWidgets('says the profile in the spoken label of a row', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, server: _Library(series: _mixed()));

    expect(
      find.bySemanticsLabel(
        RegExp(r'^Complete: .*Language profile: redacted-1'),
      ),
      findsWidgets,
    );
    semantics.dispose();
  });

  testWidgets('names a profile by its number when names cannot be read', (
    tester,
  ) async {
    final server = _Library(movies: records('movies'))
      ..routes['GET system/languages/profiles'] = failedAnswer(
        const Unreachable(),
      );
    await _open(tester, server: server, series: false);

    expect(
      find.text('Language profile 1 (name could not be read)'),
      findsNWidgets(3),
    );
  });

  testWidgets('names no profile for a title with none, but says so', (
    tester,
  ) async {
    final movies = records('movies');
    movies.first['profileId'] = null;
    await _open(tester, server: _Library(movies: movies), series: false);

    expect(find.text('Language profile: redacted-1'), findsNWidgets(2));
    expect(
      find.text('Bazarr never searches a title with no language profile.'),
      findsOneWidget,
    );
  });

  testWidgets('says a title is not monitored where Bazarr says so', (
    tester,
  ) async {
    final movies = records('movies');
    movies.last['monitored'] = false;
    await _open(tester, server: _Library(movies: movies), series: false);

    expect(find.text('Not monitored'), findsOneWidget);
    expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
  });
}
