// The module's screens at the largest text, on a narrow and a normal phone,
// in both themes (FR-075, SC-011), over the recorded 4.0.20.3014 server.
//
// What this cannot say: the order TalkBack reads in, and where its focus goes
// after a dialog closes. Those need a person with TalkBack.

import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _season1 = ModuleRoute(
  instanceId: instanceId,
  path: 'sonarr/series/1/seasons/1',
);
const _specials = ModuleRoute(
  instanceId: instanceId,
  path: 'sonarr/series/1/seasons/0',
);

/// Checks the screen in front at every scroll position. The themes are looped
/// by the tests, which give the app one theme each.
Future<void> _screen(WidgetTester tester, {int pages = 80}) =>
    expectAccessibleThroughout(tester, bothThemes: false, pages: pages);

void main() {
  for (final (width, scale) in [
    (narrowWidth, largestTextScale),
    (412.0, 1.0),
  ]) {
    for (final (theme, mode) in [
      (ArrTheme.light(), 'light'),
      (ArrTheme.dark(), 'dark'),
    ]) {
      group('at $scale x text on $width dp, $mode', () {
        late Screens screens;

        setUp(() => screens = Screens()..theme = theme);

        /// A test with semantics, which are let go of at its end.
        void check(String name, Future<void> Function(WidgetTester) body) =>
            testWidgets(name, (tester) async {
              final semantics = tester.ensureSemantics();
              try {
                await body(tester);
              } finally {
                semantics.dispose();
              }
            });

        Future<void> show(
          WidgetTester tester,
          ModuleRoute route, {
          Screens? on,
        }) async {
          useScreenSize(tester, width);
          await (on ?? screens).open(tester, route, textScale: scale);
        }

        check('the series screen', (tester) async {
          await show(tester, screens.harness.library.detailRoute(seriesRef(1)));
          await _screen(tester);
        });

        check('a season, and the specials', (tester) async {
          await show(tester, _season1);
          await _screen(tester);
          await screens.back(tester);
          await screens.open(tester, _specials, textScale: scale);
          await _screen(tester);
        });

        check('an episode with a file, and one without', (tester) async {
          await show(
            tester,
            screens.harness.library.detailRoute(episodeRef(13)),
          );
          await _screen(tester);
          await screens.back(tester);
          await screens.open(
            tester,
            screens.harness.library.detailRoute(episodeRef(1)),
            textScale: scale,
          );
          await _screen(tester);
        });

        check('the menu of a series', (tester) async {
          await show(tester, screens.harness.library.detailRoute(seriesRef(1)));
          await tester.tap(find.byTooltip('More actions'));
          await tester.pumpAndSettle();
          expect(find.text('Edit series'), findsOneWidget);
          await expectAccessible(tester, bothThemes: false);
        });

        check('saved data while offline', (tester) async {
          await show(tester, screens.harness.library.detailRoute(seriesRef(1)));
          await screens.back(tester);
          screens.server.goOffline();

          await screens.open(
            tester,
            screens.harness.library.detailRoute(seriesRef(1)),
            textScale: scale,
          );
          expect(find.textContaining('Saved data from'), findsOneWidget);
          await _screen(tester);
        });

        check('a failure with nothing saved, and an item gone', (tester) async {
          final offline = Screens(server: FakeSonarr())
            ..theme = theme
            ..server.goOffline();
          await show(
            tester,
            offline.harness.library.detailRoute(episodeRef(13)),
            on: offline,
          );
          expect(find.text('Retry'), findsOneWidget);
          await _screen(tester);

          final gone = Screens()..theme = theme;
          await gone.open(tester, _season1, textScale: scale);
          await gone.harness.cache.remove(MediaKind.series, 1);
          await tester.pumpAndSettle();
          expect(
            find.text('This item no longer exists on the server.'),
            findsOneWidget,
          );
          await _screen(tester);
        });
      });
    }
  }

  for (final (theme, mode) in [
    (ArrTheme.light(), 'light'),
    (ArrTheme.dark(), 'dark'),
  ]) {
    group('long titles at 200% on 320 dp, $mode', () {
      for (final (name, title) in _longTitles) {
        testWidgets(name, (tester) async {
          final semantics = tester.ensureSemantics();
          useScreenSize(tester, narrowWidth);
          final server = FakeSonarr();
          server.series.first['title'] = title;
          server.series.first['sortTitle'] = title.toLowerCase();
          for (final episode in server.episodes[1]!) {
            episode['title'] = title;
          }
          final screens = Screens(server: server)..theme = theme;

          for (final route in [
            screens.harness.library.detailRoute(seriesRef(1)),
            _season1,
            screens.harness.library.detailRoute(episodeRef(13)),
          ]) {
            await screens.open(tester, route, textScale: largestTextScale);
            await _screen(tester);
            await screens.back(tester);
          }
          semantics.dispose();
        });
      }
    });

    group('Sonarr 5.0.0.3041 at 200% on 320 dp, $mode', () {
      testWidgets('series of every type and state, a season, episodes', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        useScreenSize(tester, narrowWidth);
        final screens = Screens(server: _sonarr5())..theme = theme;
        final library = screens.harness.library;

        // The anime, and the standard one with a file (partly downloaded).
        for (final (series, title) in [
          (1, 'redacted-265'),
          (5, 'redacted-4'),
        ]) {
          await screens.open(
            tester,
            library.detailRoute(seriesRef(series)),
            textScale: largestTextScale,
          );
          // It is the recorded 5.0 series that is shown.
          expect(find.text(title, skipOffstage: false), findsWidgets);
          if (series == 1) {
            await scrollTo(tester, find.text('Anime'));
            expect(find.text('Anime'), findsOneWidget);
          }
          await _screen(tester);
          await screens.back(tester);
          await screens.open(
            tester,
            ModuleRoute(
              instanceId: instanceId,
              path: 'sonarr/series/$series/seasons/1',
            ),
            textScale: largestTextScale,
          );
          // An anime's episodes have a line more, their absolute number.
          await _screen(tester, pages: 100);
          await screens.back(tester);
        }
        // An episode with a file, one without, and one of the anime.
        for (final episode in [4842, 4843, 1]) {
          await screens.open(
            tester,
            library.detailRoute(episodeRef(episode)),
            textScale: largestTextScale,
          );
          await _screen(tester);
          await screens.back(tester);
        }
        semantics.dispose();
      });
    });
  }
}

