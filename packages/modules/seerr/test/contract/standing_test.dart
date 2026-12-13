import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/src/adapters/discovery.dart';
import 'package:seerr/src/adapters/seasons.dart';
import 'package:seerr/src/adapters/standing.dart';

import 'support.dart';

const _series = DiscoveryRef(
  mediaType: DiscoveryMediaType.series,
  tmdbId: 1100,
);
const _movie = DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 653);

FakeSeerr _server({
  String me = 'auth_me_admin',
  Product product = Product.seerr,
  Map<String, Object?>? series,
}) => FakeSeerr(product: product)
  ..set('GET api/v1/auth/me', ok(fixture(me)))
  ..set('GET api/v1/tv/1100', json(series ?? recorded('tv')))
  ..set('GET api/v1/movie/653', ok(fixture('movie_4k')))
  ..set('GET api/v1/settings/public', json(publicSettings()));

Future<TitleStanding> _standing(FakeSeerr http, [DiscoveryRef? ref]) async =>
    valueOf(
      await SeerrDiscoveryAdapter(contextOf(http))
          .detailWithStanding(ref ?? _series),
    ).standing;

Map<String, Object?> _edited({
  List<Object?>? seasons,
  List<Object?>? requests,
}) {
  final series = recorded('tv');
  final base = Map<String, Object?>.from(
    series['mediaInfo']! as Map<String, Object?>,
  );
  return {
    ...series,
    'mediaInfo': {...base, 'seasons': ?seasons, 'requests': ?requests},
  };
}

Map<String, Object?> _request(
  int id,
  int status, {
  bool is4k = false,
  int by = 2,
  String name = 'Ada',
  List<int> seasons = const [1],
}) {
  final base =
      ((recorded('tv')['mediaInfo']! as Map<String, Object?>)['requests']!
                  as List<Object?>)
              .first!
          as Map<String, Object?>;
  return {
    ...base,
    'id': id,
    'status': status,
    'is4k': is4k,
    'requestedBy': {
      ...(base['requestedBy']! as Map<String, Object?>),
      'id': by,
      'displayName': name,
    },
    'seasons': [
      for (final number in seasons) {'seasonNumber': number},
    ],
  };
}

SeasonStanding _season(TitleStanding standing, int number) =>
    standing.seasons.singleWhere((season) => season.number == number);

