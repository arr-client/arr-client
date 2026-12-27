import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sonarr/sonarr_module.dart';
import 'package:sonarr/src/screens/series_detail.dart';
import 'package:sonarr/src/screens/sonarr_sources.dart';
import 'package:ui/testing/accessibility.dart';

import '../contract/support.dart';
import 'support.dart';

const _title = 'redacted-1';

ModuleRoute _route(Screens screens, ItemRef ref) =>
    screens.harness.library.detailRoute(ref);

ModuleRoute _season(int number) => ModuleRoute(
  instanceId: instanceId,
  path: 'sonarr/series/1/seasons/$number',
);

void _smallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

class _Pictures implements ArtworkLoader {
  var allowed = true;

  @override
  ImageProvider<Object>? image(MediaImage image) =>
      allowed ? const AssetImage('picture') : null;
}

void main() {
  for (final (name, ref, pictures) in [
    ('series', seriesRef(1), 2),
    ('episode', episodeRef(13), 2),
  ]) {
    testWidgets('the $name screen drops pictures no longer allowed', (
      tester,
    ) async {
      final loader = _Pictures();
      final screens = Screens(artwork: loader);
      await screens.open(tester, _route(screens, ref));
      expect(find.byType(Image), findsAtLeastNWidgets(pictures));

      loader.allowed = false;
      screens.artworkAllowed.value = false;
      await tester.pumpAndSettle();

      expect(find.byType(Image), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  test('series and episodes have detail routes of their own', () {
    final library = Screens().harness.library;

    expect(
      library.detailRoute(seriesRef(1)).location,
      '/instances/i1/sonarr/series/1',
    );
    expect(
      library.detailRoute(episodeRef(13)).location,
      '/instances/i1/sonarr/episodes/13',
    );
    expect(
      () => library.detailRoute(
        const ItemRef(
          instanceId: instanceId,
          kind: MediaKind.movie,
          remoteId: 1,
        ),
      ),
      throwsArgumentError,
    );
  });

  testWidgets('screens keep their state when the context is built anew', (
    tester,
  ) async {
    final screens = Screens();
    await screens.open(tester, _route(screens, seriesRef(1)));
    final given = screens.harness.context;
    final context = tester.element(find.byType(Scaffold).last);
    final renamed = InstanceContext(
      instance: given.instance,
      http: given.http,
      artwork: given.artwork,
      navigator: given.navigator,
      cache: given.cache,
      logger: given.logger,
    );

    final module = SonarrModule().routes().first;
    SonarrSources sources(InstanceContext instance) => (module.builder(
      context,
      instance,
      {'seriesId': '1'},
    ) as SeriesDetailScreen).sources;

    expect(sources(renamed), same(sources(given)));
  });

  testWidgets('a series builds the More like this slot only near its end', (
    tester,
  ) async {
    _smallPhone(tester);
    final screens = Screens();
    await screens.open(tester, _route(screens, seriesRef(1)), textScale: 3);

    expect(
      screens.slots.map((slot) => slot.name),
      isNot(contains(DetailSlotName.moreLikeThis)),
    );

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();

    expect(
      screens.slots.map((slot) => slot.name),
      contains(DetailSlotName.moreLikeThis),
    );
  });

  testWidgets('a series shows its facts, seasons, history and slots', (
    tester,
  ) async {
    final screens = Screens();
    await screens.open(tester, _route(screens, seriesRef(1)));

    expect(find.text(_title), findsNWidgets(2));
    expect(find.textContaining('1962 - 1971'), findsOneWidget);
    expect(find.text('Ended'), findsOneWidget);
    expect(find.text('Monitored'), findsOneWidget);
    expect(screens.slots.map((slot) => (slot.name, slot.item)).toSet(), {
      (DetailSlotName.downloadProgress, seriesRef(1)),
      (DetailSlotName.requestedInSeerr, seriesRef(1)),
      (DetailSlotName.castAndTrailer, seriesRef(1)),
      (DetailSlotName.subtitles, seriesRef(1)),
    });
    final names = screens.slots.map((slot) => slot.name).toList();
    final requested = names.indexOf(DetailSlotName.requestedInSeerr);
    final cast = names.indexOf(DetailSlotName.castAndTrailer);
    final subtitles = names.indexOf(DetailSlotName.subtitles);
    expect(requested, greaterThanOrEqualTo(0));
    expect(cast, greaterThan(requested));
    expect(subtitles, greaterThan(cast));
    expect(
      screens.slots
          .where((slot) => slot.name == DetailSlotName.castAndTrailer)
          .map((slot) => (slot.tmdbId, slot.title))
          .toSet(),
      {(1930, _title)},
    );
    expect(
      screens.slots
          .where((slot) => slot.name == DetailSlotName.requestedInSeerr)
          .map((slot) => slot.tmdbId)
          .toSet(),
      {1930},
    );

    await showMoreDetails(tester);
    await scrollTo(tester, find.text('Rating'));
    expect(find.text('7.3 · 12,680 votes'), findsOneWidget);
    await scrollTo(tester, find.text('Quality profile'));
    final profile = screens.server.qualityProfiles.singleWhere(
      (p) => p['id'] == 6,
    );
    expect(find.text(profile['name']! as String), findsOneWidget);

    await scrollTo(tester, find.text('3 of 36 episodes'));
    expect(find.text('Season 1'), findsOneWidget);
    await scrollTo(tester, find.text('Specials'));
    expect(
      tester.getTopLeft(find.text('Specials')).dy,
      greaterThan(
        tester.getTopLeft(find.text('Season 1', skipOffstage: false)).dy,
      ),
    );
    expect(find.text('12 episodes'), findsOneWidget);

    await scrollTo(tester, find.text('Show all history'));
    expect(find.textContaining('Download failed'), findsOneWidget);
    await tester.tap(find.text('Show all history'));
    expect(screens.navigator.histories, [seriesRef(1)]);
  });

  testWidgets('a season lists its episodes, which open', (tester) async {
    final screens = Screens();
    await screens.open(tester, _route(screens, seriesRef(1)));
    await scrollTo(tester, find.byTooltip('Actions for Season 1'));
    await tester.tap(find.byTooltip('Actions for Season 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Episodes'));
    await tester.pumpAndSettle();
    useScreenSize(tester, 412, 4000);
    await tester.pumpAndSettle();

    expect(find.text('1. redacted-58'), findsOneWidget);
    expect(find.textContaining('HDTV-720p'), findsWidgets);
    expect(
      find.byWidgetPredicate((w) => w is Tooltip && w.message == 'Missing'),
      findsWidgets,
    );
    expect(find.text('1. redacted-88'), findsNothing);
    expect(
      screens.server.requests.where((r) => r.path == 'api/v3/episode'),
      hasLength(1),
    );

    screens.slots.clear();
    await tester.tap(find.text('1. redacted-58'));
    await tester.pumpAndSettle();

    expect(find.text('Season 1, episode 1'), findsNWidgets(2));
    expect(find.text(_title), findsOneWidget);
    expect(find.text('HDTV-720p'), findsWidgets);
    expect(
      screens.slots
          .where((slot) => slot.name != DetailSlotName.moreLikeThis)
          .map((slot) => (slot.name, slot.item, slot.parent))
          .toSet(),
      {
        (DetailSlotName.downloadProgress, episodeRef(13), seriesRef(1)),
        (DetailSlotName.subtitles, episodeRef(13), seriesRef(1)),
      },
    );
    await scrollTo(tester, find.text('Quality'));
    expect(find.text('HDTV-720p'), findsOneWidget);
    expect(find.text('No file'), findsNothing);
  });

  for (final (name, item) in [
    ('a series', seriesRef(1)),
    ('an episode', episodeRef(13)),
  ]) {
    testWidgets('a refresh of $name by button or pull tells its slots', (
      tester,
    ) async {
      final screens = Screens();
      await screens.open(tester, _route(screens, item));
      expect(screens.refreshed, isEmpty);

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(screens.refreshed, [item]);

      await tester.fling(
        find.byType(Scrollable).last,
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();
      expect(screens.refreshed, [item, item]);
    });
  }

  group('numbering by series type', () {
    ModuleRoute anime(String path) =>
        ModuleRoute(instanceId: instanceId, path: 'sonarr/series/4/$path');

    testWidgets('an anime season shows the absolute numbers', (tester) async {
      useScreenSize(tester, 412, 4000);
      final screens = Screens();
      await screens.open(tester, anime('seasons/1'));

      expect(find.text('Season 1, episode 1 · absolute 2'), findsOneWidget);
      expect(find.text('Season 1, episode 2 · absolute 3'), findsOneWidget);
      expect(find.text('Season 1, episode 3 · absolute 7'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^\d+ Apr 1998$')), findsNWidgets(3));
    });

    testWidgets('an anime episode shows its absolute number', (tester) async {
      final screens = Screens();
      await screens.open(
        tester,
        screens.harness.library.detailRoute(episodeRef(794)),
      );

      expect(find.text('Season 1, episode 3 · absolute 7'), findsNWidgets(2));
    });

    testWidgets('a daily episode shows one date, the network\'s', (
      tester,
    ) async {
      final screens = Screens();
      final record = byId(screens.server.episodes[4]!, 789);
      record['series'] = {
        ...record['series']! as Map<String, Object?>,
        'seriesType': 'daily',
      };
      await screens.open(
        tester,
        screens.harness.library.detailRoute(episodeRef(789)),
      );

      expect(
        find.text('Friday, April 3, 1998 · Season 1, episode 1'),
        findsNWidgets(2),
      );
      expect(find.textContaining('Air date'), findsNothing);
    });

    testWidgets('a daily season shows the day each episode aired', (
      tester,
    ) async {
      final screens = Screens();
      byId(screens.server.series, 4)['seriesType'] = 'daily';
      await screens.open(tester, anime('seasons/1'));

      expect(
        find.text('Friday, April 3, 1998 · Season 1, episode 1'),
        findsOneWidget,
      );
      expect(find.textContaining('absolute'), findsNothing);
      expect(find.text('Friday, April 3, 1998'), findsNothing);
    });

    testWidgets('a standard season shows only season and episode', (
      tester,
    ) async {
      useScreenSize(tester, 412, 4000);
      final screens = Screens();
      await screens.open(tester, _season(1));

      expect(find.textContaining('absolute'), findsNothing);
      expect(find.textContaining('Season 1, episode'), findsNothing);
      expect(find.textContaining(RegExp(r'^2[5-7] Sep 1962$')), findsWidgets);
    });

    testWidgets('fits a small phone at twice the text size', (tester) async {
      _smallPhone(tester);
      final screens = Screens();
      await screens.open(tester, anime('seasons/1'), textScale: 2);

      await scrollTo(tester, find.textContaining('absolute 2'));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('absolute 2'), findsOneWidget);
    });
  });

  testWidgets('season 0 holds the specials', (tester) async {
    final screens = Screens();
    await screens.open(tester, _season(0));

    expect(find.text('Specials'), findsOneWidget);
    expect(find.text('1. redacted-54'), findsOneWidget);
    await tester.tap(find.text('1. redacted-54'));
    await tester.pumpAndSettle();

    expect(find.text('Special 1'), findsNWidgets(2));
    await scrollTo(tester, find.text('No file'));
  });

  testWidgets('an episode opened on its own links to its series', (
    tester,
  ) async {
    final screens = Screens();
    await screens.open(tester, _route(screens, episodeRef(13)));

    await scrollTo(tester, find.widgetWithText(ListTile, _title));
    await tester.tap(find.widgetWithText(ListTile, _title));
    await tester.pumpAndSettle();

    expect(find.textContaining('1962 - 1971'), findsOneWidget);
    expect(find.text('Ended'), findsOneWidget);
  });

  testWidgets('a season without episodes says so', (tester) async {
    final screens = Screens();
    await screens.open(tester, _season(40));

    expect(find.text('No episodes in this season'), findsOneWidget);
  });

  testWidgets('what was saved stays, with its age, while offline', (
    tester,
  ) async {
    final screens = Screens();
    await screens.open(tester, _route(screens, seriesRef(1)));
    await screens.back(tester);
    screens.server.goOffline();

    await screens.open(tester, _route(screens, seriesRef(1)));

    expect(find.textContaining('Saved data from'), findsOneWidget);
    expect(find.textContaining('did not answer'), findsWidgets);
    expect(find.text(_title), findsNWidgets(2));

    await screens.open(tester, _season(1));
    expect(find.text('1. redacted-58'), findsOneWidget);
    expect(find.textContaining('Saved data from'), findsOneWidget);

    screens.server.always = null;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Saved data from'), findsNothing);
  });

  testWidgets('offline, names the quality profile from what was saved', (
    tester,
  ) async {
    final screens = Screens();
    await screens.open(tester, _route(screens, seriesRef(1)));
    await screens.back(tester);
    screens.server.goOffline();

    await screens.open(tester, _route(screens, seriesRef(1)));

    await showMoreDetails(tester);
    await scrollTo(tester, find.text('Quality profile'));
    final profile = screens.server.qualityProfiles.singleWhere(
      (p) => p['id'] == 6,
    );
    expect(find.text(profile['name']! as String), findsOneWidget);
  });

  testWidgets('an episode found deleted leaves the season list below', (
    tester,
  ) async {
    final screens = Screens();
    await screens.open(tester, _season(1));
    screens.server.episodes[1]!.removeWhere((episode) => episode['id'] == 13);

    await tester.tap(find.text('1. redacted-58'));
    await tester.pumpAndSettle();

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
    await screens.back(tester);
    expect(find.text('1. redacted-58'), findsNothing);
    expect(find.byType(ListTile), findsWidgets);
  });

  testWidgets('a series found gone is gone on the screens below too', (
    tester,
  ) async {
    final screens = Screens();
    await screens.open(tester, _season(1));

    await screens.harness.cache.remove(MediaKind.series, 1);
    await tester.pumpAndSettle();

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
  });

  testWidgets('with nothing saved, a failure can be retried', (tester) async {
    final screens = Screens()..server.goOffline();
    await screens.open(tester, _route(screens, episodeRef(13)));

    expect(find.textContaining('did not answer'), findsOneWidget);
    screens.server.always = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('redacted-58'), findsOneWidget);
  });

  testWidgets('history that cannot be read can be asked for again', (
    tester,
  ) async {
    final screens = Screens();
    screens.server.overrides['history/series'] = FakeSonarr.body(
      '{}',
      status: 500,
    );
    await screens.open(tester, _route(screens, seriesRef(1)));

    await scrollTo(tester, find.text('Retry history'));
    expect(find.text('History could not be loaded.'), findsOneWidget);
    screens.server.overrides.clear();
    await tester.tap(find.text('Retry history'));
    await tester.pumpAndSettle();

    await scrollTo(tester, find.text('Show all history'));
  });

  testWidgets('a series deleted on the server is said to be gone', (
    tester,
  ) async {
    final screens = Screens();
    await screens.open(tester, _route(screens, seriesRef(1)));
    await screens.back(tester);
    screens.server.series.removeWhere((series) => series['id'] == 1);

    await screens.open(tester, _route(screens, seriesRef(1)));

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
    expect(await screens.harness.cache.entry(MediaKind.series, 1), isNull);
  });

  testWidgets('an address that names no item is said to be gone', (
    tester,
  ) async {
    final screens = Screens();
    await screens.open(
      tester,
      const ModuleRoute(instanceId: instanceId, path: 'sonarr/series/x'),
    );

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
    expect(screens.server.requests, isEmpty);
  });

  testWidgets('a long season builds only the episodes near the screen', (
    tester,
  ) async {
    final server = FakeSonarr();
    final pattern = jsonEncode(
      server.episodes[1]!.firstWhere((e) => e['id'] == 13),
    );
    server.episodes[1] = [
      for (var number = 1; number <= 800; number++)
        {
          ...jsonDecode(pattern) as Map<String, Object?>,
          'id': 1000 + number,
          'episodeNumber': number,
          'title': 'Part $number',
        },
    ];
    final screens = Screens(server: server);
    await screens.open(tester, _season(1));

    expect(find.text('1. Part 1'), findsOneWidget);
    expect(find.byType(ListTile).evaluate().length, lessThan(20));
    expect(find.text('800. Part 800', skipOffstage: false), findsNothing);
  });

  testWidgets('every screen fits a small phone at twice the text size', (
    tester,
  ) async {
    _smallPhone(tester);
    final handle = tester.ensureSemantics();
    final screens = Screens();

    for (final route in [
      _route(screens, seriesRef(1)),
      _season(1),
      _route(screens, episodeRef(13)),
    ]) {
      await screens.open(tester, route, textScale: 2);
      final scrollable = find.byType(Scrollable).last;
      for (var page = 0; page < 30; page++) {
        await tester.drag(scrollable, const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await screens.back(tester);
    }
    handle.dispose();
  });
}
