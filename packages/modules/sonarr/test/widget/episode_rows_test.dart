import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sonarr/src/screens/episode_row.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/manage_support.dart';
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

class _Columns implements EpisodeColumnsScope {
  _Columns(this.saved);

  Set<EpisodeColumn> saved;

  @override
  Future<Set<EpisodeColumn>> read() async => saved;

  @override
  Future<void> save(Set<EpisodeColumn> columns) async => saved = columns;
}

Map<String, Object?> _episode(ManageServer server, int id) =>
    byId(server.episodes[1]!, id);

void _mixedStatuses(ManageServer server) {
  server.queue.clear();
  _episode(server, 15)['airDateUtc'] = null;
  _episode(server, 16)['grabbed'] = true;
  _episode(server, 18)['monitored'] = false;
  _episode(server, 19)['airDateUtc'] = DateTime.now()
      .toUtc()
      .add(const Duration(days: 40))
      .toIso8601String();
}

Future<void> _open(
  WidgetTester tester,
  Screens screens, {
  ModuleRoute route = _season1,
  double width = 412,
  double textScale = 1,
}) async {
  useScreenSize(tester, width, 6000);
  await screens.open(tester, route, textScale: textScale);
}

class _SlowServer extends ManageServer {
  Completer<void>? gate;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final answer = await super.send(request);
    if (request.method != HttpMethod.get) await gate?.future;
    return answer;
  }
}

