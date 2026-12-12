import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/src/adapters/destinations.dart';
import 'package:seerr/src/adapters/requests.dart';

import 'support.dart';

FakeSeerr _radarr({List<Map<String, Object?>>? listed}) {
  return FakeSeerr()
    ..set(
      'GET api/v1/service/radarr',
      json(listed ?? jsonList('service_radarr')),
    )
    ..set('GET api/v1/service/radarr/0', ok(fixture('service_radarr_server')))
    ..set(
      'GET api/v1/service/radarr/1',
      ok(fixture('service_radarr_4k_server')),
    );
}

FakeSeerr _sonarr() => FakeSeerr()
  ..set('GET api/v1/service/sonarr', ok(fixture('service_sonarr')))
  ..set('GET api/v1/service/sonarr/0', ok(fixture('service_sonarr_server')));

Future<List<DestinationServer>> _servers(
  FakeSeerr http, {
  DiscoveryMediaType type = DiscoveryMediaType.movie,
  bool is4k = false,
}) async => valueOf(
  await SeerrDestinationAdapter(contextOf(http)).servers(type, is4k: is4k),
);

SeerrRequestAdapter _adapter(FakeSeerr http) =>
    requests(http) as SeerrRequestAdapter;

List<Map<String, Object?>> jsonList(String name) => [
  for (final entry in jsonDecode(fixture(name)) as List<Object?>)
    entry! as Map<String, Object?>,
];

