import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

class _Asking implements ArtworkLoader {
  final asked = <MediaImage>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    return null;
  }
}

const _secretPath = '/mnt/secret-share/Shows/Doctor';

Screens _screens({
  ArtworkLoader? artwork,
  void Function(Map<String, Object?> series)? change,
}) {
  final screens = Screens(artwork: artwork);
  final series = byId(screens.server.series, 1)
    ..['title'] = 'Doctor Who'
    ..['year'] = 1963
    ..['tvdbId'] = 76107
    ..['tmdbId'] = null
    ..['path'] = _secretPath;
  change?.call(series);
  return screens;
}

Future<void> _open(WidgetTester tester, Screens screens, {double scale = 1}) =>
    screens.open(
      tester,
      screens.harness.library.detailRoute(seriesRef(1)),
      textScale: scale,
    );

void main() {
  testWidgets('Share sends the title, year, kind and the TheTVDB page', (
    tester,
  ) async {
    final screens = _screens();
    await _open(tester, screens);

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(screens.sharer.shared, [
      'Doctor Who (1963) - a show\nhttps://thetvdb.com/dataset/series/76107',
    ]);
    for (final secret in [_secretPath, 'secret-share', 'Home', 'http://']) {
      expect(screens.sharer.shared.single, isNot(contains(secret)));
    }
  });

  testWidgets('a TMDB id is the page that is shared when there is one', (
    tester,
  ) async {
    final screens = _screens(change: (series) => series['tmdbId'] = 57243);
    await _open(tester, screens);

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(screens.sharer.shared, [
      'Doctor Who (1963) - a show\nhttps://www.themoviedb.org/tv/57243',
    ]);
  });

  testWidgets('a series with no year and no public id shares its name alone', (
    tester,
  ) async {
    final screens = _screens(
      change: (series) => series
        ..remove('year')
        ..remove('firstAired')
        ..remove('tvdbId'),
    );
    await _open(tester, screens);

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(screens.sharer.shared, ['Doctor Who']);
  });

  testWidgets('the button is a labelled 48 dp target', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, _screens());

    final size = tester.getSize(find.byType(ShareTitleButton));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    expect(
      tester.getSemantics(find.byTooltip('Share title')).tooltip,
      'Share title',
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    for (final direction in TextDirection.values) {
      testWidgets('the app bar fits at 320 dp, text $scale, $direction', (
        tester,
      ) async {
        useScreenSize(tester, 320, 800);
        final screens = _screens()..direction = direction;
        await _open(tester, screens, scale: scale);

        final rect = tester.getRect(find.byType(ShareTitleButton));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
        expect(rect.height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('sharing asks for no picture, with artwork off', (tester) async {
    final asking = _Asking();
    final screens = _screens(artwork: asking);
    await _open(tester, screens);
    expect(asking.asked, isNotEmpty);
    final before = asking.asked.length;

    await tester.tap(find.byTooltip('Share title'));
    await tester.pumpAndSettle();

    expect(asking.asked.length, before);
    expect(screens.sharer.shared, hasLength(1));
  });

  testWidgets('a series deleted on the server has no Share button', (
    tester,
  ) async {
    final screens = _screens();
    await _open(tester, screens);
    expect(find.byTooltip('Share title'), findsOneWidget);
    await screens.back(tester);
    screens.server.series.removeWhere((record) => record['id'] == 1);

    await _open(tester, screens);

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Share title'), findsNothing);
  });

  testWidgets('a series found gone while it is shown loses its Share button', (
    tester,
  ) async {
    final screens = _screens();
    await _open(tester, screens);
    expect(find.byTooltip('Share title'), findsOneWidget);
    screens.server.series.removeWhere((record) => record['id'] == 1);

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Share title'), findsNothing);
  });
}
