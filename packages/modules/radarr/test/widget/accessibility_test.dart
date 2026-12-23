import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/library_support.dart';

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

Map<String, Object?> _movie([String? title]) => {
  ...fixture('movie_1')! as Map<String, Object?>,
  'title': title ?? 'The Long Voyage Home and Other Stories',
  'overview': 'A crew far from port.',
  'studio': 'Harbour Pictures',
  'path': '/media/movies/voyage',
  'genres': ['Drama', 'Adventure'],
  'certification': 'PG-13',
  'runtime': 136,
  'inCinemas': '2008-04-10T00:00:00Z',
  'digitalRelease': '2008-07-01T00:00:00Z',
  'physicalRelease': null,
  'qualityProfileId': 4,
};

const _credits = [
  {'personName': 'Ada Actor', 'type': 'cast', 'character': 'The Captain'},
  {'personName': 'Dee Director', 'type': 'crew', 'job': 'Director'},
  {'personName': 'Nat Nameless', 'type': 'crew'},
];

Map<String, Object?> _richFile() => {
  ...records(fixture('moviefile')).singleWhere((file) => file['movieId'] == 1),
  'releaseGroup': 'SomeVeryLongReleaseGroupNameThatKeepsGoing',
  'sceneName': 'The.Long.Voyage.Home.And.Other.Stories.2008.1080p.BluRay-GRP',
  'customFormats': [
    {'id': 1, 'name': 'Remux Tier'},
    {'id': 2, 'name': 'HDR10 Plus Dolby Vision Profile Eight'},
  ],
  'customFormatScore': 175,
  'qualityCutoffNotMet': true,
};

FakeRadarr _server([String? title]) => FakeRadarr()
  ..answers['api/v3/movie/1'] = jsonAnswer(_movie(title))
  ..answers['api/v3/moviefile'] = jsonAnswer([_richFile()])
  ..answers['api/v3/qualitydefinition'] = jsonAnswer(
    fixture('qualitydefinition'),
  )
  ..answers['api/v3/language'] = jsonAnswer(fixture('language'))
  ..answers['api/v3/credit'] = jsonAnswer(_credits)
  ..answers['api/v3/extrafile'] = jsonAnswer(<Object>[]);

Future<void> _reach(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await tester.pumpAndSettle();
}

Future<void> _screen(WidgetTester tester) =>
    expectAccessibleThroughout(tester, pages: 60);

