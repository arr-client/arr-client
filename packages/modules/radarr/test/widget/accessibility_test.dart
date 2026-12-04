// The movie screen at the largest text, on a narrow and a normal phone, in
// both themes (FR-075, SC-011), over the recorded 7.0.3.10918 server.
//
// The module has one screen of its own, the movie, with its menu. The lists
// (library, queue, history, wanted, calendar) are the app's, and are checked
// there. What this cannot say: the order TalkBack reads in, and where its focus
// goes after a menu closes. Those need a person with TalkBack.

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

/// Movie 1 of the recordings, with the values sanitizing took away.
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

FakeRadarr _server([String? title]) => FakeRadarr()
  ..answers['api/v3/movie/1'] = jsonAnswer(_movie(title))
  ..answers['api/v3/credit'] = jsonAnswer(_credits);

/// Checks the screen in front at every scroll position. The themes are looped
/// by the tests, which give the app one theme each.
Future<void> _screen(WidgetTester tester) =>
    expectAccessibleThroughout(tester, bothThemes: false);

void main() {
  Future<Harness> show(
    WidgetTester tester, {
    required double width,
    required double scale,
    required ThemeData theme,
    Harness? harness,
  }) async {
    useScreenSize(tester, width);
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
    final screen = RadarrModule().routes().single;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          theme: theme,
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
    await show(tester, width: 412, scale: 1, theme: ArrTheme.light());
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

  for (final (theme, mode) in [
    (ArrTheme.light(), 'light'),
    (ArrTheme.dark(), 'dark'),
  ]) {
    for (final (width, scale) in [
      (narrowWidth, largestTextScale),
      (412.0, 1.0),
    ]) {
      group('at $scale x text on $width dp, $mode', () {
        testWidgets('the movie screen', (tester) async {
          final semantics = tester.ensureSemantics();
          await show(tester, width: width, scale: scale, theme: theme);
          expect(find.text('Retry'), findsNothing);
          await _screen(tester);
          semantics.dispose();
        });

        testWidgets('the menu of a movie', (tester) async {
          final semantics = tester.ensureSemantics();
          await show(tester, width: width, scale: scale, theme: theme);
          await tester.tap(find.byTooltip('More actions'));
          await tester.pumpAndSettle();
          expect(find.text('Edit movie'), findsOneWidget);
          await expectAccessible(tester, bothThemes: false);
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
            theme: theme,
            harness: Harness(server),
          );
          await _screen(tester);
          semantics.dispose();
        });

        testWidgets('saved data while offline', (tester) async {
          final semantics = tester.ensureSemantics();
          final harness = Harness(_server());
          await show(
            tester,
            width: width,
            scale: scale,
            theme: theme,
            harness: harness,
          );
          harness.server.down = failedAnswer(const Unreachable());
          await show(
            tester,
            width: width,
            scale: scale,
            theme: theme,
            harness: harness,
          );
          expect(find.textContaining('Saved data from'), findsOneWidget);
          await _screen(tester);
          semantics.dispose();
        });

        testWidgets('a failure with nothing saved', (tester) async {
          final semantics = tester.ensureSemantics();
          final harness = Harness(_server());
          harness.server.down = failedAnswer(const Unreachable());
          await show(
            tester,
            width: width,
            scale: scale,
            theme: theme,
            harness: harness,
          );
          expect(find.text('Retry'), findsOneWidget);
          await _screen(tester);
          semantics.dispose();
        });
      });
    }

    group('long titles at 200% on 320 dp, $mode', () {
      for (final (name, title) in _longTitles) {
        testWidgets(name, (tester) async {
          final semantics = tester.ensureSemantics();
          await show(
            tester,
            width: narrowWidth,
            scale: largestTextScale,
            theme: theme,
            harness: Harness(_server(title)),
          );
          await _screen(tester);
          semantics.dispose();
        });
      }
    });
  }
}

/// Titles a screen has to hold: a long one of 90 characters with spaces, a
/// long word, and Japanese, Arabic (right to left) and Cyrillic.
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
