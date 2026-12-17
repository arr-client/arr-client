import 'package:bazarr/bazarr_module.dart';
import 'package:bazarr/src/screens/subtitle_match.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _search = '/instances/$instanceId/bazarr/subtitles/movies/1/search';

const _longRelease =
    'An.Extremely.Long.Release.Name.Of.A.Film.2160p.UHD.BluRay.REMUX.HDR10.'
    'HEVC.TrueHD.7.1.Atmos-AVeryLongGroupNameThatKeepsGoing';

Map<String, Object?> _candidate(
  String provider,
  String language,
  Object? score,
  String token, {
  List<Object?> releases = const [],
  Object? uploader,
}) => {
  ...records('providers_movies').first,
  'provider': provider,
  'language': language,
  'score': score,
  'subtitle': token,
  'release_info': releases,
  'uploader': uploader,
};

List<Map<String, Object?>> _wire() => [
  _candidate(
    'provA',
    'ja',
    55,
    'tok-a',
    releases: ['Show.S01E01.WEB-DL.x264-AAA', 'Show.Alt.Name'],
    uploader: 'uploaderA',
  ),
  _candidate('provB', 'ko', 100, 'tok-b', releases: ['Show.BluRay-BBB']),
  _candidate('provC', 'pl', 70, 'tok-c'),
  _candidate('provD', 'nl', 180, 'tok-d', releases: ['Show.Out.Of.Scale']),
  _candidate('provE', 'sv', 80, 'tok-e', releases: [_longRelease]),
];

Future<FakeBazarr> _open(
  WidgetTester tester, {
  List<Map<String, Object?>>? candidates,
  Object? videoPath = '/media/films/The.Film.2020.1080p.WEB-DL.x264-GRP.mkv',
  double width = 400,
  double scale = 1,
  ThemeData? theme,
  String version = latest,
}) async {
  useScreenSize(tester, width, 4000);
  useTextScale(tester, scale);
  final server = FakeBazarr(version);
  final movies = fixture('movies', version);
  final first =
      (movies['data']! as List<Object?>).first! as Map<String, Object?>;
  if (videoPath == null) {
    first.remove('path');
  } else {
    first['path'] = videoPath;
  }
  server.routes['GET movies'] = jsonAnswer(movies);
  server.routes['GET providers/movies'] = jsonAnswer({
    'data': candidates ?? _wire(),
  });
  final harness = Harness(version, server);
  final module = BazarrModule();
  final router = GoRouter(
    initialLocation: _search,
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
      ),
    ),
  );
  await tester.pumpAndSettle();
  return server;
}

List<String> _shownOrder(WidgetTester tester) {
  final labels = [
    for (final provider in const ['A', 'B', 'C', 'D', 'E'])
      (provider, tester.getTopLeft(find.text('prov$provider')).dy),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (provider, _) in labels) provider];
}

List<ServiceRequest> _writes(FakeBazarr server) => [
  for (final request in server.requests)
    if (request.method != HttpMethod.get) request,
];

SemanticsNode _node(WidgetTester tester, String text) =>
    tester.getSemantics(find.text(text));