void main() {
  late ManageServer server;
  late Screens screens;

  setUp(() {
    server = ManageServer();
    screens = Screens(server: server);
  });

  group('the status of a row', () {
    testWidgets('says each state with its icon and its word', (tester) async {
      _mixedStatuses(server);

      await _open(tester, screens);

      expect(find.text('Downloaded as HDTV-720p'), findsNothing);
      expect(find.text('HDTV-720p'), findsWidgets);
      expect(find.text('To be announced'), findsOneWidget);
      expect(find.text('Grabbed'), findsOneWidget);
      expect(find.text('Not monitored'), findsWidgets);
      expect(find.text('Not aired yet'), findsOneWidget);
      expect(find.text('Missing'), findsNothing);
      expect(
        find.byWidgetPredicate((w) => w is Tooltip && w.message == 'Missing'),
        findsWidgets,
      );
      for (final icon in [
        Icons.check_circle,
        Icons.help_outline,
        Icons.cloud_download_outlined,
        Icons.bookmark_border,
        Icons.schedule,
        Icons.error_outline,
      ]) {
        expect(find.byIcon(icon), findsWidgets, reason: '$icon');
      }
    });

    testWidgets('has no footer word for a file and says it aloud', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, screens);

      expect(find.text('Downloaded'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp(r'Downloaded as HDTV-720p')),
        findsWidgets,
      );
      semantics.dispose();
    });

    testWidgets('says the percent of a download in the queue', (tester) async {
      final queued = server.queue.singleWhere(
        (record) => record['episodeId'] == 18,
      );
      queued['sizeleft'] = (queued['size']! as int) ~/ 4;

      await _open(tester, screens);

      expect(find.text('Downloading 75%'), findsOneWidget);
      expect(find.byIcon(Icons.downloading), findsWidgets);
    });

    testWidgets('puts the quality of the file in the status', (tester) async {
      await _open(tester, screens);

      expect(find.text('HDTV-720p'), findsWidgets);
      expect(find.text('Cutoff not met'), findsWidgets);
      expect(find.byIcon(Icons.arrow_circle_up), findsWidgets);
    });

    testWidgets('marks the colour of the status on the row', (tester) async {
      _mixedStatuses(server);

      await _open(tester, screens);

      final tones = tester
          .widgetList<StateAccent>(find.byType(StateAccent))
          .map((accent) => accent.state)
          .toSet();
      expect(
        tones,
        containsAll([
          ItemState.downloaded,
          ItemState.downloading,
          ItemState.unreleased,
          ItemState.unmonitored,
          ItemState.missing,
        ]),
      );
    });

    testWidgets('says how far the air date is', (tester) async {
      _mixedStatuses(server);

      await _open(tester, screens);

      final semantics = tester.ensureSemantics();
      expect(find.textContaining('years ago)'), findsNothing);
      expect(find.textContaining('1962'), findsWidgets);
      expect(find.bySemanticsLabel(RegExp(r'years ago\)')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp(r'in 40 days\)')), findsOneWidget);
      semantics.dispose();
    });
  });

  group('the title of a row', () {
    testWidgets('carries the premiere and the finales with word and icon', (
      tester,
    ) async {
      _episode(server, 17)['finaleType'] = 'midseason';
      _episode(server, 20)['finaleType'] = 'season';

      await _open(tester, screens);

      expect(find.text('Series premiere'), findsOneWidget);
      expect(find.text('Midseason finale'), findsOneWidget);
      expect(find.text('Season finale'), findsOneWidget);
      expect(find.byIcon(Icons.play_circle), findsOneWidget);
      expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);
      expect(find.byIcon(Icons.stop_circle_outlined), findsOneWidget);
    });

    testWidgets('carries the series finale', (tester) async {
      _episode(server, 20)['finaleType'] = 'series';

      await _open(tester, screens);

      expect(find.text('Series finale'), findsOneWidget);
      expect(find.text('Season finale'), findsNothing);
    });

    testWidgets('carries the season premiere after the first season', (
      tester,
    ) async {
      await _open(
        tester,
        screens,
        route: const ModuleRoute(
          instanceId: instanceId,
          path: 'sonarr/series/1/seasons/2',
        ),
      );

      expect(find.text('Season premiere'), findsOneWidget);
      expect(find.text('Series premiere'), findsNothing);
    });

    testWidgets('marks a special', (tester) async {
      await _open(tester, screens, route: _specials);

      expect(find.text('Special'), findsWidgets);
      expect(find.text('Series premiere'), findsNothing);
      expect(find.text('Season premiere'), findsNothing);
    });
  });

  group('scene numbering', () {
    testWidgets('is shown when the series uses it, and flagged unverified', (
      tester,
    ) async {
      server.item['useSceneNumbering'] = true;
      _episode(server, 13)
        ..['sceneSeasonNumber'] = 2
        ..['sceneEpisodeNumber'] = 5
        ..['unverifiedSceneNumbering'] = true;

      await _open(tester, screens);

      expect(find.text('Season 2, episode 5 as scene'), findsOneWidget);
      expect(find.text('Scene numbering not verified'), findsOneWidget);
    });

    testWidgets('is shown without the flag when it is verified', (
      tester,
    ) async {
      server.item['useSceneNumbering'] = true;
      _episode(server, 13)
        ..['sceneSeasonNumber'] = 2
        ..['sceneEpisodeNumber'] = 5;

      await _open(tester, screens);

      expect(find.text('Season 2, episode 5 as scene'), findsOneWidget);
      expect(find.text('Scene numbering not verified'), findsNothing);
    });

    testWidgets('is left out when the series does not use it', (tester) async {
      _episode(server, 13)
        ..['sceneSeasonNumber'] = 2
        ..['sceneEpisodeNumber'] = 5
        ..['unverifiedSceneNumbering'] = true;

      await _open(tester, screens);

      expect(find.textContaining('as scene'), findsNothing);
      expect(find.text('Scene numbering not verified'), findsNothing);
    });
  });

  group('the columns of a row', () {
    testWidgets('start with the file size, and nothing else', (tester) async {
      await _open(tester, screens);

      expect(find.textContaining('min'), findsNothing);
      expect(find.textContaining('Group '), findsNothing);
      expect(find.textContaining('KiB'), findsWidgets);
    });

    testWidgets('are chosen in a sheet, and kept for the profile', (
      tester,
    ) async {
      final scope = _Columns({EpisodeColumn.size});
      screens = Screens(server: server, episodeColumns: scope);
      await _open(tester, screens);

      await tester.tap(find.text('Row details'));
      await tester.pumpAndSettle();
      expect(find.text('Show on each episode'), findsOneWidget);
      for (final label in [
        'Runtime',
        'Languages',
        'Audio and video codec',
        'Release group',
        'Custom formats and score',
        'File size',
        'Relative path',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('Runtime'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Release group'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('File size'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      expect(scope.saved, {EpisodeColumn.runtime, EpisodeColumn.releaseGroup});
      expect(find.textContaining('25 min'), findsWidgets);
      expect(find.textContaining('Group redacted-8'), findsWidgets);
      expect(find.textContaining('KiB'), findsNothing);
    });

    testWidgets('come from what the profile kept', (tester) async {
      screens = Screens(
        server: server,
        episodeColumns: _Columns({
          EpisodeColumn.languages,
          EpisodeColumn.codecs,
          EpisodeColumn.customFormats,
          EpisodeColumn.path,
        }),
      );
      final file = _episode(server, 13)['episodeFile']! as Map<String, Object?>;
      file['customFormats'] = [
        {'id': 1, 'name': 'x265'},
      ];
      file['customFormatScore'] = 25;

      await _open(tester, screens);

      expect(find.textContaining('Audio: English'), findsWidgets);
      expect(find.textContaining('x264 1280x720'), findsWidgets);
      expect(find.textContaining('AAC 2.0'), findsWidgets);
      expect(find.textContaining('Formats: x265'), findsWidgets);
      expect(find.textContaining('Format score 25'), findsWidgets);
      expect(find.textContaining('redacted-60'), findsWidgets);
      expect(find.textContaining('min'), findsNothing);
    });
  });

  group('the actions of a row', () {
    Finder monitor(int episode) => find.descendant(
      of: find.byType(EpisodeRow).at(episode),
      matching: find.byTooltip('Monitor Season 1, episode ${episode + 1}'),
    );

    testWidgets('are three buttons of at least 48 dp', (tester) async {
      await _open(tester, screens);

      for (final label in [
        'Monitor Season 1, episode 1',
        'Search for Season 1, episode 1',
        'Interactive search for Season 1, episode 1',
      ]) {
        final size = tester.getSize(find.byTooltip(label));
        expect(size.width, greaterThanOrEqualTo(48), reason: label);
        expect(size.height, greaterThanOrEqualTo(48), reason: label);
      }
    });

    testWidgets('switch the monitoring of one episode, with one write', (
      tester,
    ) async {
      await _open(tester, screens);

      await tester.tap(monitor(0));
      await tester.pumpAndSettle();

      expect(server.writes, hasLength(1));
      expect(server.writes.single.method, HttpMethod.put);
      expect(server.writes.single.path, 'api/v3/episode/monitor');
      expect(sentBody(server.writes.single), {
        'episodeIds': [13],
        'monitored': false,
      });
      expect(find.text('The episode is no longer monitored'), findsOneWidget);
    });

    testWidgets('start an automatic search of one episode', (tester) async {
      await _open(tester, screens);

      await tester.tap(find.byTooltip('Search for Season 1, episode 2'));
      await tester.pumpAndSettle();

      expect(server.writes, hasLength(1));
      expect(server.writes.single.path, 'api/v3/command');
      expect(sentBody(server.writes.single), {
        'name': 'EpisodeSearch',
        'episodeIds': [14],
      });
    });

    testWidgets('open the releases of one episode', (tester) async {
      await _open(tester, screens);

      await tester.tap(
        find.byTooltip('Interactive search for Season 1, episode 3'),
      );
      await tester.pump();

      expect(screens.navigator.opened, hasLength(1));
      expect(screens.navigator.opened.single.$1, 'releases');
      expect(
        (screens.navigator.opened.single.$2 as MediaTarget).item,
        episodeRef(15),
      );
      expect(server.writes, isEmpty);
    });

    testWidgets('cannot monitor an episode of an unmonitored series, and '
        'say why', (tester) async {
      server.item['monitored'] = false;
      byId(server.series, 1)['monitored'] = false;

      await _open(tester, screens);

      final blocked = find.byTooltip(
        'Monitor Season 1, episode 1: unavailable, the series is not '
        'monitored',
      );
      expect(blocked, findsOneWidget);
      expect(
        find.text(
          'Monitor Season 1, episode 2: unavailable, the series is not '
          'monitored',
        ),
        findsOneWidget,
      );
      await tester.tap(blocked, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(server.writes, isEmpty);
    });
  });

  group('the swipe of a row', () {
    Finder row(int episode) => find.byType(EpisodeRow).at(episode);

    testWidgets('to the right searches, as the button does', (tester) async {
      await _open(tester, screens);

      await tester.drag(row(1), const Offset(300, 0));
      await tester.pumpAndSettle();

      expect(server.writes, hasLength(1));
      expect(server.writes.single.path, 'api/v3/command');
      expect(sentBody(server.writes.single), {
        'name': 'EpisodeSearch',
        'episodeIds': [14],
      });
      expect(row(1), findsOneWidget);
    });

    testWidgets('to the left switches the monitoring, as the button does', (
      tester,
    ) async {
      await _open(tester, screens);

      await tester.drag(row(0), const Offset(-300, 0));
      await tester.pumpAndSettle();

      expect(server.writes, hasLength(1));
      expect(server.writes.single.path, 'api/v3/episode/monitor');
      expect(sentBody(server.writes.single), {
        'episodeIds': [13],
        'monitored': false,
      });
      expect(find.text('The episode is no longer monitored'), findsOneWidget);
    });

    testWidgets('does not monitor an episode of an unmonitored series', (
      tester,
    ) async {
      server.item['monitored'] = false;
      byId(server.series, 1)['monitored'] = false;
      await _open(tester, screens);

      await tester.drag(row(0), const Offset(-300, 0));
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
    });

    testWidgets('is offered to a screen reader as two actions', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, screens);

      final node = tester.getSemantics(
        find.descendant(
          of: row(0),
          matching: find.bySemanticsLabel(RegExp('^Season 1, episode 1')),
        ),
      );
      final labels = node
          .getSemanticsData()
          .customSemanticsActionIds!
          .map((id) => CustomSemanticsAction.getAction(id)!.label)
          .toList();
      expect(labels, [
        'Search for Season 1, episode 1',
        'Unmonitor Season 1, episode 1',
      ]);

      tester.semantics.performAction(
        find.semantics.byLabel(RegExp('^Season 1, episode 1')),
        SemanticsAction.customAction,
        args: CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Unmonitor Season 1, episode 1'),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();

      expect(server.writes, hasLength(1));
      expect(server.writes.single.path, 'api/v3/episode/monitor');
      semantics.dispose();
    });

    testWidgets('never takes the row away', (tester) async {
      await _open(tester, screens);
      final left = tester.getTopLeft(row(1)).dx;
      final height = tester.getSize(row(1)).height;

      await tester.drag(row(1), const Offset(300, 0));
      await tester.pumpAndSettle();
      await tester.drag(row(1), const Offset(-300, 0));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(EpisodeRow), findsNWidgets(8));
      expect(tester.getTopLeft(row(1)).dx, left);
      expect(tester.getSize(row(1)).height, height);
    });

    testWidgets('sends one search for a second swipe while one is in flight', (
      tester,
    ) async {
      final slow = _SlowServer();
      screens = Screens(server: slow);
      await _open(tester, screens);
      slow.gate = Completer<void>();

      await tester.drag(row(1), const Offset(300, 0));
      await tester.pumpAndSettle();
      await tester.drag(row(1), const Offset(300, 0));
      await tester.pumpAndSettle();
      await tester.drag(row(1), const Offset(300, 0));
      await tester.pumpAndSettle();
      slow.gate!.complete();
      await tester.pumpAndSettle();

      expect(slow.writes, hasLength(1));
      expect(sentBody(slow.writes.single), {
        'name': 'EpisodeSearch',
        'episodeIds': [14],
      });
    });

    testWidgets('sends one write for a second swipe of the monitoring', (
      tester,
    ) async {
      final slow = _SlowServer();
      screens = Screens(server: slow);
      await _open(tester, screens);
      slow.gate = Completer<void>();

      await tester.drag(row(0), const Offset(-300, 0));
      await tester.pumpAndSettle();
      await tester.drag(row(0), const Offset(-300, 0));
      await tester.pumpAndSettle();
      await tester.drag(row(0), const Offset(-300, 0));
      await tester.pumpAndSettle();
      slow.gate!.complete();
      await tester.pumpAndSettle();

      expect(slow.writes, hasLength(1));
      expect(slow.writes.single.path, 'api/v3/episode/monitor');
    });

    testWidgets('searches towards the end of the line in a left to right '
        'language and monitors towards its start', (tester) async {
      await _open(tester, screens);

      await tester.drag(row(1), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(server.writes.single.path, 'api/v3/command');

      await tester.drag(row(1), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(server.writes, hasLength(2));
      expect(server.writes.last.path, 'api/v3/episode/monitor');
    });

    testWidgets('is mirrored in a right to left language', (tester) async {
      screens.direction = TextDirection.rtl;
      await _open(tester, screens);

      await tester.drag(row(1), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(server.writes.single.path, 'api/v3/command');

      await tester.drag(row(1), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(server.writes, hasLength(2));
      expect(server.writes.last.path, 'api/v3/episode/monitor');
    });
  });

  group('the row as one sentence', () {
    testWidgets('is read with its number, its title and its facts', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      server.queue.clear();
      _episode(server, 20)['finaleType'] = 'season';

      await _open(tester, screens);

      expect(
        find.bySemanticsLabel(
          RegExp(
            r'^Season 1, episode 8\. 8\. .*Season finale.*Missing',
            dotAll: true,
          ),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  for (final (name, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    testWidgets('rows fit 320 dp at 200% text in $name', (tester) async {
      final semantics = tester.ensureSemantics();
      _mixedStatuses(server);
      server.item['useSceneNumbering'] = true;
      _episode(server, 13)
        ..['sceneSeasonNumber'] = 2
        ..['sceneEpisodeNumber'] = 5
        ..['unverifiedSceneNumbering'] = true;
      _episode(server, 20)['finaleType'] = 'series';
      screens = Screens(
        server: server,
        episodeColumns: _Columns(EpisodeColumn.values.toSet()),
      )..theme = theme;
      useScreenSize(tester, narrowWidth);
      await screens.open(tester, _season1, textScale: largestTextScale);

      expect(tester.takeException(), isNull);
      await expectAccessibleThroughout(tester, bothThemes: false, pages: 250);
      semantics.dispose();
    });
  }
}
