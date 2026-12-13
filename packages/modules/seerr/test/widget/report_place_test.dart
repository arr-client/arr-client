import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';

import '../contract/support.dart';
import 'support.dart';

const _series = 'seerr/titles/series/1100/issue';
const _film = 'seerr/titles/movie/19/issue';

class _Server extends FakeSeerr {
  _Server({this.seasonsRead = true, this.episodesRead = true}) {
    set('GET api/v1/tv/1100', ok(fixture('tv')));
    set('GET api/v1/movie/19', ok(fixture('movie_requested')));
    set('POST api/v1/issue', answered(201, fixture('issue_created_episode')));
  }

  final bool seasonsRead;

  final bool episodesRead;

  int? failSeasonsAfter;

  bool failEpisodes = false;

  @override
  Answer decide(ServiceRequest request) {
    if (request.path == 'api/v1/tv/1100' &&
        (failSeasonsAfter != null &&
                reads('tv/1100').length > failSeasonsAfter! ||
            !seasonsRead && reads('tv/1100').length > 1)) {
      return answered(500, '{"message":"x"}');
    }
    if (request.path == 'api/v1/tv/1100/season/1') {
      return episodesRead && !failEpisodes
          ? ok(fixture('tv_season'))
          : answered(500, '{"message":"x"}');
    }
    return super.decide(request);
  }
}

Finder _pick(String label) => find.byWidgetPredicate(
  (widget) => widget is InputDecorator && widget.decoration.labelText == label,
);

Future<void> _reach(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      100,
      scrollable: find.descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      ),
    );
  }
  await tester.ensureVisible(finder);
}

Future<void> _choose(WidgetTester tester, String label, String option) async {
  await _reach(tester, _pick(label));
  await tapOn(
    tester,
    find.descendant(
      of: _pick(label),
      matching: find.byType(DropdownButton<int?>),
    ),
  );
  await tapOn(tester, find.text(option).last);
}

Future<void> _send(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), 'Out of step');
  await tester.pump();
  await _reach(tester, filledButton('Send report'));
  await tapOn(tester, filledButton('Send report'));
}

Map<String, Object?> _body(FakeSeerr server) => sent(server.writes.single);