void main() {
  Future<Harness> show(
    WidgetTester tester, {
    required double width,
    required double scale,
    Harness? harness,
  }) async {
    useScreenSize(tester, width, 680);
    final used = harness ?? Harness(_server());
    final context = used.context;
    final instance = InstanceContext(
      instance: context.instance,
      http: context.http,
      artwork: _NoArtwork(),
      navigator: context.navigator,
      cache: context.cache,
      logger: context.logger,
    );
    final screen = RadarrModule().routes().first;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(),
          localizationsDelegates: const [
            RadarrLocalizations.delegate,
            ...uiLocalizationsDelegates,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Builder(
            builder: (context) =>
                screen.builder(context, instance, {'movieId': '1'}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return used;
  }

  testWidgets('the poster placeholder is declared decoration', (tester) async {
    await show(tester, width: 412, scale: 1);
    final icon = find.byIcon(Icons.movie_outlined);
    expect(icon, findsOneWidget);
    expect(
      find.ancestor(
        of: icon,
        matching: find.byWidgetPredicate(
          (widget) => widget is ExcludeSemantics && widget.excluding,
        ),
      ),
      findsOneWidget,
    );
  });

  for (final (width, scale) in [
    (narrowWidth, largestTextScale),
    (412.0, 1.0),
  ]) {
    group('at $scale x text on $width dp', () {
      testWidgets('the movie screen', (tester) async {
        final semantics = tester.ensureSemantics();
        await show(tester, width: width, scale: scale);
        expect(find.text('Retry'), findsNothing);
        await _screen(tester);
        semantics.dispose();
      });

      testWidgets('the menu of a movie', (tester) async {
        final semantics = tester.ensureSemantics();
        await show(tester, width: width, scale: scale);
        await tester.tap(find.byTooltip('More actions'));
        await tester.pumpAndSettle();
        expect(find.text('Edit movie'), findsOneWidget);
        await expectAccessible(tester);
        semantics.dispose();
      });

      testWidgets('the file card below the cutoff, with its details', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await show(tester, width: width, scale: scale);
        await _reach(tester, find.text('Below cutoff, an upgrade is wanted'));
        expect(find.text('Below cutoff, an upgrade is wanted'), findsOneWidget);
        await _reach(
          tester,
          find.text('Remux Tier, HDR10 Plus Dolby Vision Profile Eight'),
        );
        expect(
          find.text('Remux Tier, HDR10 Plus Dolby Vision Profile Eight'),
          findsOneWidget,
        );
        await _screen(tester);
        semantics.dispose();
      });

      testWidgets('the form that changes the file', (tester) async {
        final semantics = tester.ensureSemantics();
        await show(tester, width: width, scale: scale);
        final change = find.text('Change quality, language or release group');
        await _reach(tester, change);
        await tester.tap(change);
        await tester.pumpAndSettle();
        expect(find.text('Review changes'), findsOneWidget);
        await tester.tap(find.byType(SwitchListTile));
        await tester.pumpAndSettle();
        expect(find.text('Choose at least one language'), findsOneWidget);
        await expectAccessibleThroughout(
          tester,
          scrollable: find
              .descendant(
                of: find.byType(ListView).last,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        semantics.dispose();
      });

      testWidgets('the confirmation of a change to the file', (tester) async {
        final semantics = tester.ensureSemantics();
        await show(tester, width: width, scale: scale);
        final change = find.text('Change quality, language or release group');
        await _reach(tester, change);
        await tester.tap(change);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'NEWGRP');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Review changes'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        await expectAccessible(tester);
        semantics.dispose();
      });

      testWidgets('a movie without a file', (tester) async {
        final semantics = tester.ensureSemantics();
        final server = _server()
          ..answers['api/v3/moviefile'] = jsonAnswer(<Object>[]);
        await show(
          tester,
          width: width,
          scale: scale,
          harness: Harness(server),
        );
        await _screen(tester);
        semantics.dispose();
      });

      testWidgets('saved data while offline', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = Harness(_server());
        await show(tester, width: width, scale: scale, harness: harness);
        harness.server.down = failedAnswer(const Unreachable());
        await show(tester, width: width, scale: scale, harness: harness);
        expect(find.textContaining('Saved data from'), findsOneWidget);
        await _screen(tester);
        semantics.dispose();
      });

      testWidgets('a failure with nothing saved', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = Harness(_server());
        harness.server.down = failedAnswer(const Unreachable());
        await show(tester, width: width, scale: scale, harness: harness);
        expect(find.text('Retry'), findsOneWidget);
        await _screen(tester);
        semantics.dispose();
      });
    });
  }

  group('long titles at 200% on 320 dp', () {
    for (final (name, title) in _longTitles) {
      testWidgets(name, (tester) async {
        final semantics = tester.ensureSemantics();
        await show(
          tester,
          width: narrowWidth,
          scale: largestTextScale,
          harness: Harness(_server(title)),
        );
        await _screen(tester);
        semantics.dispose();
      });
    }
  });
}

const _longTitles = [
  (
    'ninety characters',
    'The Extraordinarily Long and Winding Chronicles of a Movie Whose '
        'Title Never Ends',
  ),
  (
    'one long word',
    'Supercalifragilisticexpialidocious'
        'Supercalifragilistic',
  ),
  ('Japanese', '進撃の巨人 ファイナルシーズン 完結編 前編 長いタイトルの例として使うための非常に長い日本語のタイトル'),
  (
    'Arabic',
    'مسلسل طويل جدا عنوانه يستمر ولا ينتهي أبدا في الحلقة الأخيرة من الموسم الأول',
  ),
  ('Cyrillic', 'Очень длинное название фильма, которое никак не заканчивается'),
];