void main() {
  group('bands', () {
    test('names the edges as constants', () {
      expect(scoreScaleMin, 0);
      expect(scoreScaleMax, 100);
      expect(goodMatchMin, 80);
      expect(fairMatchMin, 60);
    });

    for (final (score, band) in <(double, MatchBand?)>[
      (100, MatchBand.good),
      (80, MatchBand.good),
      (79.5, MatchBand.good),
      (79.4, MatchBand.fair),
      (60, MatchBand.fair),
      (59.5, MatchBand.fair),
      (59.4, MatchBand.weak),
      (1, MatchBand.weak),
      (0, MatchBand.weak),
      (-0.1, null),
      (100.1, null),
      (180, null),
      (double.nan, null),
      (double.infinity, null),
      (double.negativeInfinity, null),
    ]) {
      test('a score of $score is $band', () {
        expect(matchBandOf(score), band);
        expect(matchPercent(score) == null, band == null);
      });
    }

    test('rounds the percentage the band is taken from', () {
      expect(matchPercent(79.6), 80);
      expect(matchPercent(100), 100);
    });
  });

  group('order', () {
    SubtitleCandidate of(String token, double score) => SubtitleCandidate(
      provider: 'p',
      language: const SubtitleLanguage(code: 'en'),
      score: score,
      originalFormat: 'False',
      token: token,
    );

    test('puts the highest first, ties in the server order, invalid last', () {
      final sorted = bestMatchFirst([
        of('a', 50),
        of('b', 180),
        of('c', 90),
        of('d', 50),
        of('e', 90),
        of('f', -3),
      ]);

      expect(sorted.map((c) => c.token), ['c', 'e', 'a', 'd', 'b', 'f']);
    });

    test('does not change the list it is given', () {
      final given = [of('a', 1), of('b', 2)];

      bestMatchFirst(given);

      expect(given.map((c) => c.token), ['a', 'b']);
    });
  });

  group('video name', () {
    test('is the end of the path', () {
      expect(videoFileName('/media/films/A.Film.mkv'), 'A.Film.mkv');
      expect(videoFileName(r'C:\films\A.Film.mkv'), 'A.Film.mkv');
      expect(videoFileName('/media/films/'), isNull);
      expect(videoFileName(r'C:\films\'), isNull);
      expect(videoFileName(null), isNull);
      expect(videoFileName('/'), isNull);
    });

    test('keeps the start and the extension of a very long name', () {
      final long = '${'A' * 300}.Middle.${'B' * 300}.2160p-GRP.mkv';

      final shown = videoFileName('/media/$long')!;

      expect(shown.runes.length, videoNameLongest);
      expect(shown, startsWith('AAAA'));
      expect(shown, endsWith('2160p-GRP.mkv'));
      expect(shown, contains('…'));
    });

    test('leaves a name at the limit whole', () {
      final name = '${'a' * (videoNameLongest - 4)}.mkv';

      expect(videoFileName('/m/$name'), name);
    });
  });

  group('screen', () {
    testWidgets('lists the best match first and returns to server order', (
      tester,
    ) async {
      await _open(tester);

      expect(_shownOrder(tester), ['B', 'E', 'C', 'A', 'D']);

      await tester.tap(find.text('Server order'));
      await tester.pumpAndSettle();
      expect(_shownOrder(tester), ['A', 'B', 'C', 'D', 'E']);

      await tester.tap(find.text('Best match first'));
      await tester.pumpAndSettle();
      expect(_shownOrder(tester), ['B', 'E', 'C', 'A', 'D']);
    });

    testWidgets('says each match in words, a percentage and an icon', (
      tester,
    ) async {
      await _open(tester);

      expect(find.text('Good match'), findsNWidgets(2));
      expect(find.text('Fair match'), findsOneWidget);
      expect(find.text('Weak match'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('80%'), findsOneWidget);
      expect(find.text('70%'), findsOneWidget);
      expect(find.text('55%'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
      expect(find.byIcon(Icons.warning_amber), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(
        find.text('Good: 80% and over. Fair: 60% to 79%. Weak: under 60%.'),
        findsOneWidget,
      );
    });

    testWidgets('shows the plain number and no band outside the scale', (
      tester,
    ) async {
      await _open(tester);

      expect(find.text('Score: 180'), findsOneWidget);
      final row = find.ancestor(
        of: find.text('provD'),
        matching: find.byType(MergeSemantics),
      );
      expect(
        find.descendant(of: row.first, matching: find.byType(StateChip)),
        findsNothing,
      );
    });

    testWidgets('shows the release, the further ones and the uploader', (
      tester,
    ) async {
      await _open(tester);

      expect(find.text('Release: Show.S01E01.WEB-DL.x264-AAA'), findsOneWidget);
      expect(find.text('Also: Show.Alt.Name'), findsOneWidget);
      expect(find.text('Uploaded by uploaderA'), findsOneWidget);
      expect(find.textContaining('Uploaded by'), findsOneWidget);
      expect(find.text('Release: Show.BluRay-BBB'), findsOneWidget);
    });

    testWidgets('lists a candidate with no release and no uploader', (
      tester,
    ) async {
      await _open(tester);

      final info = find.ancestor(
        of: find.text('provC'),
        matching: find.byType(MergeSemantics),
      );
      expect(
        find.descendant(
          of: info.first,
          matching: find.textContaining('Release:'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: info.first,
          matching: find.textContaining('Uploaded by'),
        ),
        findsNothing,
      );
      expect(find.text('Fair match'), findsOneWidget);
    });

    testWidgets('names the video by its file name', (tester) async {
      await _open(tester);

      expect(
        find.text('Your video: The.Film.2020.1080p.WEB-DL.x264-GRP.mkv'),
        findsOneWidget,
      );
      expect(find.textContaining('/media'), findsNothing);
    });

    testWidgets('names nothing when the path ends in a slash', (tester) async {
      await _open(tester, videoPath: '/media/films/');

      expect(find.textContaining('Your video'), findsNothing);
    });

    testWidgets('shows a few further releases and counts the rest', (
      tester,
    ) async {
      final releases = [for (var i = 0; i < 40; i++) 'Show.Release.$i-GRP'];
      await _open(
        tester,
        width: 320,
        scale: 3,
        candidates: [
          _candidate('provA', 'en', 90, 'tok-a', releases: releases),
        ],
      );

      expect(find.text('Release: Show.Release.0-GRP'), findsOneWidget);
      expect(find.textContaining('Also:'), findsNWidgets(alsoLinesShown));
      expect(find.text('Also: Show.Release.2-GRP'), findsOneWidget);
      expect(find.text('Also: Show.Release.3-GRP'), findsNothing);
      expect(find.text('Show 37 more releases'), findsOneWidget);

      await tester.ensureVisible(find.text('Show 37 more releases'));
      await tester.tap(find.text('Show 37 more releases'));
      await tester.pumpAndSettle();

      expect(find.text('Show 37 more releases'), findsNothing);
      expect(find.text('Show fewer releases'), findsOneWidget);
      expect(
        find.textContaining('Also:', skipOffstage: false),
        findsNWidgets(39),
      );
      expect(
        find.text('Also: Show.Release.39-GRP', skipOffstage: false),
        findsOneWidget,
      );

      await tester.drag(find.byType(ListView), const Offset(0, -20000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show fewer releases'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Also:', skipOffstage: false),
        findsNWidgets(alsoLinesShown),
      );
    });

    for (final scale in const [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('lays out 40 releases at 320 dp and $scale text', (
        tester,
      ) async {
        final releases = [for (var i = 0; i < 40; i++) 'Show.Release.$i-GRP'];
        await _open(
          tester,
          width: 320,
          scale: scale,
          candidates: [
            _candidate('provA', 'en', 90, 'tok-a', releases: releases),
          ],
        );

        expect(tester.takeException(), isNull);
        expect(find.textContaining('Also:'), findsNWidgets(alsoLinesShown));
        expect(find.textContaining('Show 37 more'), findsOneWidget);
        final size = tester.getSize(find.textContaining('Show 37 more'));
        expect(size.height, greaterThan(0));
      });
    }

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in const [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('lays out 40 long releases in $name at $scale text, '
            'closed and open', (tester) async {
          final releases = [for (var i = 0; i < 40; i++) 'R$i.${'x' * 600}'];
          await _open(
            tester,
            width: 320,
            scale: scale,
            theme: theme,
            candidates: [
              _candidate('provA', 'en', 90, 'tok-a', releases: releases),
            ],
          );

          expect(tester.takeException(), isNull);
          expect(find.textContaining('Also:'), findsNWidgets(alsoLinesShown));

          await tester.ensureVisible(find.text('Show 37 more releases'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Show 37 more releases'));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(
            find.text('Show fewer releases', skipOffstage: false),
            findsOneWidget,
          );
          expect(
            find.textContaining('Also:', skipOffstage: false),
            findsNWidgets(39),
          );
        });
      }
    }

    testWidgets('shows no button for a few releases', (tester) async {
      await _open(
        tester,
        candidates: [
          _candidate(
            'provA',
            'en',
            90,
            'tok-a',
            releases: ['a.one', 'b.two', 'c.three'],
          ),
        ],
      );

      expect(find.textContaining('Also:'), findsNWidgets(2));
      expect(find.textContaining('more release'), findsNothing);
    });

    testWidgets('names nothing when the server sent no path', (tester) async {
      await _open(tester, videoPath: null);

      expect(find.textContaining('Your video'), findsNothing);
      expect(find.text('Good match'), findsWidgets);
    });

    for (final version in versions) {
      testWidgets('reads the recorded answer of $version', (tester) async {
        await _open(
          tester,
          version: version,
          candidates: [
            for (final record in records('providers_movies', version)) record,
          ],
        );

        final wire = records('providers_movies', version);
        expect(find.text('Good match'), findsNWidgets(wire.length));
        expect(find.text('100%'), findsNWidgets(wire.length));
        for (final record in wire) {
          final release = (record['release_info']! as List<Object?>).first;
          expect(find.text('Release: $release'), findsWidgets);
        }
        expect(find.textContaining('Uploaded by'), findsNothing);
        expect(find.textContaining('Your video: The.Film'), findsOneWidget);
      });
    }

    testWidgets('downloads the candidate of the row that was pressed', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final server = await _open(tester);

      await tester.tap(find.bySemanticsLabel('Download pl from provC'));
      await tester.pumpAndSettle();

      final write = _writes(server).single;
      expect(asked(write), 'POST providers/movies');
      expect(formOf(write)['subtitle'], 'tok-c');
      expect(formOf(write)['provider'], 'provC');
      semantics.dispose();
    });

    testWidgets('downloads the right candidate after the order changes', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final server = await _open(tester);
      await tester.tap(find.text('Server order'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Download ko from provB'));
      await tester.pumpAndSettle();

      expect(formOf(_writes(server).single)['subtitle'], 'tok-b');
      semantics.dispose();
    });

    testWidgets('reads a row as one item that starts with the match', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _open(tester);

      final label = _node(tester, 'Release: Show.BluRay-BBB').label;

      final order = [
        'Good match',
        '100%',
        'provB',
        'Language: ko',
        'Release: Show.BluRay-BBB',
      ].map(label.indexOf).toList();
      expect(order, everyElement(greaterThanOrEqualTo(0)));
      expect(order, [...order]..sort());
      expect(label, isNot(contains('Download')));
      expect(find.bySemanticsLabel('Download ko from provB'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('keeps the whole long release in the spoken label', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, width: 320, scale: 3);

      expect(find.text('Release: $_longRelease'), findsOneWidget);
      expect(
        _node(tester, 'Release: $_longRelease').label,
        contains(_longRelease),
      );
      final text = tester.renderObject<RenderParagraph>(
        find.text('Release: $_longRelease'),
      );
      expect(text.didExceedMaxLines, isFalse);
      semantics.dispose();
    });

    testWidgets('has targets of 48 dp for the chips and the buttons', (
      tester,
    ) async {
      await _open(tester);

      for (final finder in [
        find.byType(ChoiceChip),
        find.widgetWithText(TextButton, 'Download'),
      ]) {
        for (final element in finder.evaluate()) {
          final size = tester.getSize(find.byWidget(element.widget));
          expect(size.height, greaterThanOrEqualTo(48));
        }
      }
    });
  });

  group('at 320 dp', () {
    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      testWidgets('300% text in $name wraps and passes', (tester) async {
        final semantics = tester.ensureSemantics();
        await _open(tester, theme: theme, width: 320, scale: 3);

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
        expect(find.text('Good match'), findsWidgets);
        await expectAccessibleThroughout(
          tester,
          scrollable: find
              .descendant(
                of: find.byType(ListView).hitTestable().first,
                matching: find.byType(Scrollable),
              )
              .first,
          bothThemes: false,
        );
        semantics.dispose();
      });
    }
  });
}
