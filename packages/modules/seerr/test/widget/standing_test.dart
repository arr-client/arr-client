import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _series = 'seerr/titles/series/1100';
const _movie = 'seerr/titles/movie/653';

HeldServer _server({
  String me = 'auth_me_admin',
  Map<String, Object?>? series,
}) => HeldServer()
  ..set('GET api/v1/auth/me', ok(fixture(me)))
  ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
  ..set('GET api/v1/user/2/quota', ok(fixture('quota_used')))
  ..set('GET api/v1/settings/public', json(publicSettings(series4k: true)))
  ..set('GET api/v1/tv/1100', json(series ?? recorded('tv')))
  ..set('GET api/v1/tv/1100/season/1', ok(fixture('tv_season')))
  ..set('GET api/v1/movie/653', ok(fixture('movie_4k')))
  ..set('GET api/v1/request', ok(fixture('requests')));

Map<String, Object?> _editedSeries({
  required List<Object?> seasons,
  required List<Object?> requests,
}) {
  final series = recorded('tv');
  return {
    ...series,
    'mediaInfo': {
      ...(series['mediaInfo']! as Map<String, Object?>),
      'seasons': seasons,
      'requests': requests,
    },
  };
}

Map<String, Object?> _recordedRequest() =>
    ((recorded('tv')['mediaInfo']! as Map<String, Object?>)['requests']!
                as List<Object?>)
            .first!
        as Map<String, Object?>;

Map<String, Object?> _request(
  int id,
  int status, {
  int by = 7,
  String name = 'Grace',
  bool is4k = false,
  List<int> seasons = const [1],
  Map<String, Object?> user = const {},
}) {
  final base = _recordedRequest();
  return {
    ...base,
    'id': id,
    'status': status,
    'is4k': is4k,
    'requestedBy': {
      ...(base['requestedBy']! as Map<String, Object?>),
      'id': by,
      'displayName': name,
      ...user,
    },
    'seasons': [
      for (final number in seasons) {'seasonNumber': number},
    ],
  };
}

Finder _row(String season) =>
    find.ancestor(of: find.text(season), matching: find.byType(InkWell));

class _Paged extends HeldServer {
  @override
  Answer decide(ServiceRequest request) {
    if (request.path != 'api/v1/request') return super.decide(request);
    final skip = request.query['skip']?.single;
    if (skip != '0') return answered(500, '{}');
    return json({
      'pageInfo': {'pages': 2, 'pageSize': 1, 'results': 2},
      'results': [results('requests').first],
    });
  }
}

class _ByChoice extends HeldServer {
  @override
  Answer decide(ServiceRequest request) {
    if (request.path != 'api/v1/request') return super.decide(request);
    if (request.query.containsKey('mediaType')) {
      return answered(400, '{"message":"unknown parameter"}');
    }
    final all = results('requests');
    final narrowed = request.query.containsKey('filter');
    return json({
      'pageInfo': {'pages': 1, 'pageSize': 20, 'results': all.length},
      'results': narrowed ? [all.first] : all,
    });
  }
}

_ByChoice _manager() => _ByChoice()
  ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
  ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
  ..set('GET api/v1/movie/19', ok(fixture('movie_requested')))
  ..set('GET api/v1/movie/10331', ok(fixture('movie_requested')))
  ..set('GET api/v1/tv/1100', ok(fixture('tv')));

