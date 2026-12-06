import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/radarr_module.dart';

import 'library_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

const _listsPath = 'api/v3/importlist';
const _profilesPath = 'api/v3/qualityprofile';

List<Map<String, Object?>> _raw(String version, String name) =>
    (jsonDecode(
              File('test/fixtures/versions/$version/$name.json')
                  .readAsStringSync(),
            )!
            as List<Object?>)
        .cast<Map<String, Object?>>();

class _Server extends FakeRadarr {
  _Server(this.lists, {this.profiles = const []});

  final Object? Function() lists;
  List<Map<String, Object?>> profiles;
  Result<ServiceResponse, HttpError>? profilesAnswer;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    if (request.method != HttpMethod.get) fail('a write: ${request.path}');
    if (down case final answer?) return answer;
    return switch (request.path) {
      _listsPath => jsonAnswer(lists()),
      _profilesPath => profilesAnswer ?? jsonAnswer(profiles),
      _ => fail('unexpected read ${request.path}'),
    };
  }
}

class _Harness extends Harness {
  _Harness(_Server super.server);

  _Server get radarr => server as _Server;

  ImportLists get lists {
    final lookup = RadarrModule().capability<LookupProvider>(context);
    expect(lookup, isA<ImportLists>());
    return lookup! as ImportLists;
  }
}

_Harness _harness(
  Object? Function() lists, {
  List<Map<String, Object?>> profiles = const [],
}) => _Harness(_Server(lists, profiles: profiles));

void main() {
  for (final version in _versions) {
    group('Radarr $version', () {
      _Harness recorded() => _harness(
        () => _raw(version, 'importlist'),
        profiles: _raw(version, 'qualityprofile'),
      );

      test('a list gives its name, kind and what it does', () async {
        final lists = await succeed(recorded().lists.importLists());

        expect(lists, hasLength(2));
        final tmdb = lists.singleWhere(
          (list) => list.name == 'Popular on TMDb',
        );
        expect(tmdb.implementation, 'TMDb Popular');
        expect(tmdb.kind, ImportListKind.tmdb);
        expect(tmdb.enabled, isTrue);
        expect(tmdb.addsAutomatically, isTrue);
        expect(tmdb.searchesForMissing, isTrue);
        expect(tmdb.monitor?.id, 'movieAndCollection');
        expect(tmdb.qualityProfile, 'Any');
        expect(tmdb.rootFolder, '/movies');
        expect(tmdb.seasonFolders, isNull);
        expect(tmdb.seriesType, isNull);
        final steven = lists.singleWhere(
          (list) => list.name == 'Stevenlu picks',
        );
        expect(steven.implementation, 'StevenLu List');
        expect(steven.kind, ImportListKind.other);
        expect(steven.enabled, isFalse);
        expect(steven.addsAutomatically, isFalse);
        expect(steven.searchesForMissing, isTrue);
        expect(steven.monitor?.id, 'none');
        expect({for (final list in lists) list.id}, hasLength(2));
      });

      test('reads importlist and qualityprofile, with no parameter', () async {
        final harness = recorded();

        await succeed(harness.lists.importLists());

        final requests = harness.radarr.requests;
        expect(
          {for (final request in requests) request.path},
          {_listsPath, _profilesPath},
        );
        expect(requests, hasLength(2));
        for (final request in requests) {
          expect(request.method, HttpMethod.get);
          expect(request.query, isEmpty);
        }
      });

      test('no list at all is an empty answer', () async {
        final harness = _harness(() => const <Object?>[]);

        expect(await succeed(harness.lists.importLists()), isEmpty);
      });
    });
  }

  group('an odd list', () {
    Map<String, Object?> base() => {..._raw('7.0.3.10918', 'importlist').first};

    Future<ImportList> only(
      Map<String, Object?> record, {
      List<Map<String, Object?>>? profiles,
    }) async {
      final harness = _harness(
        () => [record],
        profiles: profiles ?? _raw('7.0.3.10918', 'qualityprofile'),
      );
      return (await succeed(harness.lists.importLists())).single;
    }

    test('with a kind or monitor choice that is new is still shown', () async {
      final list = await only({
        ...base(),
        'listType': 'something-new',
        'monitor': 'something-new',
      });

      expect(list.kind, ImportListKind.unknown);
      expect(list.monitor, isNull);
    });

    test('with no implementation name has none', () async {
      final record = base()..remove('implementationName');

      expect((await only(record)).implementation, isNull);
    });

    test('with no root folder has none', () async {
      final record = base()..remove('rootFolderPath');

      expect((await only(record)).rootFolder, isNull);
    });

    test(
      'with a profile the server does not list has no profile name',
      () async {
        final record = {...base(), 'qualityProfileId': 99};

        expect((await only(record)).qualityProfile, isNull);
      },
    );

    test('with no profile id has no profile name', () async {
      final record = base()..remove('qualityProfileId');

      expect((await only(record)).qualityProfile, isNull);
    });

    test('with no enabled flag is not taken as enabled', () async {
      final record = base()..remove('enabled');

      expect((await only(record)).enabled, isFalse);
    });

    test('is still listed when the profiles cannot be read', () async {
      final harness = _harness(() => [base()]);
      harness.radarr.profilesAnswer = failedAnswer(
        const Unreachable(),
        status: 500,
      );

      final lists = await succeed(harness.lists.importLists());

      expect(lists.single.name, 'Popular on TMDb');
      expect(lists.single.qualityProfile, isNull);
    });
  });

  group('a bad answer', () {
    test('without an id is malformed', () async {
      final harness = _harness(
        () => [
          {..._raw('7.0.3.10918', 'importlist').first}..remove('id'),
        ],
      );

      final result = await harness.lists.importLists();

      expect(result, isA<Err<List<ImportList>, ServiceFailure>>());
      expect((result as Err).error, isA<MalformedResponse>());
    });

    test('without a name is malformed', () async {
      final harness = _harness(
        () => [
          {..._raw('7.0.3.10918', 'importlist').first}..remove('name'),
        ],
      );

      final result = await harness.lists.importLists();

      expect((result as Err).error, isA<MalformedResponse>());
    });

    test('that is not a list is malformed', () async {
      final harness = _harness(() => {'error': 'x'});

      final result = await harness.lists.importLists();

      expect((result as Err).error, isA<MalformedResponse>());
    });

    test('from an unreachable server is unreachable', () async {
      final harness = _harness(() => const <Object?>[]);
      harness.radarr.down = failedAnswer(const Unreachable());

      final result = await harness.lists.importLists();

      expect((result as Err).error, isA<Unreachable>());
    });
  });
}