/// Titles a screen has to hold: a long one of 90 characters with spaces, a
/// long word, and Japanese, Arabic (right to left) and Cyrillic.
const _longTitles = [
  (
    'ninety characters',
    'The Extraordinarily Long and Winding Chronicles of a Series Whose '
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
  (
    'Cyrillic',
    'Очень длинное название сериала, которое никак не заканчивается',
  ),
];

Object? _fixture5(String name) =>
    jsonDecode(File('test/fixtures/5.0.0.3041/$name.json').readAsStringSync());

List<Map<String, Object?>> _list5(String name) =>
    (_fixture5(name)! as List<Object?>).cast<Map<String, Object?>>();

/// The recorded server over what Sonarr 5.0.0.3041 answered: five series (an
/// anime, a daily show, three standard ones, one with a file), their episodes
/// and files.
FakeSonarr _sonarr5() {
  final server = FakeSonarr();
  server.series
    ..clear()
    ..addAll(_list5('series'));
  server.episodes
    ..clear()
    ..[1] = _list5('episode_1')
    ..[5] = _list5('episode_5');
  server.episodeFiles
    ..clear()
    ..[5] = _list5('episodefile_5');
  server.qualityProfiles
    ..clear()
    ..addAll(_list5('qualityprofile'));
  server.rootFolders
    ..clear()
    ..addAll(_list5('rootfolder'));
  server.tags
    ..clear()
    ..addAll(_list5('tag'));
  server.history
    ..clear()
    ..addAll(_list5('history_series'));
  return server;
}
