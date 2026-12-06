import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];

List<Map<String, Object?>> _raw(String version) =>
    (jsonDecode(
              File('test/fixtures/$version/importlist.json').readAsStringSync(),
            )!
            as List<Object?>)
        .cast<Map<String, Object?>>();

class _Server extends FakeSonarr {
  _Server(this.body);

  final Object? Function() body;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    if (request.method != HttpMethod.get) fail('a write: ${request.path}');
    if (always case final answer?) return answer;
    if (request.path != 'api/v3/importlist') {
      fail('unexpected read ${request.path}');
    }
    return FakeSonarr.body(jsonEncode(body()));
  }
}

ImportLists _lists(Harness harness) {
  final lookup = harness.lookup;
  expect(lookup, isA<ImportLists>());
  return lookup as ImportLists;
}

Harness _harness(Object? Function() body) => Harness(server: _Server(body));

void main() {
  for (final version in _versions) {
    group('Sonarr $version', () {
      test('a list gives its name, kind and what it does', () async {
        final harness = _harness(() => _raw(version));

        final lists = await ok(_lists(harness).importLists());

        expect(lists, hasLength(2));
        final trakt = lists.singleWhere(
          (list) => list.name == 'Popular on Trakt',
        );
        expect(trakt.implementation, 'Trakt Popular List');
        expect(trakt.kind, ImportListKind.trakt);
        expect(trakt.addsAutomatically, isFalse);
        expect(trakt.searchesForMissing, isFalse);
        expect(trakt.seasonFolders, isFalse);
        expect(trakt.seriesType, SeriesType.standard);
        expect(trakt.monitor?.id, 'none');
        expect(trakt.rootFolder, '/tv');
        final custom = lists.singleWhere((list) => list.name == 'Weekly picks');
        expect(custom.implementation, 'Custom List');
        expect(custom.kind, ImportListKind.advanced);
        expect(custom.addsAutomatically, isTrue);
        expect(custom.monitor?.id, 'future');
        expect({for (final list in lists) list.id}, hasLength(2));
      });

      test('reads only importlist, with no parameter', () async {
        final harness = _harness(() => _raw(version));

        await ok(_lists(harness).importLists());

        final server = harness.server;
        expect(server.writes, isEmpty);
        expect(server.requests, hasLength(1));
        expect(server.requests.single.path, 'api/v3/importlist');
        expect(server.requests.single.method, HttpMethod.get);
        expect(server.requests.single.query, isEmpty);
      });

      test('no list at all is an empty answer', () async {
        final harness = _harness(() => const <Object?>[]);

        expect(await ok(_lists(harness).importLists()), isEmpty);
      });
    });
  }

  group('an odd list', () {
    Future<ImportList> only(Map<String, Object?> record) async {
      final harness = _harness(() => [record]);
      return (await ok(_lists(harness).importLists())).single;
    }

    Map<String, Object?> base() => {..._raw('4.0.20.3014').first};

    test('with a kind or series type that is new is still shown', () async {
      final list = await only({
        ...base(),
        'listType': 'something-new',
        'seriesType': 'something-new',
        'shouldMonitor': 'something-new',
      });

      expect(list.kind, ImportListKind.unknown);
      expect(list.seriesType, SeriesType.unknown);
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
  });

  group('a bad answer', () {
    test('without an id is malformed', () async {
      final harness = _harness(
        () => [
          {..._raw('4.0.20.3014').first}..remove('id'),
        ],
      );

      final result = await _lists(harness).importLists();

      expect(result, isA<Err<List<ImportList>, ServiceFailure>>());
      expect((result as Err).error, isA<MalformedResponse>());
    });

    test('without a name is malformed', () async {
      final harness = _harness(
        () => [
          {..._raw('4.0.20.3014').first}..remove('name'),
        ],
      );

      final result = await _lists(harness).importLists();

      expect((result as Err).error, isA<MalformedResponse>());
    });

    test('that is not a list is malformed', () async {
      final harness = _harness(() => {'error': 'x'});

      final result = await _lists(harness).importLists();

      expect((result as Err).error, isA<MalformedResponse>());
    });

    test('from an unreachable server is unreachable', () async {
      final harness = _harness(() => const <Object?>[]);
      (harness.server as FakeSonarr).goOffline();

      final result = await _lists(harness).importLists();

      expect((result as Err).error, isA<Unreachable>());
    });
  });
}