void main() {
  group('the series page', () {
    testWidgets('lists every season with its state and requester', (
      tester,
    ) async {
      await openSeerr(tester, _server(), at: _series);

      expect(find.text('Seasons'), findsOneWidget);
      expect(
        find.text(
          'Seerr tracks availability by season. '
          'It does not say which episodes are there.',
        ),
        findsOneWidget,
      );
      expect(find.text('Specials'), findsOneWidget);
      expect(find.text('Season 1'), findsOneWidget);
      expect(find.text('Season 2'), findsOneWidget);
      expect(find.text('22 episodes'), findsNWidgets(2));
      expect(find.text('10 episodes'), findsOneWidget);
      expect(find.text('Requested by redacted-10'), findsNWidgets(3));
    });

    testWidgets('says the state of both versions where 4K is on', (
      tester,
    ) async {
      await openSeerr(tester, _server(), at: _series);

      expect(find.text('Standard: Waiting for approval'), findsNWidgets(2));
      expect(find.text('Standard: Not requested'), findsOneWidget);
      expect(find.text('4K: Not requested'), findsNWidgets(3));
    });

    testWidgets('writes one state alone where 4K is off', (tester) async {
      final server = _server(me: 'auth_me_member')
        ..set('GET api/v1/settings/public', json(publicSettings()));

      await openSeerr(tester, server, at: _series);

      expect(find.text('Waiting for approval'), findsNWidgets(4));
      expect(find.text('Not requested'), findsOneWidget);
      expect(find.textContaining('Standard:'), findsNothing);
      expect(find.textContaining('4K:'), findsNothing);
    });

    testWidgets(
      'shows each state of a season in its own words and icon, on an edited copy',
      (tester) async {
        final server = _server(
          series: _editedSeries(
            seasons: [
              {'seasonNumber': 1, 'status': 5, 'status4k': 3},
              {'seasonNumber': 2, 'status': 4, 'status4k': 1},
            ],
            requests: [
              _request(3, 4, seasons: [0]),
            ],
          ),
        );

        await openSeerr(tester, server, at: _series);

        expect(find.text('Standard: Available'), findsOneWidget);
        expect(find.text('4K: Processing'), findsOneWidget);
        expect(find.text('Standard: Partly available'), findsOneWidget);
        expect(find.text('Standard: Request failed'), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_outline), findsWidgets);
        expect(find.byIcon(Icons.downloading), findsWidgets);
        expect(find.byIcon(Icons.timelapse), findsWidgets);
        expect(find.byIcon(Icons.error_outline), findsWidgets);
      },
    );

    testWidgets(
      'colours a state with the palette of the app, on an edited copy',
      (tester) async {
        final server = _server(
          series: _editedSeries(
            seasons: [
              {'seasonNumber': 1, 'status': 5, 'status4k': 1},
            ],
            requests: const [],
          ),
        );
        await openSeerr(tester, server, at: _series);
        final colours = ItemStateColors.ofContext(
          tester.element(find.text('Season 1')),
        );

        Color? chip(String text) {
          final box = tester.widget<DecoratedBox>(
            find
                .ancestor(
                  of: find.text(text),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          );
          return (box.decoration as BoxDecoration).color;
        }

        expect(chip('Standard: Available'), colours.downloaded.container);
        expect(chip('Standard: Not requested'), colours.unmonitored.container);
      },
    );

    testWidgets('reads the season row to a screen reader as one item', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await openSeerr(tester, _server(), at: _series);

      final label = tester.getSemantics(_row('Season 1').first).label;

      expect(label, contains('Season 1'));
      expect(label, contains('22 episodes'));
      expect(label, contains('Standard: Waiting for approval'));
      expect(label, contains('4K: Not requested'));
      expect(label, contains('Requested by redacted-10'));
      handle.dispose();
    });

    testWidgets('opens the episodes of a season without a claim of state', (
      tester,
    ) async {
      final server = _server();
      await openSeerr(tester, server, at: _series);

      await tapOn(tester, find.text('Season 1'));

      expect(server.reads('tv/1100/season/1'), hasLength(1));
      expect(find.text('Episodes'), findsOneWidget);
      expect(find.text('1. redacted-105'), findsOneWidget);
      expect(find.text('2. redacted-109'), findsOneWidget);
      expect(find.text('Air date Monday, September 19, 2005'), findsOneWidget);
      expect(find.text('redacted-106'), findsOneWidget);
      expect(
        find.textContaining('Seerr tracks availability by season'),
        findsOneWidget,
      );
      expect(find.textContaining('Available'), findsNothing);
      expect(server.writes, isEmpty);
    });

    testWidgets('says so when the episodes cannot be read', (tester) async {
      final server = _server()
        ..set('GET api/v1/tv/1100/season/1', unsent(const Unreachable()));
      await openSeerr(tester, server, at: _series);

      await tapOn(tester, find.text('Season 1'));

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Episodes'), findsNothing);
    });
  });

  group('the requests of a page', () {
    testWidgets('name who asked and when, for an account that sees all', (
      tester,
    ) async {
      await openSeerr(tester, _server(), at: _series);

      expect(find.text('Requests'), findsOneWidget);
      expect(
        find.text('This list shows your own requests only.'),
        findsNothing,
      );
      expect(
        find.textContaining(RegExp(r'^Requested \w+, November \d+, 2026')),
        findsOneWidget,
      );
      expect(find.text('Seasons 1, 2', findRichText: true), findsNothing);
      expect(find.textContaining('Seasons 1, 2'), findsOneWidget);
      expect(find.text('Open in Requests'), findsNothing);
    });

    testWidgets('offer a waiting request of the account to open', (
      tester,
    ) async {
      await openSeerr(tester, _server(me: 'auth_me_member'), at: _series);

      expect(
        find.text('This list shows your own requests only.'),
        findsOneWidget,
      );
      expect(find.text('Open in Requests'), findsOneWidget);
    });

    testWidgets('open the Requests screen at that request, not changing it', (
      tester,
    ) async {
      final server = _server(me: 'auth_me_member')
        ..set(
          'GET api/v1/tv/1100',
          json({...recorded('tv'), 'name': 'A series'}),
        )
        ..set('GET api/v1/movie/19', ok(fixture('movie_requested')))
        ..set('GET api/v1/movie/10331', ok(fixture('movie_requested')));
      await openSeerr(tester, server, at: _series);

      await tapOn(tester, find.text('Open in Requests'));

      final marker = find.text('Opened from the title page');
      expect(marker, findsOneWidget);
      expect(
        tester.getTopLeft(marker).dy,
        lessThan(
          tester.getTopLeft(find.text('Requested by redacted-10').first).dy,
        ),
      );
      expect(server.reads('request'), hasLength(1));
      expect(server.writes, isEmpty);
    });

    testWidgets(
      'keep the request of another account from a member, on an edited copy',
      (tester) async {
        final server = _server(
          me: 'auth_me_member',
          series: _editedSeries(
            seasons: const [],
            requests: [
              _request(3, 1, seasons: [1, 2]),
            ],
          ),
        );

        await openSeerr(tester, server, at: _series);

        expect(find.textContaining('Grace'), findsNothing);
        expect(find.text('You have not requested this.'), findsOneWidget);
        expect(find.text('Open in Requests'), findsNothing);
        expect(find.text('Waiting for approval'), findsWidgets);
      },
    );

    testWidgets(
      'show every request to an account that manages them, on an edited copy',
      (tester) async {
        final server = _server(
          series: _editedSeries(
            seasons: const [],
            requests: [
              _request(3, 1, seasons: [1, 2]),
              _request(4, 3, name: 'Ada', is4k: true, seasons: [1]),
            ],
          ),
        );

        await openSeerr(tester, server, at: _series);

        expect(find.text('Requested by Grace'), findsWidgets);
        expect(find.text('Requested by Ada'), findsOneWidget);
        expect(find.text('Declined'), findsNWidgets(2));
        expect(find.textContaining('4K'), findsWidgets);
      },
    );

    testWidgets('say nobody asked where nobody did, on an edited copy', (
      tester,
    ) async {
      final server = _server(series: {...recorded('tv'), 'mediaInfo': null});

      await openSeerr(tester, server, at: _series);

      expect(find.text('Nobody has requested this.'), findsOneWidget);
    });

    testWidgets('say so when the account cannot be read', (tester) async {
      final server = _server()
        ..set('GET api/v1/auth/me', unsent(const Unreachable()));

      await openSeerr(tester, server, at: _series);

      expect(
        find.text('Who requested this could not be checked.'),
        findsOneWidget,
      );
      expect(find.textContaining('redacted-10'), findsNothing);
    });

    testWidgets('are listed for the movie with its 4K version', (tester) async {
      await openSeerr(tester, _server(), at: _movie);

      expect(find.text('Requests'), findsOneWidget);
      expect(find.text('Requested by redacted-9'), findsOneWidget);
      expect(
        find.textContaining(RegExp(r'^Requested \w+, November \d+, 2026')),
        findsOneWidget,
      );
      expect(find.textContaining('4K'), findsWidgets);
      expect(find.text('Failed'), findsWidgets);
      expect(find.text('Seasons'), findsNothing);
    });

    testWidgets('are not listed to a member for another account', (
      tester,
    ) async {
      await openSeerr(tester, _server(me: 'auth_me_member'), at: _movie);

      expect(find.textContaining('redacted-9'), findsNothing);
      expect(find.text('You have not requested this.'), findsOneWidget);
    });
  });

  group('opened from a title page', () {
    testWidgets('says so when the next page cannot be read, and tries again', (
      tester,
    ) async {
      final server = _Paged()
        ..set('GET api/v1/auth/me', ok(fixture('auth_me_member')))
        ..set('GET api/v1/user/2/quota', ok(fixture('quota_used')))
        ..set('GET api/v1/movie/19', ok(fixture('movie_requested')));

      await openSeerr(tester, server, at: 'seerr/requests?request=9');

      expect(
        find.text(
          'That request could not be found yet: '
          'the next page of requests could not be read.',
        ),
        findsOneWidget,
      );
      final reads = server.reads('request').length;
      await tapOn(tester, find.text('Retry'));
      expect(server.reads('request').length, greaterThan(reads));
    });
  });

  group('opened from a title page where a filter would hide the request', () {
    testWidgets('widens the default Waiting filter of a manager, and says so', (
      tester,
    ) async {
      final server = _manager();

      await openSeerr(tester, server, at: 'seerr/requests?request=9');

      expect(
        find.text(
          'Showing the requests of everyone, of every kind and state, so that the request from the title page is listed.',
        ),
        findsOneWidget,
      );
      expect(find.text('Opened from the title page'), findsOneWidget);
      expect(server.reads('request').last.query.containsKey('filter'), isFalse);
      expect(server.writes, isEmpty);
    });

    testWidgets('does not say so where nothing was hiding it', (tester) async {
      final server = _manager()
        ..set('GET api/v1/auth/me', ok(fixture('auth_me_member')))
        ..set('GET api/v1/user/2/quota', ok(fixture('quota_used')));

      await openSeerr(tester, server, at: 'seerr/requests?request=9');

      expect(
        find.textContaining('Showing the requests of everyone'),
        findsNothing,
      );
      expect(find.text('Opened from the title page'), findsOneWidget);
    });

    testWidgets('widens a chosen filter and a type the server refuses', (
      tester,
    ) async {
      final server = _manager();
      final router = await openSeerr(tester, server, at: 'seerr/requests');
      await tapOn(tester, find.text('Failed'));
      await tapOn(tester, find.text('Series'));
      unawaited(router.push('/instances/i1/seerr/requests?request=9'));
      await settle(tester);

      expect(
        find.textContaining('Showing the requests of everyone'),
        findsOneWidget,
      );
      expect(find.text('Opened from the title page'), findsOneWidget);
      final last = server.reads('request').last.query;
      expect(last.containsKey('filter'), isFalse);
      expect(last.containsKey('mediaType'), isFalse);
    });
  });

  group('the notice of a widened Requests view', () {
    const notice =
        'Showing the requests of everyone, of every kind and state, so that the request from the title page is listed.';

    testWidgets('widens Mine to everyone for an account that sees all', (
      tester,
    ) async {
      final server = _manager();
      final router = await openSeerr(tester, server, at: 'seerr/requests');
      await tester.ensureVisible(find.text('Mine'));
      await tapOn(tester, find.text('Mine'));
      expect(
        server.reads('request').last.query.containsKey('requestedBy'),
        isTrue,
      );

      unawaited(router.push('/instances/i1/seerr/requests?request=9'));
      await settle(tester);

      expect(find.text(notice), findsOneWidget);
      expect(find.text('Opened from the title page'), findsOneWidget);
      expect(
        server.reads('request').last.query.containsKey('requestedBy'),
        isFalse,
      );
    });

    testWidgets('stays until it is closed, and the choices stay All', (
      tester,
    ) async {
      final server = _manager();
      await openSeerr(tester, server, at: 'seerr/requests?request=9');

      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(seconds: 10));
      }
      expect(find.text(notice), findsOneWidget);

      await tapOn(
        tester,
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.byIcon(Icons.close),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(notice), findsNothing);
      expect(server.reads('request').last.query.containsKey('filter'), isFalse);
    });

    for (final scale in [2.0, 3.0]) {
      testWidgets('fits at 320 dp and $scale text', (tester) async {
        await openSeerr(
          tester,
          _manager(),
          at: 'seerr/requests?request=9',
          size: const Size(320, 800),
          textScale: scale,
        );

        expect(tester.takeException(), isNull);
        expectTextFits(find.text(notice));
      });
    }
  });

  group('the requester of a request', () {
    testWidgets('never shows more than the name, on an edited copy', (
      tester,
    ) async {
      final server = _server(
        series: _editedSeries(
          seasons: const [],
          requests: [
            _request(
              3,
              1,
              user: {
                'email': 'grace@example.test',
                'plexUsername': 'grace-plex',
                'jellyfinUsername': 'grace-jf',
                'avatar': 'https://avatar.example.test/grace.png',
              },
            ),
          ],
        ),
      );

      await openSeerr(tester, server, at: _series);

      expect(find.text('Requested by Grace'), findsWidgets);
      for (final leaked in [
        'grace@example.test',
        'grace-plex',
        'grace-jf',
        'avatar.example.test',
      ]) {
        expect(find.textContaining(leaked), findsNothing, reason: leaked);
      }
    });

    testWidgets('shows no name where the server gives no display name', (
      tester,
    ) async {
      final request = _request(3, 1);
      (request['requestedBy']! as Map<String, Object?>).remove('displayName');
      final server = _server(
        series: _editedSeries(seasons: const [], requests: [request]),
      );

      await openSeerr(tester, server, at: _series);

      expect(find.textContaining('Requested by'), findsNothing);
      expect(find.textContaining('redacted-10'), findsNothing);
    });
  });

  group('on a narrow screen with large text', () {
    for (final (brightness, trueBlack) in [
      (Brightness.light, false),
      (Brightness.dark, false),
      (Brightness.dark, true),
    ]) {
      for (final scale in [2.0, 3.0]) {
        testWidgets(
          'fits, on an edited copy, $brightness, true black $trueBlack, at $scale',
          (tester) async {
            final server = _server(
              series: _editedSeries(
                seasons: [
                  {'seasonNumber': 1, 'status': 5, 'status4k': 4},
                  {'seasonNumber': 2, 'status': 3, 'status4k': 2},
                ],
                requests: [
                  _request(
                    3,
                    1,
                    by: 1,
                    name: 'A long display name',
                    seasons: [0],
                  ),
                  _request(4, 1, by: 2, name: 'Mine', seasons: [1, 2]),
                ],
              ),
            );
            final router = await openSeerr(
              tester,
              server,
              at: _series,
              size: const Size(320, 6000),
              textScale: scale,
              brightness: brightness,
              trueBlack: trueBlack,
            );

            expect(tester.takeException(), isNull);
            expectTextFits(find.text('Standard: Waiting for approval'));
            expectTextFits(find.text('Requested by A long display name'));

            unawaited(router.push('/instances/i1/$_series/seasons/1'));
            await settle(tester);
            expect(tester.takeException(), isNull);
            expectTextFits(find.text('1. redacted-105'));

            unawaited(router.push('/instances/i1/$_movie'));
            await settle(tester);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('lets a season row be tapped at 300% text', (tester) async {
      await openSeerr(
        tester,
        _server(),
        at: _series,
        size: const Size(320, 6000),
        textScale: 3,
      );

      final size = tester.getSize(_row('Season 1').first);

      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
    });
  });
}
