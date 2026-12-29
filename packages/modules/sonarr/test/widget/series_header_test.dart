import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../contract/support.dart';
import 'support.dart';

class _Browser extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <(String, PreferredLaunchMode)>[];
  var works = true;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add((url, options.mode));
    return works;
  }
}

_Browser _browser(WidgetTester tester) {
  final browser = _Browser();
  final before = UrlLauncherPlatform.instance;
  UrlLauncherPlatform.instance = browser;
  addTearDown(() => UrlLauncherPlatform.instance = before);
  return browser;
}

Screens _screens(void Function(Map<String, Object?> series) change) {
  final screens = Screens();
  change(byId(screens.server.series, 1));
  return screens;
}

Future<void> _open(WidgetTester tester, Screens screens) =>
    screens.open(tester, screens.harness.library.detailRoute(seriesRef(1)));

String _iso(Duration from) =>
    DateTime.now().add(from).toUtc().toIso8601String();

class _Pictures implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGMAAQAABQABDQottAAAAABJRU5ErkJggg==',
    ),
  );
}

void main() {
  for (final (name, artwork) in [
    ('with a backdrop', _Pictures() as ArtworkLoader?),
    ('without one', null),
  ]) {
    testWidgets('the search button is in the first 640 dp, $name', (
      tester,
    ) async {
      useScreenSize(tester, 360, 640);
      final screens = Screens(artwork: artwork);
      final statistics =
          byId(screens.server.series, 1)['statistics']! as Map<String, Object?>;
      statistics['episodeCount'] = 3;
      statistics['episodeFileCount'] = 0;
      screens.server.queue.clear();
      await _open(tester, screens);

      final button = tester.getRect(
        find.widgetWithText(FilledButton, 'Search automatically'),
      );
      expect(button.bottom, lessThanOrEqualTo(520));
    });
  }

  testWidgets('the status shows as a chip with an icon and its word', (
    tester,
  ) async {
    final screens = _screens((series) => series['status'] = 'continuing');
    await _open(tester, screens);

    expect(find.text('Continuing'), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);

    await tester.tap(find.text('Continuing'));
    await tester.pumpAndSettle();
    expect(find.text('More episodes are expected.'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('More episodes are expected.'), findsNothing);
  });

  for (final (word, status, meaning) in [
    ('Ended', 'ended', 'No more episodes are expected.'),
    ('Upcoming', 'upcoming', 'The series has not started airing yet.'),
    ('Deleted', 'deleted', 'The series was removed from the metadata source.'),
  ]) {
    testWidgets('a $status series says $word and what it means', (
      tester,
    ) async {
      final screens = _screens((series) => series['status'] = status);
      await _open(tester, screens);

      await tester.tap(find.text(word));
      await tester.pumpAndSettle();
      expect(find.text(meaning), findsOneWidget);
    });
  }

  testWidgets('the years follow the status', (tester) async {
    final ended = Screens();
    await _open(tester, ended);
    expect(find.textContaining('1962 - 1971'), findsOneWidget);

    final running = _screens((series) {
      series['status'] = 'continuing';
      series.remove('lastAired');
    });
    await _open(tester, running);
    expect(find.textContaining('1962 -'), findsOneWidget);
    expect(find.textContaining('1962 - 1971'), findsNothing);
  });

  testWidgets('network, runtime and certification sit in the header', (
    tester,
  ) async {
    final screens = _screens((series) {
      series['network'] = 'Channel Nine';
      series['runtime'] = 25;
      series['certification'] = 'TV-G';
    });
    await _open(tester, screens);

    expect(
      find.textContaining('1962 - 1971 · Channel Nine · 25 min · TV-G'),
      findsOneWidget,
    );
  });

  testWidgets('the size and file count, the airings with exact date on tap', (
    tester,
  ) async {
    useScreenSize(tester, 412, 1600);
    final screens = _screens((series) {
      series['nextAiring'] = _iso(const Duration(days: 3));
      series['previousAiring'] = _iso(const Duration(days: -2));
    });
    await _open(tester, screens);

    expect(find.textContaining('on disk · 3 episode files'), findsOneWidget);
    expect(find.text('Next airing: in 3 days'), findsOneWidget);
    expect(find.text('Previous airing: 2 days ago'), findsOneWidget);

    await tester.ensureVisible(find.text('Next airing: in 3 days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next airing: in 3 days'));
    await tester.pumpAndSettle();
    expect(find.text('Next airing: in 3 days'), findsNothing);
    final context = tester.element(find.byType(Scaffold).last);
    final exact = formatDay(
      context,
      DateTime.now().add(const Duration(days: 3)),
    );
    expect(find.text('Next airing: $exact'), findsOneWidget);
  });

  testWidgets('a series with no airing dates shows no airing lines', (
    tester,
  ) async {
    final screens = _screens((series) {
      series.remove('nextAiring');
      series.remove('previousAiring');
    });
    await _open(tester, screens);

    expect(find.textContaining('Next airing'), findsNothing);
    expect(find.textContaining('Previous airing'), findsNothing);
  });

  testWidgets('the links open in the browser, https only, no keys', (
    tester,
  ) async {
    final browser = _browser(tester);
    final screens = Screens();
    await _open(tester, screens);

    for (final name in [
      'TheTVDB',
      'IMDb',
      'TheMovieDB',
      'TVmaze',
      'Trakt',
      'MDBList',
    ]) {
      await scrollTo(tester, find.text(name));
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    expect(browser.opened.map((entry) => entry.$1), [
      'https://thetvdb.com/?tab=series&id=71471',
      'https://www.imdb.com/title/tt0055662/',
      'https://www.themoviedb.org/tv/1930',
      'https://www.tvmaze.com/shows/2139',
      'https://trakt.tv/search/tvdb/71471?id_type=show',
      'https://mdblist.com/?tvdbid=71471',
    ]);
    expect(
      browser.opened.map((entry) => entry.$2),
      everyElement(PreferredLaunchMode.externalApplication),
    );
    final text = browser.opened.map((entry) => entry.$1).join();
    expect(text, isNot(contains('apikey')));
    expect(text, isNot(contains('http://')));
    expect(
      screens.server.requests.where((r) => r.path.contains('tvdb')),
      isEmpty,
    );
  });

  testWidgets('a link that cannot open says so', (tester) async {
    final browser = _browser(tester)..works = false;
    final screens = Screens();
    await _open(tester, screens);

    await scrollTo(tester, find.text('TheTVDB'));
    await tester.tap(find.text('TheTVDB'));
    await tester.pumpAndSettle();

    expect(browser.opened, hasLength(1));
    expect(
      find.text(
        'The link could not be opened: '
        'https://thetvdb.com/?tab=series&id=71471',
      ),
      findsOneWidget,
    );
  });

  testWidgets('links the server has no id for are not offered', (tester) async {
    final screens = _screens((series) {
      series.remove('tmdbId');
      series.remove('imdbId');
      series.remove('tvMazeId');
      series.remove('tvdbId');
    });
    await _open(tester, screens);

    for (final name in [
      'TheTVDB',
      'IMDb',
      'TheMovieDB',
      'TVmaze',
      'Trakt',
      'MDBList',
    ]) {
      expect(find.text(name, skipOffstage: false), findsNothing);
    }
    expect(find.text('Links', skipOffstage: false), findsNothing);
  });

  testWidgets('a malformed IMDb id is never turned into a link', (
    tester,
  ) async {
    final screens = _screens((series) => series['imdbId'] = 'tt1/../x?k=1');
    await _open(tester, screens);
    await scrollTo(tester, find.text('TheTVDB'));

    expect(find.text('IMDb', skipOffstage: false), findsNothing);
    expect(find.text('TheTVDB', skipOffstage: false), findsOneWidget);
  });

  testWidgets('the alternate titles open in a sheet with season and source', (
    tester,
  ) async {
    final screens = _screens(
      (series) => series['alternateTitles'] = [
        {'title': 'Other Name', 'seasonNumber': -1},
        {
          'title': 'Season Name',
          'seasonNumber': 2,
          'sceneSeasonNumber': 3,
          'sceneOrigin': 'tvdb',
        },
      ],
    );
    await _open(tester, screens);

    await scrollTo(tester, find.text('Alternate titles (2)'));
    await tester.tap(find.text('Alternate titles (2)'));
    await tester.pumpAndSettle();

    expect(find.text('Other Name'), findsOneWidget);
    expect(find.text('All seasons'), findsOneWidget);
    expect(find.text('Season Name'), findsOneWidget);
    expect(
      find.text('Season 2 · Scene season 3 · Source: tvdb'),
      findsOneWidget,
    );
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Other Name'), findsNothing);
  });

  testWidgets('no alternate titles, no button', (tester) async {
    final screens = Screens();
    await _open(tester, screens);

    expect(find.textContaining('Alternate titles'), findsNothing);
  });

  testWidgets('a long plot expands with More and folds with Less', (
    tester,
  ) async {
    final plot = List.filled(60, 'word').join(' ');
    final screens = _screens((series) => series['overview'] = plot);
    tester.view.physicalSize = const Size(412, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _open(tester, screens);

    final text = find.text(plot);
    final folded = tester.getSize(text).height;
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(tester.getSize(text).height, greaterThan(folded));
    await tester.tap(find.text('Less'));
    await tester.pumpAndSettle();
    expect(tester.getSize(text).height, folded);
  });

  testWidgets('a short plot has no More button', (tester) async {
    final screens = _screens((series) => series['overview'] = 'Short.');
    await _open(tester, screens);

    expect(find.text('More'), findsNothing);
  });

  testWidgets('the path is shown, never edited', (tester) async {
    final screens = Screens();
    await _open(tester, screens);

    await showMoreDetails(tester);
    await scrollTo(tester, find.text('Path'));
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Original language'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    await showFewerDetails(tester);
    expect(find.text('Path'), findsNothing);
  });

  testWidgets('every control of the header is at least 48 dp', (tester) async {
    final screens = _screens((series) {
      series['nextAiring'] = _iso(const Duration(days: 3));
      series['alternateTitles'] = [
        {'title': 'Other Name', 'seasonNumber': -1},
      ];
      series['overview'] = List.filled(60, 'word').join(' ');
    });
    await _open(tester, screens);

    for (final finder in [
      find.text('Ended'),
      find.text('More'),
      find.text('Next airing: in 3 days'),
      find.text('Show more details'),
      find.text('TheTVDB'),
      find.text('Alternate titles (1)'),
    ]) {
      await scrollTo(tester, finder);
      final control = find
          .ancestor(
            of: finder,
            matching: find.byWidgetPredicate(
              (widget) => widget is InkWell || widget is ButtonStyleButton,
            ),
          )
          .first;
      final size = tester.getSize(control);
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
    }
  });

  for (final (scale, width) in [
    (largestTextScale, narrowWidth),
    (1.0, 412.0),
  ]) {
    for (final (theme, mode) in [
      (ArrTheme.light(), 'light'),
      (ArrTheme.dark(), 'dark'),
    ]) {
      testWidgets('the whole header is accessible at $scale x, $mode', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final screens = _screens((series) {
          series['status'] = 'continuing';
          series['network'] = 'A Network With A Rather Long Name';
          series['certification'] = 'TV-MA';
          series['nextAiring'] = _iso(const Duration(days: 3));
          series['previousAiring'] = _iso(const Duration(days: -4));
          series['alternateTitles'] = [
            {'title': 'Other Name', 'seasonNumber': 2},
          ];
          series['overview'] = List.filled(80, 'word').join(' ');
        })..theme = theme;
        useScreenSize(tester, width);
        await screens.open(
          tester,
          screens.harness.library.detailRoute(seriesRef(1)),
          textScale: scale,
        );

        await expectAccessibleThroughout(tester, bothThemes: false, pages: 80);
        await showMoreDetails(tester);
        await expectAccessibleThroughout(tester, bothThemes: false, pages: 80);
        semantics.dispose();
      });
    }
  }
}