void main() {
  group('the recorded series of Seerr 3.5.2', () {
    test('lists the seasons that have episodes, with their count', () async {
      final standing = await _standing(_server());

      expect(
        [
          for (final season in standing.seasons)
            (season.number, season.episodeCount),
        ],
        [(0, 10), (1, 22), (2, 22)],
      );
    });

    test('waits for approval in both seasons the request covers', () async {
      final standing = await _standing(_server());

      expect(_season(standing, 1).standard.state, SeasonState.waiting);
      expect(_season(standing, 2).standard.state, SeasonState.waiting);
      expect(_season(standing, 0).standard.state, SeasonState.notRequested);
      expect(_season(standing, 1).fourK.state, SeasonState.notRequested);
    });

    test('names the requester to an account that sees every request', () async {
      final standing = await _standing(_server());

      expect(standing.seesEveryone, isTrue);
      expect(_season(standing, 1).standard.requesters, ['redacted-10']);
      expect(standing.requests.single.id, 9);
      expect(standing.requests.single.own, isFalse);
      expect(standing.requests.single.mayOpen, isFalse);
      expect(standing.requests.single.seasons, [1, 2]);
    });

    test('lets the requester open the request while it waits', () async {
      final standing = await _standing(_server(me: 'auth_me_member'));

      expect(standing.seesEveryone, isFalse);
      final request = standing.requests.single;
      expect(request.own, isTrue);
      expect(request.mayOpen, isTrue);
      expect(request.status, RequestStatus.pending);
      expect(request.createdAt, DateTime.utc(2026, 11, 26, 22, 9, 30));
    });

    test(
      'reads the series once and the account once, and writes nothing',
      () async {
        final http = _server(me: 'auth_me_member');

        await _standing(http);

        expect(http.reads('tv/1100'), hasLength(1));
        expect(http.reads('auth/me'), hasLength(1));
        expect(http.writes, isEmpty);
      },
    );
  });

  group('the recorded movie of Seerr 3.5.2', () {
    test('lists the failed request of the 4K version to its manager', () async {
      final standing = await _standing(_server(), _movie);

      final request = standing.requests.single;
      expect(request.is4k, isTrue);
      expect(request.status, RequestStatus.failed);
      expect(request.requestedBy.id, 1);
      expect(standing.seasons, isEmpty);
    });

    test('keeps the request of another account from a member', () async {
      final standing = await _standing(_server(me: 'auth_me_member'), _movie);

      expect(standing.requests, isEmpty);
      expect(standing.viewerKnown, isTrue);
      expect(standing.seesEveryone, isFalse);
    });

    test('keeps every request when the account cannot be read', () async {
      final http = _server()
        ..set('GET api/v1/auth/me', unsent(const Unreachable()));

      final standing = await _standing(http, _movie);

      expect(standing.requests, isEmpty);
      expect(standing.viewerKnown, isFalse);
    });
  });

  group('a copy of the recorded series with the seasons edited', () {
    test('tells each state of a season apart', () async {
      final standing = await _standing(
        _server(
          series: _edited(
            seasons: [
              {'seasonNumber': 1, 'status': 5, 'status4k': 4},
              {'seasonNumber': 2, 'status': 3, 'status4k': 2},
            ],
            requests: const [],
          ),
        ),
      );

      expect(_season(standing, 1).standard.state, SeasonState.available);
      expect(_season(standing, 1).fourK.state, SeasonState.partial);
      expect(_season(standing, 2).standard.state, SeasonState.processing);
      expect(_season(standing, 2).fourK.state, SeasonState.waiting);
    });

    test('takes an approved request for a season being processed', () async {
      final standing = await _standing(
        _server(
          series: _edited(
            seasons: const [],
            requests: [
              _request(3, 2, seasons: [1, 2]),
            ],
          ),
        ),
      );

      expect(_season(standing, 1).standard.state, SeasonState.processing);
    });

    test('shows a failed request and leaves a declined one out', () async {
      final standing = await _standing(
        _server(
          series: _edited(
            seasons: const [],
            requests: [
              _request(3, 4, seasons: [1]),
              _request(4, 3, seasons: [2]),
            ],
          ),
        ),
      );

      expect(_season(standing, 1).standard.state, SeasonState.failed);
      expect(_season(standing, 2).standard.state, SeasonState.notRequested);
      expect(_season(standing, 2).standard.requesters, isEmpty);
    });

    test('keeps the variants apart', () async {
      final standing = await _standing(
        _server(
          series: _edited(
            seasons: const [],
            requests: [
              _request(3, 1, is4k: true, seasons: [2], name: 'Grace'),
            ],
          ),
        ),
      );

      expect(_season(standing, 2).standard.state, SeasonState.notRequested);
      expect(_season(standing, 2).fourK.state, SeasonState.waiting);
      expect(_season(standing, 2).fourK.requesters, ['Grace']);
      expect(_season(standing, 2).standard.requesters, isEmpty);
    });

    test('leaves another account out of the names but not the state', () async {
      final standing = await _standing(
        _server(
          me: 'auth_me_member',
          series: _edited(
            seasons: const [],
            requests: [
              _request(3, 1, by: 7, name: 'Grace', seasons: [1]),
            ],
          ),
        ),
      );

      expect(_season(standing, 1).standard.state, SeasonState.waiting);
      expect(_season(standing, 1).standard.requesters, isEmpty);
      expect(standing.requests, isEmpty);
    });

    test('names the requesters of a season once each, newest first', () async {
      final standing = await _standing(
        _server(
          series: _edited(
            seasons: const [],
            requests: [
              _request(3, 5, by: 2, name: 'Ada', seasons: [1]),
              _request(4, 1, by: 3, name: 'Grace', seasons: [1]),
              _request(5, 1, by: 3, name: 'Grace', seasons: [1]),
            ],
          ),
        ),
      );

      expect(_season(standing, 1).standard.requesters, ['Grace', 'Ada']);
      expect([for (final request in standing.requests) request.id], [5, 4, 3]);
    });

    test(
      'says a removed season is removed on Jellyseerr and not on Overseerr',
      () async {
        Future<SeasonState> removed(Product product) async => _season(
          await _standing(
            _server(
              product: product,
              series: _edited(
                seasons: [
                  {'seasonNumber': 1, 'status': 7, 'status4k': 1},
                ],
                requests: const [],
              ),
            ),
          ),
          1,
        ).standard.state;

        expect(await removed(Product.jellyseerr), SeasonState.removed);
        expect(await removed(Product.overseerr), SeasonState.notRequested);
      },
    );

    test('leaves out a season without episodes', () async {
      final series = _edited(requests: const []);
      series['seasons'] = [
        {'seasonNumber': 1, 'episodeCount': 8},
        {'seasonNumber': 2, 'episodeCount': 0},
      ];

      final standing = await _standing(_server(series: series));

      expect(standing.seasons.map((season) => season.number), [1]);
    });

    test(
      'is a series nobody requested where the server has no record',
      () async {
        final series = {...recorded('tv'), 'mediaInfo': null};

        final standing = await _standing(_server(series: series));

        expect(standing.requests, isEmpty);
        expect(_season(standing, 1).standard.state, SeasonState.notRequested);
      },
    );
  });

  group('the episodes of a season', () {
    test(
      'are read from the recorded answer without any availability',
      () async {
        final http = _server()
          ..set('GET api/v1/tv/1100/season/1', ok(fixture('tv_season')));

        final season = valueOf(
          await SeerrSeasonAdapter(contextOf(http)).episodes(1100, 1),
        );

        expect(season.number, 1);
        expect(season.episodes.map((episode) => episode.number), [1, 2]);
        expect(season.episodes.first.name, 'redacted-105');
        expect(season.episodes.first.airDate, DateTime(2005, 9, 19));
        expect(season.episodes.first.overview, 'redacted-106');
        expect(http.reads('tv/1100/season/1'), hasLength(1));
        expect(http.writes, isEmpty);
      },
    );

    test('say so when the answer cannot be read', () async {
      final http = _server()
        ..set('GET api/v1/tv/1100/season/1', json(['not an object']));

      final answer = await SeerrSeasonAdapter(contextOf(http))
          .episodes(1100, 1);

      expect(failureOf(answer), isA<MalformedResponse>());
    });

    test(
      'are told apart from a server that does not know the season',
      () async {
        final http = _server()
          ..set('GET api/v1/tv/1100/season/9', answered(500, '{}'));

        final answer = await SeerrSeasonAdapter(contextOf(http))
            .episodes(1100, 9);

        expect(failureOf(answer), isA<ServerError>());
      },
    );
  });
}
