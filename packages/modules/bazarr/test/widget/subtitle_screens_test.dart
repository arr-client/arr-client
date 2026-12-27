import 'dart:async';

import 'package:bazarr/bazarr_module.dart';
import 'package:bazarr/src/screens/read_controllers.dart';
import 'package:bazarr/src/screens/subtitle_search_screen.dart';
import 'package:bazarr/src/subtitles_route.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

class _Server extends FakeBazarr {
  final held = <String, Completer<void>>{};

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final answer = await super.send(request);
    await held[asked(request)]?.future;
    return answer;
  }
}

const _main = '/instances/$instanceId/bazarr/subtitles';
const _movie = '$_main/movies/1';
const _movieSearch = '$_movie/search';

Future<Harness> _open(
  WidgetTester tester,
  String location, {
  FakeBazarr? server,
  Size size = const Size(400, 3000),
  double textScale = 1,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(latest, server);
  final module = BazarrModule();
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: '/services/:instanceId/status/tasks',
        builder: (context, state) =>
            Text('Tasks page of ${state.pathParameters['instanceId']}'),
      ),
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
  return harness;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

List<ServiceRequest> _writes(Harness harness) => [
  for (final request in harness.server.requests)
    if (request.method != HttpMethod.get) request,
];

Map<String, Object?> _file() =>
    (records('movies').first['subtitles']! as List<Object?>).first!
        as Map<String, Object?>;

String _titleOf(int movie) =>
    records('movies').singleWhere((r) => r['radarrId'] == movie)['title']!
        as String;

int _tab(WidgetTester tester) =>
    DefaultTabController.of(tester.element(find.byType(TabBar))).index;

void main() {
  testWidgets('opens the tab the link names, and Wanted without one', (
    tester,
  ) async {
    await _open(tester, '$_main?tab=history');
    expect(_tab(tester), 1);
    await _open(tester, '$_main?tab=browse');
    expect(_tab(tester), 3);
    await _open(tester, '$_main?tab=nonsense');
    expect(_tab(tester), 0);
    await _open(tester, _main);
    expect(_tab(tester), 0);
  });

  testWidgets('lists what is wanted and opens a title', (tester) async {
    final harness = await _open(tester, _main);
    final wanted = records('movies_wanted');

    for (final record in wanted) {
      expect(find.text(record['title']! as String), findsOneWidget);
    }
    expect(
      find.textContaining('Missing: fr, de (hearing impaired), es'),
      findsWidgets,
    );
    expect(harness.server.sent, ['GET movies/wanted']);

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Episodes'));
    expect(
      find.textContaining('Missing: '),
      findsNWidgets(records('episodes_wanted').length),
    );

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Movies'));
    await _tap(tester, find.text(_titleOf(1)));
    expect(find.text('Missing languages'), findsOneWidget);
    expect(find.text('Subtitle files'), findsOneWidget);
  });

  testWidgets('shows history, also an entry without a language', (
    tester,
  ) async {
    final server = FakeBazarr();
    final history = records('movies_history');
    history.first['language'] = {
      'name': null,
      'code2': null,
      'forced': null,
      'hi': null,
    };
    server.routes['GET movies/history'] = jsonAnswer({
      'data': history,
      'total': history.length,
    });
    await _open(tester, _main, server: server);

    await _tap(tester, find.text('History'));

    expect(find.byType(ListTile), findsNWidgets(history.length));
    expect(find.textContaining('Language: Unknown language'), findsOneWidget);
    expect(find.text('10:07 PM'), findsWidgets);
    expect(find.textContaining('Thursday, November 26, 2026'), findsOneWidget);
  });

  testWidgets('reads the next page when asked', (tester) async {
    final server = FakeBazarr();
    final wanted = records('movies_wanted');
    server.routes['GET movies/wanted'] = jsonAnswer({
      'data': [wanted.first],
      'total': 60,
    });
    final harness = await _open(tester, _main, server: server);
    server.routes['GET movies/wanted'] = jsonAnswer({
      'data': [wanted.last],
      'total': 60,
    });

    await _tap(tester, find.text('Show more'));

    expect(find.text(wanted.first['title']! as String), findsOneWidget);
    expect(find.text(wanted.last['title']! as String), findsOneWidget);
    expect(queryOf(harness.server.requests.last)['start'], '50');
    expect(find.text('Show more'), findsNothing);
  });

  testWidgets('browses to a series, its episodes and one of them', (
    tester,
  ) async {
    await _open(tester, _main);
    final series = records('series').first;
    final episode = records('episodes_series_1').first;

    await tester.ensureVisible(find.text('Browse'));
    await _tap(tester, find.text('Browse'));
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Series'));
    await _tap(tester, find.textContaining(series['title']! as String));
    expect(find.text('Season 1'), findsOneWidget);
    expect(find.byType(StateBadge), findsNWidgets(5));

    await _tap(tester, find.textContaining(episode['title']! as String));
    expect(find.text('Subtitle files'), findsOneWidget);
    expect(find.text(series['title']! as String), findsOneWidget);
  });

  testWidgets('says an automatic search was sent, not done', (tester) async {
    final harness = await _open(tester, _movie);

    await _tap(tester, find.text('Search and download').first);

    expect(_writes(harness), hasLength(1));
    expect(find.text('Search request sent to Home.'), findsOneWidget);
    expect(find.textContaining('check Tasks for the result'), findsOneWidget);
    expect(find.textContaining('done'), findsNothing);

    harness.server.requests.clear();
    await _tap(tester, find.widgetWithText(OutlinedButton, 'Refresh'));
    expect(
      harness.server.sent,
      unorderedEquals(['GET movies', 'GET movies/history']),
    );
    expect(find.textContaining('check Tasks for the result'), findsNothing);
  });

  testWidgets('offers Tasks only once the request was taken', (tester) async {
    final server = _Server();
    server.held['PATCH movies/subtitles'] = Completer();
    final harness = await _open(tester, _movie, server: server);

    await tester.tap(find.text('Search and download').first);
    await tester.pump();
    expect(find.text('Check Tasks'), findsNothing);

    server.held.remove('PATCH movies/subtitles')!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Check Tasks'), findsOneWidget);
    expect(_writes(harness), hasLength(1));

    harness.server.requests.clear();
    await _tap(tester, find.text('Check Tasks'));
    expect(find.text('Tasks page of $instanceId'), findsOneWidget);
    expect(harness.server.requests, isEmpty);
  });

  testWidgets('does not offer Tasks when the request got no answer', (
    tester,
  ) async {
    final server = _Server();
    server.routes['PATCH movies/subtitles'] = failedAnswer(
      const OutcomeUnknown(),
    );
    await _open(tester, _movie, server: server);

    await _tap(tester, find.text('Search and download').first);

    expect(find.text('Check Tasks'), findsNothing);
  });

  test('the Tasks shortcut is the path of the shared Tasks screen', () {
    expect(tasksLocation('abc'), '/services/abc/status/tasks');
  });

  testWidgets('says a request without an answer may still be running', (
    tester,
  ) async {
    final server = FakeBazarr();
    server.routes['PATCH movies/subtitles'] = failedAnswer(
      const OutcomeUnknown(),
    );
    final harness = await _open(tester, _movie, server: server);

    await _tap(tester, find.text('Search and download').first);

    expect(find.textContaining('may still be running'), findsNWidgets(2));
    expect(_writes(harness), hasLength(1));
  });

  testWidgets('sends one change of a title at a time, also after leaving', (
    tester,
  ) async {
    final server = _Server();
    server.held['PATCH movies/subtitles'] = Completer();
    final harness = await _open(tester, _main, server: server);
    await _tap(tester, find.text(_titleOf(1)));

    await tester.tap(find.text('Search and download').first);
    await tester.pump();
    await tester.pageBack();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(_titleOf(1)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    for (final button in tester.widgetList<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Delete subtitle'),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    )) {
      expect(button.onPressed, isNull);
    }
    expect(
      find.textContaining('You can leave this screen; the request carries on.'),
      findsOneWidget,
    );
    server.held.remove('PATCH movies/subtitles')!.complete();
    await tester.pumpAndSettle();
    expect(_writes(harness), hasLength(1));
  });

  for (final (name, answer, expected) in <(String, Object?, String)>[
    ('sent', null, 'Home took the request.'),
    (
      'with no answer',
      const OutcomeUnknown(),
      'No answer from Home in time. The request may still be running. It was not sent again. Refresh to see what changed.',
    ),
  ]) {
    testWidgets('shows the request as $name after leaving and returning', (
      tester,
    ) async {
      final server = _Server();
      server.held['PATCH movies/subtitles'] = Completer();
      if (answer case final ServiceFailure failure) {
        server.routes['PATCH movies/subtitles'] = failedAnswer(failure);
      }
      await _open(tester, _main, server: server);
      await _tap(tester, find.text(_titleOf(1)));
      await tester.tap(find.text('Search and download').first);
      await tester.pump();
      await tester.pageBack();
      await tester.pump(const Duration(seconds: 1));

      server.held.remove('PATCH movies/subtitles')!.complete();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text(_titleOf(1)));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.textContaining(expected),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('carries on'), findsNothing);
    });
  }

  testWidgets('says a delete is under way in plain words', (tester) async {
    final server = _Server();
    server.held['DELETE movies/subtitles'] = Completer();
    final harness = await _open(tester, _movie, server: server);

    await _tap(tester, find.text('Delete subtitle').first);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.bySubtype<FilledButton>(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Deleting from Home.'), findsOneWidget);
    expect(find.textContaining('minutes'), findsNothing);
    server.held.remove('DELETE movies/subtitles')!.complete();
    await tester.pumpAndSettle();
    expect(_writes(harness), hasLength(1));
  });

  testWidgets('deletes only the file confirmed, naming it', (tester) async {
    final harness = await _open(tester, _movie);
    final path = _file()['path']! as String;

    await _tap(tester, find.text('Delete subtitle').first);
    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.text(path)),
      findsOneWidget,
    );
    await _tap(tester, find.text('Cancel'));
    expect(_writes(harness), isEmpty);

    await _tap(tester, find.text('Delete subtitle').first);
    harness.server.requests.clear();
    await _tap(
      tester,
      find.descendant(of: dialog, matching: find.bySubtype<FilledButton>()),
    );

    expect(harness.server.sent, ['DELETE movies/subtitles', 'GET movies']);
    expect(formOf(harness.server.requests.first)['path'], path);
    expect(find.text('Subtitle file deleted from Home.'), findsOneWidget);
    expect(find.textContaining('Request sent'), findsNothing);
  });

  testWidgets('shows the end of a very long path', (tester) async {
    final server = FakeBazarr();
    final movies = records('movies');
    final path = '/${'folder/' * 100}the film.en.srt';
    ((movies.first['subtitles']! as List<Object?>).first!
            as Map<String, Object?>)['path'] =
        path;
    server.routes['GET movies'] = jsonAnswer({'data': movies, 'total': 3});
    await _open(tester, _movie, server: server);

    await _tap(tester, find.text('Delete subtitle').first);

    expect(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(path)),
      findsOneWidget,
    );
  });

  testWidgets('synchronizes after confirmation and says it was sent', (
    tester,
  ) async {
    final harness = await _open(tester, _movie);

    await _tap(tester, find.text('Synchronize').first);
    expect(_writes(harness), isEmpty);
    await _tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.bySubtype<FilledButton>(),
      ),
    );

    expect(formOf(_writes(harness).single)['path'], _file()['path']);
    expect(find.text('Synchronization requested from Home.'), findsOneWidget);
    expect(find.textContaining('check Tasks for the result'), findsOneWidget);
  });

  final looks = {
    'light': ArrTheme.light(),
    'dark': ArrTheme.dark(),
    'true black': ArrTheme.dark(trueBlack: true),
  };

  for (final MapEntry(key: look, value: theme) in looks.entries) {
    testWidgets('warns that a synchronization is in place and final: $look', (
      tester,
    ) async {
      final harness = await _open(
        tester,
        _movie,
        theme: theme,
        size: const Size(320, 3000),
        textScale: 2,
      );

      await _tap(tester, find.text('Synchronize').first);

      final dialog = find.byType(AlertDialog);
      expect(
        find.descendant(
          of: dialog,
          matching: find.textContaining('changed in place on the server'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: dialog,
          matching: find.textContaining(
            'No copy is kept and this cannot be undone',
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await _tap(tester, find.text('Cancel'));
      expect(_writes(harness), isEmpty);
    });

    testWidgets('asks before a download that may replace a file: $look', (
      tester,
    ) async {
      final harness = await _open(
        tester,
        _movieSearch,
        theme: theme,
        size: const Size(320, 3000),
        textScale: 2,
      );

      await _tap(tester, find.text('Download').last);

      final dialog = find.byType(AlertDialog);
      expect(
        find.descendant(
          of: dialog,
          matching: find.text('Download and replace this subtitle?'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: dialog,
          matching: find.textContaining('may replace it'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await _tap(tester, find.text('Cancel'));
      expect(_writes(harness), isEmpty);
      expect(find.text('Download requested'), findsNothing);
      expect(find.text('Download'), findsNWidgets(2));
    });
  }

  testWidgets('does not say a file exists when the list could not be read', (
    tester,
  ) async {
    final server = FakeBazarr();
    server.routes['GET movies'] = failedAnswer(const Unreachable());
    final harness = await _open(tester, _movieSearch, server: server);

    await _tap(tester, find.text('Download').first);

    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(
        of: dialog,
        matching: find.textContaining('Could not check whether Home already'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('may replace it'), findsNothing);
    await _tap(tester, find.text('Cancel'));
    expect(_writes(harness), isEmpty);
    await _tap(tester, find.text('Download').first);
    await _tap(
      tester,
      find.descendant(of: dialog, matching: find.bySubtype<FilledButton>()),
    );
    expect(_writes(harness), hasLength(1));
  });

  testWidgets('counts a stale list of files as unknown', (tester) async {
    final harness = await _open(tester, _movieSearch);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SubtitleSearchScreen)),
    );
    final screen = tester.widget<SubtitleSearchScreen>(
      find.byType(SubtitleSearchScreen),
    );
    harness.server.routes['GET movies'] = failedAnswer(const Unreachable());
    await container.read(titleProvider(screen.target).notifier).reload();
    await tester.pumpAndSettle();
    expect(
      container.read(titleProvider(screen.target)),
      isA<ViewData<SubtitleTitle>>().having((s) => s.staleness, 's', isNotNull),
    );

    await _tap(tester, find.text('Download').first);

    expect(
      find.textContaining('Could not check whether Home already'),
      findsOneWidget,
    );
  });

  for (final route in [_movie, _movieSearch]) {
    testWidgets('fits the dialogs and the cost note at 300% text: $route', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, route, size: const Size(320, 9000), textScale: 3);
      if (route == _movie) {
        await _tap(tester, find.text('Synchronize').first);
      } else {
        await _tap(tester, find.text('Download').last);
      }

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await _tap(tester, find.text('Cancel'));
      if (route == _movie) {
        expect(
          find.textContaining('searches only when you ask'),
          findsOneWidget,
        );
      }
      semantics.dispose();
    });
  }

  testWidgets('sends the download that may replace a file once confirmed', (
    tester,
  ) async {
    final harness = await _open(tester, _movieSearch);

    await _tap(tester, find.text('Download').last);
    await _tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.bySubtype<FilledButton>(),
      ),
    );

    expect(_writes(harness), hasLength(1));
    expect(
      formOf(_writes(harness).single)['subtitle'],
      records('providers_movies').last['subtitle'],
    );
    expect(find.text('Download request sent to Home.'), findsOneWidget);
  });

  testWidgets('downloads a language with no file without asking', (
    tester,
  ) async {
    final harness = await _open(tester, _movieSearch);

    await _tap(tester, find.text('Download').first);

    expect(find.byType(AlertDialog), findsNothing);
    expect(_writes(harness), hasLength(1));
  });

  testWidgets('does not take a forced file for the same language', (
    tester,
  ) async {
    final server = FakeBazarr();
    final movies = records('movies');
    ((movies.first['subtitles']! as List<Object?>).first!
            as Map<String, Object?>)['forced'] =
        true;
    server.routes['GET movies'] = jsonAnswer({'data': movies, 'total': 3});
    final harness = await _open(tester, _movieSearch, server: server);

    await _tap(tester, find.text('Download').last);

    expect(find.byType(AlertDialog), findsNothing);
    expect(_writes(harness), hasLength(1));
  });

  testWidgets('says on the title screen what a search costs', (tester) async {
    await _open(tester, _movie);

    expect(
      find.text(
        'Bazarr asks every provider it has. Some providers limit searches '
        'and downloads per day. The app searches only when you ask, once.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('does not repeat a synchronization with no answer', (
    tester,
  ) async {
    final server = FakeBazarr();
    server.routes['PATCH subtitles'] = failedAnswer(const OutcomeUnknown());
    final harness = await _open(tester, _movie, server: server);

    await _tap(tester, find.text('Synchronize').first);
    await _tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.bySubtype<FilledButton>(),
      ),
    );

    expect(_writes(harness), hasLength(1));
    expect(find.textContaining('It was not sent again'), findsNWidgets(2));
  });

  testWidgets('searches the providers and downloads once', (tester) async {
    final harness = await _open(tester, _movie);
    final candidates = records('providers_movies');

    await _tap(tester, find.text('Search providers'));

    expect(find.text('100%'), findsNWidgets(candidates.length));
    expect(find.text('Good match'), findsNWidgets(candidates.length));
    expect(
      find.text('Matches: hash, hearing impaired'),
      findsNWidgets(candidates.length),
    );
    expect(find.text('Language: fr'), findsOneWidget);

    await _tap(tester, find.text('Download').first);

    expect(
      formOf(_writes(harness).single)['subtitle'],
      candidates.first['subtitle'],
    );
    expect(find.text('Download request sent to Home.'), findsOneWidget);
    expect(find.text('Download requested'), findsOneWidget);
    expect(find.text('Download'), findsOneWidget);

    await _tap(tester, find.text('Back to subtitles'));
    expect(find.text('Subtitle files'), findsOneWidget);
    expect(find.textContaining('check Tasks for the result'), findsOneWidget);
  });

  testWidgets('lets a refused download be tried again', (tester) async {
    final server = FakeBazarr();
    server.routes['POST providers/movies'] = failedAnswer(
      const ServerError(statusCode: 500),
    );
    await _open(tester, _movieSearch, server: server);

    await _tap(tester, find.text('Download').first);

    expect(find.text('Download requested'), findsNothing);
    expect(find.text('Download'), findsNWidgets(2));
  });

  testWidgets('says that the providers offered nothing', (tester) async {
    final server = FakeBazarr();
    server.routes['GET providers/movies'] = jsonAnswer({'data': <Object?>[]});

    await _open(tester, _movieSearch, server: server);

    expect(
      find.text(
        'Nothing found. No provider offered a subtitle for this title.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('says a title the server does not know is gone', (tester) async {
    await _open(tester, '$_main/movies/999');

    expect(find.byType(ItemGoneView), findsOneWidget);
  });

  testWidgets('keeps what was read when a refresh fails', (tester) async {
    final harness = await _open(tester, _movie);
    harness.server.down = failedAnswer(const Unreachable());

    await _tap(tester, find.byTooltip('Refresh'));

    expect(find.byType(StaleNotice), findsOneWidget);
    expect(find.text('Subtitle files'), findsOneWidget);
  });

  test('detailRoute names the screen of each kind of title', () {
    final subtitles = Harness().subtitles;
    String of(SubtitleMedia media) => subtitles.detailRoute(media).location;

    expect(of(const SubtitleMedia.movie(1)), _movie);
    expect(of(const SubtitleMedia.series(1)), '$_main/series/1');
    expect(
      of(const SubtitleMedia.episode(seriesId: 1, episodeId: 2)),
      '$_main/series/1/episodes/2',
    );
  });

  for (final location in [_main, _movie, _movieSearch, '$_main/series/1']) {
    testWidgets('fits large text on a small phone: $location', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, location, size: const Size(320, 640), textScale: 2);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }

  testWidgets('shows the whole of each tab label at large text', (
    tester,
  ) async {
    await _open(tester, _main, size: const Size(320, 640), textScale: 2);

    for (final label in const ['Wanted', 'History', 'Blacklist', 'Browse']) {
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

  testWidgets('shows the whole of each media chip label at large text', (
    tester,
  ) async {
    await _open(tester, _main, size: const Size(320, 3000), textScale: 3);

    expectChipLabelsFit(['Movies', 'Episodes']);
  });
}
