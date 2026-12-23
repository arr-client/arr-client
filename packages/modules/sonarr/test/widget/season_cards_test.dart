import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sonarr/src/screens/season_card.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/manage_support.dart';
import '../contract/support.dart';
import 'support.dart';

final _series = ModuleRoute(instanceId: instanceId, path: 'sonarr/series/1');

ModuleRoute _season(int number) => ModuleRoute(
  instanceId: instanceId,
  path: 'sonarr/series/1/seasons/$number',
);

Finder _card(int number) => find.byWidgetPredicate(
  (widget) => widget is SeasonCard && widget.season.number == number,
);

Finder _inCard(int number, Finder finder) =>
    find.descendant(of: _card(number), matching: finder);

Finder _switch(int number) => _inCard(number, find.byType(SwitchListTile));

void main() {
  late ManageServer server;
  late Screens screens;

  setUp(() {
    server = ManageServer();
    screens = Screens(server: server);
  });

  Future<void> open(
    WidgetTester tester, {
    ModuleRoute? route,
    double width = 400,
  }) async {
    useScreenSize(tester, width, 4000);
    await screens.open(tester, route ?? _series);
  }

  Future<void> menu(WidgetTester tester, int number, String entry) async {
    await tester.tap(find.byTooltip('Actions for ${_name(number)}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(entry));
    await tester.pumpAndSettle();
  }

  Map<String, Object?> season(int number) =>
      (server.item['seasons']! as List<Object?>)
          .cast<Map<String, Object?>>()
          .singleWhere((season) => season['seasonNumber'] == number);

  List<Map<String, Object?>> episodes(int seriesId) =>
      server.episodes[seriesId]!;

  Map<String, Object?> statistics(int number) =>
      season(number)['statistics']! as Map<String, Object?>;

  testWidgets('seasons are listed newest first and the specials last', (
    tester,
  ) async {
    await open(tester);

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Season 2'), lessThan(top('Season 1')));
    expect(top('Season 1'), lessThan(top('Specials')));
  });

  testWidgets('a season says how many of its episodes it has, in words, with '
      'its state and size', (tester) async {
    await open(tester);

    expect(find.text('1 of 6 episodes'), findsOneWidget);
    expect(find.text('0 of 6 episodes'), findsOneWidget);
    expect(_inCard(1, find.text('Downloading')), findsOneWidget);
    expect(_inCard(2, find.text('Missing')), findsOneWidget);
    expect(_inCard(1, find.text('80.0 MiB')), findsOneWidget);
    expect(_inCard(2, find.byType(LinearProgressIndicator)), findsOneWidget);
    expect(
      tester.getSemantics(_inCard(1, find.byType(InkWell)).first).label,
      'Season 1, 1 of 6 episodes, Downloading',
    );
  });

  testWidgets('the x of y counts the monitored episodes, not all of them, in '
      'the text and in the spoken label', (tester) async {
    statistics(1)['episodeCount'] = 4;
    statistics(1)['totalEpisodeCount'] = 9;
    statistics(2)['episodeCount'] = 0;
    statistics(2)['totalEpisodeCount'] = 7;
    await open(tester);

    expect(_inCard(1, find.text('1 of 4 episodes')), findsOneWidget);
    expect(find.text('1 of 9 episodes'), findsNothing);
    expect(
      tester.getSemantics(_inCard(1, find.byType(InkWell)).first).label,
      'Season 1, 1 of 4 episodes, Downloading',
    );
    expect(_inCard(2, find.text('7 episodes')), findsOneWidget);
    expect(
      tester.getSemantics(_inCard(2, find.byType(InkWell)).first).label,
      startsWith('Season 2, 7 episodes, '),
    );
  });

  testWidgets('the newest season is open at first, and Expand all and '
      'Collapse all open and close every season, which is remembered', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Total episodes'), findsOneWidget);
    expect(_inCard(2, find.text('Total episodes')), findsOneWidget);

    await tester.tap(find.text('Expand all'));
    await tester.pumpAndSettle();
    expect(find.text('Total episodes'), findsNWidgets(3));
    expect(find.text('Expand all'), findsNothing);

    await screens.open(tester, _season(1));
    await screens.back(tester);
    expect(find.text('Total episodes'), findsNWidgets(3));

    await tester.tap(find.text('Collapse all'));
    await tester.pumpAndSettle();
    expect(find.text('Total episodes'), findsNothing);

    await tester.tap(find.text('Season 1'));
    await tester.pumpAndSettle();
    expect(_inCard(1, find.text('Total episodes')), findsOneWidget);
    expect(find.text('Total episodes'), findsOneWidget);
  });

  testWidgets('an open season gives its facts', (tester) async {
    await open(tester);
    await tester.tap(find.text('Specials'));
    await tester.pumpAndSettle();

    expect(_inCard(0, find.text('Total episodes')), findsOneWidget);
    expect(_inCard(0, find.text('30')), findsOneWidget);
    expect(_inCard(0, find.text('Monitored episodes')), findsOneWidget);
    expect(_inCard(0, find.text('Episode files')), findsOneWidget);
    expect(_inCard(0, find.text('Size on disk')), findsOneWidget);
  });

  testWidgets('the episodes of an open season open from its card', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(_inCard(2, find.text('Episodes')));
    await tester.pumpAndSettle();

    expect(find.text('Season 2'), findsWidgets);
    expect(find.text('Expand all'), findsNothing);
  });

  group('monitoring', () {
    testWidgets('a season is switched on its own card and written with its '
        'series', (tester) async {
      await open(tester);
      expect(tester.widget<SwitchListTile>(_switch(2)).value, isTrue);

      await tester.tap(_switch(2));
      await tester.pumpAndSettle();

      final sent = sentBody(server.writes.single)! as Map<String, Object?>;
      expect(
        {
          for (final season in sent['seasons']! as List<Object?>)
            if (season case {
              'seasonNumber': final int number,
              'monitored': final bool monitored,
            })
              number: monitored,
        },
        {0: false, 1: true, 2: false},
      );
      expect(find.text('The season is no longer monitored'), findsOneWidget);
    });

    testWidgets('while the series is not monitored no season can be switched, '
        'and the card says why', (tester) async {
      server.item['monitored'] = false;
      await open(tester);

      for (final number in [0, 1, 2]) {
        expect(
          tester.widget<SwitchListTile>(_switch(number)).onChanged,
          isNull,
        );
      }
      expect(
        find.text(
          'The series is not monitored. Monitor the series to change its '
          'seasons.',
        ),
        findsNWidgets(3),
      );
      expect(server.writes, isEmpty);
    });

    testWidgets('a monitored series gives no such reason', (tester) async {
      await open(tester);

      expect(find.textContaining('Monitor the series'), findsNothing);
    });
  });

  group('the actions of a season', () {
    testWidgets('are in its menu, one tap from the card', (tester) async {
      await open(tester);

      await tester.tap(find.byTooltip('Actions for Season 1'));
      await tester.pumpAndSettle();

      for (final entry in [
        'Search season',
        'Interactive search',
        'Season history',
        'Episodes',
      ]) {
        expect(find.text(entry), findsWidgets, reason: entry);
      }
    });

    testWidgets('a season search says what it covers and sends nothing until '
        'it is confirmed', (tester) async {
      server.command = {...record('manage_command_search_season')};
      await open(tester);

      await menu(tester, 1, 'Search season');

      expect(find.text('Search Season 1?'), findsOneWidget);
      expect(
        find.textContaining('the 8 monitored episodes of this season'),
        findsOneWidget,
      );
      expect(server.writes, isEmpty);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(server.writes, isEmpty);

      await menu(tester, 1, 'Search season');
      await tester.tap(find.widgetWithText(FilledButton, 'Search'));
      await tester.pumpAndSettle();

      expect(sentBody(server.writes.single), {
        'name': 'SeasonSearch',
        'seriesId': 1,
        'seasonNumber': 1,
      });
      expect(find.text('Search started'), findsOneWidget);
    });

    testWidgets('a season whose monitored episodes have not aired can be '
        'searched, and the count is of the monitored episodes', (tester) async {
      statistics(1)['episodeCount'] = 0;
      for (final episode in episodes(1)) {
        if (episode['seasonNumber'] == 1 && episode['episodeNumber'] == 8) {
          episode['monitored'] = false;
        }
      }
      await open(tester);

      await tester.tap(find.byTooltip('Actions for Season 1'));
      await tester.pumpAndSettle();
      expect(_searchSeasonEnabled(tester), isTrue);
      expect(find.textContaining('no monitored episodes'), findsNothing);

      await tester.tap(find.text('Search season'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('the 7 monitored episodes of this season'),
        findsOneWidget,
      );
    });

    testWidgets('a season whose only files are of unmonitored episodes '
        'cannot be searched', (tester) async {
      statistics(1)['episodeCount'] = 3;
      for (final episode in episodes(1)) {
        if (episode['seasonNumber'] == 1) episode['monitored'] = false;
      }
      await open(tester);

      await tester.tap(find.byTooltip('Actions for Season 1'));
      await tester.pumpAndSettle();

      expect(_searchSeasonEnabled(tester), isFalse);
      expect(find.text('This season has no monitored episodes.'), findsOne);
    });

    testWidgets('is not offered while the series is not monitored, and says '
        'why', (tester) async {
      server.item['monitored'] = false;
      await open(tester);

      await tester.tap(find.byTooltip('Actions for Season 1'));
      await tester.pumpAndSettle();

      expect(_searchSeasonEnabled(tester), isFalse);
      expect(find.text('Monitor the series to search this season.'), findsOne);
      await tester.tap(find.text('Search season'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Search Season 1?'), findsNothing);
      expect(server.writes, isEmpty);
    });

    testWidgets('is not offered for a season without monitored episodes, '
        'and says why', (tester) async {
      for (final episode in episodes(1)) {
        if (episode['seasonNumber'] == 1) episode['monitored'] = false;
      }
      await open(tester);

      await tester.tap(find.byTooltip('Actions for Season 1'));
      await tester.pumpAndSettle();

      expect(_searchSeasonEnabled(tester), isFalse);
      expect(find.text('This season has no monitored episodes.'), findsOne);
      await tester.tap(find.text('Search season'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Search Season 1?'), findsNothing);
      expect(server.writes, isEmpty);
    });

    testWidgets('gives no reason while a season can be searched', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(find.byTooltip('Actions for Season 1'));
      await tester.pumpAndSettle();

      expect(_searchSeasonEnabled(tester), isTrue);
      expect(find.textContaining('Monitor the series to search'), findsNothing);
      expect(find.textContaining('no monitored episodes'), findsNothing);
    });

    testWidgets('an interactive search asks for the season pack and its '
        'episodes, and reads again when closed', (tester) async {
      await open(tester);

      await menu(tester, 2, 'Interactive search');

      expect(screens.navigator.opened, [
        ('releases', MediaTarget(seriesRef(1), seasonNumber: 2)),
      ]);
      screens.navigator.closed.complete();
      await tester.pumpAndSettle();
      expect(server.writes, isEmpty);
    });

    testWidgets('a season history lists what happened, and asks for the '
        'season', (tester) async {
      await open(tester);

      await menu(tester, 1, 'Season history');

      expect(find.text('History of Season 1'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('History'),
        ),
        findsNothing,
      );
      final asked = server.requests.singleWhere(
        (request) =>
            request.path == 'api/v3/history/series' &&
            request.query.containsKey('seasonNumber'),
      );
      expect(asked.query['seasonNumber'], ['1']);
      expect(find.textContaining('Grabbed'), findsWidgets);
    });

    testWidgets('a season history lists every event, with no Show all that '
        'does nothing', (tester) async {
      await open(tester);

      await menu(tester, 1, 'Season history');

      final events = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(ListTile),
      );
      expect(events.evaluate().length, greaterThan(5));
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextButton),
        ),
        findsNothing,
      );
    });

    testWidgets('are not offered while only saved data is shown', (
      tester,
    ) async {
      await open(tester);
      await screens.back(tester);
      server.goOffline();

      await screens.open(tester, _series);
      await tester.tap(find.byTooltip('Actions for Season 1'));
      await tester.pumpAndSettle();

      bool enabled(String label) => tester
          .widget<PopupMenuItem<Object?>>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is PopupMenuItem &&
                  widget.child is Text &&
                  (widget.child! as Text).data == label,
            ),
          )
          .enabled;
      expect(enabled('Interactive search'), isFalse);
      expect(enabled('Season history'), isTrue);
    });
  });

  testWidgets('a season without episodes says so and offers no action', (
    tester,
  ) async {
    statistics(2)['totalEpisodeCount'] = 0;
    statistics(2)['episodeCount'] = 0;
    server.episodes[1]!.removeWhere((episode) => episode['seasonNumber'] == 2);
    await open(tester);

    expect(_inCard(2, find.text('No episodes in this season')), findsWidgets);
    expect(find.byTooltip('Actions for Season 2'), findsNothing);
    expect(find.byTooltip('Actions for Season 1'), findsOneWidget);
    expect(_inCard(2, find.text('Episodes')), findsNothing);
  });

  testWidgets('a series without seasons shows Sonarr\'s warning', (
    tester,
  ) async {
    server.item['seasons'] = <Object?>[];
    await open(tester);

    expect(find.text('No episode information is available'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber), findsOneWidget);
    expect(find.text('Expand all'), findsNothing);
    expect(find.byType(SeasonCard), findsNothing);
  });

  testWidgets('a season takes the colour of its state, with its word', (
    tester,
  ) async {
    await open(tester);

    final colors = ItemStateColors.ofContext(tester.element(_card(2)));
    final bar = tester.widget<LinearProgressIndicator>(
      _inCard(2, find.byType(LinearProgressIndicator)),
    );
    expect(bar.color, colors.of(ItemState.missing).accent);
    expect(_inCard(2, find.text('Missing')), findsOneWidget);
    expect(_inCard(2, find.byIcon(Icons.error_outline)), findsOneWidget);
  });

  for (final (mode, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    for (final (width, scale) in [
      (narrowWidth, largestTextScale),
      (412.0, 1.0),
    ]) {
      group('at $scale x text on $width dp, $mode', () {
        testWidgets('the seasons, all open, and a season menu are accessible', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          screens.theme = theme;
          useScreenSize(tester, width, 700);
          await screens.open(tester, _series, textScale: scale);
          await scrollTo(tester, find.text('Expand all'));
          await tester.tap(find.text('Expand all'));
          await tester.pumpAndSettle();
          await expectAccessibleThroughout(
            tester,
            bothThemes: false,
            pages: 80,
          );

          await scrollTo(tester, find.byTooltip('Actions for Season 2'));
          await tester.tap(find.byTooltip('Actions for Season 2'));
          await tester.pumpAndSettle();
          await expectAccessible(tester, bothThemes: false);
          semantics.dispose();
        });

        testWidgets('a season menu that cannot search and says why is '
            'accessible', (tester) async {
          final semantics = tester.ensureSemantics();
          server.item['monitored'] = false;
          screens.theme = theme;
          useScreenSize(tester, width);
          await screens.open(tester, _series, textScale: scale);
          await scrollTo(tester, find.byTooltip('Actions for Season 2'));
          await tester.tap(find.byTooltip('Actions for Season 2'));
          await tester.pumpAndSettle();

          expect(
            find.text('Monitor the series to search this season.'),
            findsOneWidget,
          );
          await expectAccessible(tester, bothThemes: false);
          semantics.dispose();
        });

        testWidgets('a season history sheet is accessible', (tester) async {
          final semantics = tester.ensureSemantics();
          screens.theme = theme;
          useScreenSize(tester, width);
          await screens.open(tester, _series, textScale: scale);
          await scrollTo(tester, find.byTooltip('Actions for Season 2'));
          await tester.tap(find.byTooltip('Actions for Season 2'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Season history'));
          await tester.pumpAndSettle();

          expect(find.text('History of Season 2'), findsOneWidget);
          await expectAccessible(tester, bothThemes: false);
          semantics.dispose();
        });
      });
    }
  }
}

bool _searchSeasonEnabled(WidgetTester tester) => tester
    .widget<PopupMenuItem<Object?>>(
      find.ancestor(
        of: find.text('Search season'),
        matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
      ),
    )
    .enabled;

String _name(int number) => number == 0 ? 'Specials' : 'Season $number';