void main() {
  group('the servers a movie can go to', () {
    test('are read by name with their quality profiles', () async {
      final http = _radarr();

      final servers = await _servers(http);

      final wire = recorded('service_radarr_server');
      final server = wire['server']! as Map<String, Object?>;
      expect(servers, hasLength(1));
      expect(servers.single.id, server['id']);
      expect(servers.single.name, server['name']);
      expect(servers.single.isDefault, server['isDefault']);
      expect(servers.single.defaultProfileId, server['activeProfileId']);
      expect(
        [
          for (final profile in servers.single.profiles)
            (profile.id, profile.name),
        ],
        [
          for (final profile in wire['profiles']! as List<Object?>)
            (
              (profile! as Map<String, Object?>)['id'],
              (profile as Map<String, Object?>)['name'],
            ),
        ],
      );
      expect(servers.single.defaultProfileName, isNotNull);
    });

    test('reads nothing but the two lists and never writes', () async {
      final http = _radarr();

      await _servers(http);

      expect(http.writes, isEmpty);
      expect(
        [for (final request in http.requests) request.path],
        ['api/v1/service/radarr', 'api/v1/service/radarr/0'],
      );
    });

    test('are the 4K ones when 4K is asked for', () async {
      final http = _radarr();

      final servers = await _servers(http, is4k: true);

      expect(servers.map((server) => server.id), [1]);
      expect(http.reads('service/radarr/0'), isEmpty);
    });

    test('of a series are those of Sonarr', () async {
      final http = _sonarr();

      final servers = await _servers(http, type: DiscoveryMediaType.series);

      final wire = recorded('service_sonarr_server');
      expect(servers.single.id, (wire['server']! as Map)['id']);
      expect(
        servers.single.profiles,
        hasLength((wire['profiles']! as List).length),
      );
      expect(http.reads('service/radarr'), isEmpty);
    });

    test('are none where Seerr has no server of that kind', () async {
      final http = _sonarr();

      expect(
        await _servers(http, type: DiscoveryMediaType.series, is4k: true),
        isEmpty,
      );
      expect(http.reads('service/sonarr/0'), isEmpty);
    });

    test(
      'include a second server, from an edited copy of the recorded list',
      () async {
        final recorded = jsonList('service_radarr');
        final second = {
          ...recorded.first,
          'id': 7,
          'name': 'Another',
          'isDefault': false,
        };
        final http = _radarr(listed: [recorded.first, second])
          ..set(
            'GET api/v1/service/radarr/7',
            ok(fixture('service_radarr_server')),
          );

        final servers = await _servers(http);

        expect(servers.map((server) => server.id), [0, 7]);
        expect(servers.map((server) => server.isDefault), [true, false]);
        expect(servers.last.name, 'Another');
      },
    );

    test('fail as a whole where one server cannot list its profiles', () async {
      final http = _radarr()
        ..set(
          'GET api/v1/service/radarr/0',
          answered(500, fixture('service_unreadable')),
        );

      final result = await SeerrDestinationAdapter(contextOf(http))
          .servers(DiscoveryMediaType.movie, is4k: false);

      expect(failureOf(result), isA<ServerError>());
    });

    test('fail where Seerr does not know the server', () async {
      final http = _radarr()
        ..set(
          'GET api/v1/service/radarr/0',
          answered(404, fixture('service_missing')),
        );

      final result = await SeerrDestinationAdapter(contextOf(http))
          .servers(DiscoveryMediaType.movie, is4k: false);

      expect(failureOf(result), isA<NotFound>());
    });

    test('fail where the list is not what Seerr sends', () async {
      final http = _radarr(
        listed: [
          {'id': 'zero', 'name': 'x'},
        ],
      );

      final result = await SeerrDestinationAdapter(contextOf(http))
          .servers(DiscoveryMediaType.movie, is4k: false);

      expect(failureOf(result), isA<MalformedResponse>());
    });
  });

  group('a request with a destination', () {
    FakeSeerr server(String name) =>
        FakeSeerr()..set('POST api/v1/request', answered(201, fixture(name)));

    test('names the server and the profile chosen', () async {
      final http = server('request_created_chosen');
      final wire = recorded('request_created_chosen');

      final made = valueOf(
        await _adapter(http).request(
          title(tmdbId: 603, mediaId: null),
          is4k: false,
          destination: Destination(
            serverId: wire['serverId']! as int,
            profileId: wire['profileId']! as int,
          ),
        ),
      );

      expect(sent(http.writes.single), {
        'mediaType': 'movie',
        'mediaId': 603,
        'is4k': false,
        'serverId': wire['serverId'],
        'profileId': wire['profileId'],
      });
      expect(made.status, RequestStatus.approved);
    });

    test('may name the server alone', () async {
      final http = server('request_created_chosen_4k');

      valueOf(
        await _adapter(http).request(
          title(tmdbId: 155, mediaId: null),
          is4k: true,
          destination: const Destination(serverId: 1),
        ),
      );

      final body = sent(http.writes.single);
      expect(body['serverId'], 1);
      expect(body.containsKey('profileId'), isFalse);
    });

    test('sends a series to Sonarr with its season and profile', () async {
      final http = server('request_created_chosen_tv');

      valueOf(
        await _adapter(http).request(
          title(tmdbId: 1396, type: DiscoveryMediaType.series, mediaId: null),
          is4k: false,
          seasons: [1],
          destination: const Destination(serverId: 0, profileId: 2),
        ),
      );

      final body = sent(http.writes.single);
      expect(body['mediaType'], 'tv');
      expect(body['seasons'], [1]);
      expect(body['serverId'], 0);
      expect(body['profileId'], 2);
    });

    test('sends neither where nothing was chosen', () async {
      final http = server('request_created_movie');

      valueOf(await _adapter(http).request(title(), is4k: false));

      final body = sent(http.writes.single);
      expect(body.containsKey('serverId'), isFalse);
      expect(body.containsKey('profileId'), isFalse);
    });

    test('reads the choice a member made as ignored by the server', () async {
      final http = server('request_created_chosen_ignored');

      final made = valueOf(
        await _adapter(http).request(
          title(tmdbId: 27205, mediaId: null),
          is4k: false,
          destination: const Destination(serverId: 0, profileId: 2),
        ),
      );

      expect(made.status, RequestStatus.pending);
    });
  });
}
