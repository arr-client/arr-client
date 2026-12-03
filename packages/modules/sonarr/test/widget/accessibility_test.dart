// The module's screens at the largest text, on a narrow and a normal phone,
// in both themes (FR-075, SC-011), over the recorded 4.0.20.3014 server.
//
// What this cannot say: the order TalkBack reads in, and where its focus goes
// after a dialog closes. Those need a person with TalkBack.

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

/// Checks one screen of [screens], as shown, down to its end.
Future<void> _screen(WidgetTester tester) async {
  await scrollThrough(tester);
  await expectAccessible(tester);
}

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
          await expectAccessible(tester);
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
}