void main() {
  group('a report on a series', () {
    testWidgets('offers the seasons that are not specials', (tester) async {
      await openSeerr(tester, _Server(), at: _series);

      expect(find.text('Where in the series'), findsOneWidget);
      expect(_pick('Season'), findsOneWidget);
      expect(_pick('Episode'), findsNothing);
      await tester.tap(
        find.descendant(
          of: _pick('Season'),
          matching: find.byType(DropdownButton<int?>),
        ),
      );
      await settle(tester);
      expect(find.text('Whole series'), findsWidgets);
      expect(find.text('Season 1'), findsOneWidget);
      expect(find.text('Season 2'), findsOneWidget);
      expect(find.text('Season 0'), findsNothing);
    });

    testWidgets('sends no place when none is chosen', (tester) async {
      final server = _Server();
      await openSeerr(tester, server, at: _series);

      await _send(tester);

      expect(_body(server).keys, {'issueType', 'message', 'mediaId'});
      expect(server.reads('tv/1100/season/1'), isEmpty);
    });

    testWidgets('sends the season for a whole season', (tester) async {
      final server = _Server();
      await openSeerr(tester, server, at: _series);

      await _choose(tester, 'Season', 'Season 1');
      expect(find.text('Whole season'), findsOneWidget);
      await _send(tester);

      expect(_body(server), {
        'issueType': 1,
        'message': 'Out of step',
        'mediaId': 10,
        'problemSeason': 1,
      });
    });

    testWidgets('sends the season and the episode of the season', (
      tester,
    ) async {
      final server = _Server();
      await openSeerr(tester, server, at: _series);

      await _choose(tester, 'Season', 'Season 1');
      expect(server.reads('tv/1100/season/1'), hasLength(1));
      await _choose(tester, 'Episode', 'Episode 2');
      await _send(tester);

      expect(_body(server), {
        'issueType': 1,
        'message': 'Out of step',
        'mediaId': 10,
        'problemSeason': 1,
        'problemEpisode': 2,
      });
    });

    testWidgets('forgets the episode when the season is left', (tester) async {
      final server = _Server();
      await openSeerr(tester, server, at: _series);
      await _choose(tester, 'Season', 'Season 1');
      await _choose(tester, 'Episode', 'Episode 2');

      await _choose(tester, 'Season', 'Whole series');
      await _send(tester);

      expect(_body(server).keys, {'issueType', 'message', 'mediaId'});
      expect(_pick('Episode'), findsNothing);
    });

    testWidgets('does not carry an episode over to another season', (
      tester,
    ) async {
      final server = _Server();
      await openSeerr(tester, server, at: _series);
      await _choose(tester, 'Season', 'Season 1');
      await _choose(tester, 'Episode', 'Episode 2');

      await _choose(tester, 'Season', 'Season 2');
      await _send(tester);

      expect(_body(server)['problemSeason'], 2);
      expect(_body(server).containsKey('problemEpisode'), isFalse);
    });

    testWidgets('sends no season when a refresh cannot read the seasons', (
      tester,
    ) async {
      final server = _Server();
      await openSeerr(tester, server, at: _series);
      await _choose(tester, 'Season', 'Season 1');
      await _choose(tester, 'Episode', 'Episode 2');

      server.failSeasonsAfter = server.reads('tv/1100').length + 1;
      await tapOn(tester, find.byIcon(Icons.refresh));
      expect(
        find.text(
          'The seasons of this series could not be read, so the report will be about the whole series.',
        ),
        findsOneWidget,
      );
      await _send(tester);

      expect(_body(server).keys, {'issueType', 'message', 'mediaId'});
    });

    testWidgets('sends no episode when a refresh cannot read the episodes', (
      tester,
    ) async {
      final server = _Server();
      await openSeerr(tester, server, at: _series);
      await _choose(tester, 'Season', 'Season 1');
      await _choose(tester, 'Episode', 'Episode 2');

      server.failEpisodes = true;
      await tapOn(tester, find.byIcon(Icons.refresh));
      expect(
        find.text(
          'The episodes of this season could not be read, so the report will name the season only.',
        ),
        findsOneWidget,
      );
      await _send(tester);

      expect(_body(server)['problemSeason'], 1);
      expect(_body(server).containsKey('problemEpisode'), isFalse);
    });

    testWidgets('can be turned back to the whole season', (tester) async {
      final server = _Server();
      await openSeerr(tester, server, at: _series);
      await _choose(tester, 'Season', 'Season 1');
      await _choose(tester, 'Episode', 'Episode 2');

      await _choose(tester, 'Episode', 'Whole season');
      await _send(tester);

      expect(_body(server)['problemSeason'], 1);
      expect(_body(server).containsKey('problemEpisode'), isFalse);
    });

    testWidgets('says so and reports the whole series when the seasons fail', (
      tester,
    ) async {
      final server = _Server(seasonsRead: false);
      await openSeerr(tester, server, at: _series);

      expect(
        find.text(
          'The seasons of this series could not be read, so the report will be about the whole series.',
        ),
        findsOneWidget,
      );
      expect(_pick('Season'), findsNothing);
    });

    testWidgets('says so and names the season when the episodes fail', (
      tester,
    ) async {
      final server = _Server(episodesRead: false);
      await openSeerr(tester, server, at: _series);

      await _choose(tester, 'Season', 'Season 1');

      expect(
        find.text(
          'The episodes of this season could not be read, so the report will name the season only.',
        ),
        findsOneWidget,
      );
      expect(_pick('Episode'), findsNothing);
      await _send(tester);
      expect(_body(server)['problemSeason'], 1);
      expect(_body(server).containsKey('problemEpisode'), isFalse);
    });

    for (final (brightness, trueBlack) in [
      (Brightness.light, false),
      (Brightness.dark, false),
      (Brightness.dark, true),
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        testWidgets(
          'fits 320 dp at $scale times text, $brightness${trueBlack ? ' true black' : ''}',
          (tester) async {
            final server = _Server();
            await openSeerr(
              tester,
              server,
              at: _series,
              size: const Size(320, 640),
              textScale: scale,
              brightness: brightness,
              trueBlack: trueBlack,
            );

            await _choose(tester, 'Season', 'Season 1');
            await _choose(tester, 'Episode', 'Episode 2');

            expect(tester.takeException(), isNull);
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, 3000),
            );
            await settle(tester);
            await _reach(tester, find.text('Where in the series'));
            expectTextFits(find.text('Where in the series'));
            await _reach(tester, find.text('Episode 2'));
            expectTextFits(find.text('Episode 2'));
            expect(
              tester.getSize(_pick('Season')).width,
              lessThanOrEqualTo(320),
            );
          },
        );
      }
    }

    testWidgets('names the choices for a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await openSeerr(tester, _Server(), at: _series);

      expect(find.bySemanticsLabel(RegExp('Season')), findsWidgets);
      expect(find.bySemanticsLabel('Where in the series'), findsOneWidget);
      handle.dispose();
    });
  });

  group('a report on a film', () {
    testWidgets('offers no season and sends none', (tester) async {
      final server = _Server();
      await openSeerr(tester, server, at: _film);

      expect(find.text('Where in the series'), findsNothing);
      expect(_pick('Season'), findsNothing);
      await _send(tester);

      expect(_body(server).keys, {'issueType', 'message', 'mediaId'});
      expect(server.reads('tv/1100'), isEmpty);
    });
  });
}
