import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _versions = ['4.0.0.748', '4.0.20.3014', '5.0.0.3041'];
const _root = '/redacted/300';
const _matched = 'redacted-1 (2006)';
const _held = 'redacted-28';

Object? _fixture(String version, String name) =>
    jsonDecode(File('test/fixtures/$version/$name.json').readAsStringSync());

Harness _harness(String version) {
  final harness = Harness();
  harness.server.rootFolders
    ..clear()
    ..addAll(
      (_fixture(version, 'rootfolder_unmapped')! as List<Object?>)
          .cast<Map<String, Object?>>(),
    );
  return harness;
}

ExistingImport _import(Harness harness) {
  final lookup = harness.lookup;
  expect(lookup, isA<ExistingImport>());
  return lookup as ExistingImport;
}

AddChoices _choices(Harness harness, {bool searchNow = false}) => AddChoices(
  rootFolderId: harness.server.rootFolders.first['id']! as int,
  qualityProfileId: harness.server.qualityProfiles.first['id']! as int,
  monitorOptionId: 'all',
  searchNow: searchNow,
  seriesType: SeriesType.standard,
  seasonFolder: true,
);

Future<AddCandidate> _candidate(Harness harness, String term) async =>
    (await ok(harness.lookup.lookup(term))).single;

Map<String, Object?> _posted(Harness harness) {
  final request = harness.server.writes.single;
  expect(request.method, HttpMethod.post);
  expect(request.path, 'api/v3/series');
  return jsonDecode(jsonEncode((request.body! as JsonBody).value))
      as Map<String, Object?>;
}

void main() {
  for (final version in _versions) {
    group('on Sonarr $version', () {
      test('the unmapped folders of each root folder', () async {
        final harness = _harness(version);

        final roots = await ok(_import(harness).importRoots());

        final root = roots.single;
        expect(root.path, _root);
        expect(root.accessible, isTrue);
        expect(root.freeSpace, isNotNull);
        expect(
          root.folders.map((f) => f.name),
          contains(_matched),
          reason: 'by name, as Sonarr lists them',
        );
        for (final folder in root.folders) {
          expect(folder.path, '$_root/${folder.name}');
          expect(folder.relativePath, folder.name);
        }
        expect(harness.server.writes, isEmpty);
        expect(harness.server.requests.map((r) => r.path), [
          'api/v3/rootfolder',
        ]);
      });

      test('a folder is matched by looking its name up', () async {
        final harness = _harness(version);
        final root = (await ok(_import(harness).importRoots())).single;
        harness.server.requests.clear();

        final found = await ok(
          harness.lookup.lookup(
            root.folders.firstWhere((f) => f.name == _matched).name,
          ),
        );

        expect(found.single.title, 'redacted-1');
        expect(found.single.externalIds.tvdbId, 79257);
        expect(harness.server.requests.single.path, 'api/v3/series/lookup');
        expect(harness.server.writes, isEmpty);
      });

      test('adds a series that points at the folder it was found in', () async {
        final harness = _harness(version);
        final import = _import(harness);
        final root = (await ok(import.importRoots())).single;
        final folder = root.folders.firstWhere((f) => f.name == _matched);
        final candidate = await _candidate(harness, folder.name);
        harness.server.requests.clear();

        final ref = await ok(
          import.addExisting(candidate, _choices(harness), folder),
        );

        expect(ref.remoteId, FakeSonarr.addedId);
        final sent = _posted(harness);
        expect(sent['path'], '$_root/$_matched');
        expect(sent['rootFolderPath'], _root);
        expect(sent['tvdbId'], 79257);
        expect(sent['monitored'], isTrue);
        expect(sent['seasonFolder'], isTrue);
        expect(sent['seriesType'], 'standard');
        expect(sent['qualityProfileId'], isNotNull);
        expect(sent['addOptions'], {
          'monitor': 'all',
          'searchForMissingEpisodes': false,
          'searchForCutoffUnmetEpisodes': false,
        });
        expect(
          harness.server.requests.map((r) => '${r.method.name} ${r.path}'),
          ['get api/v3/rootfolder', 'post api/v3/series'],
        );
      });

      test('the folder leaves the list once it is a series', () async {
        final harness = _harness(version);
        final import = _import(harness);
        final root = (await ok(import.importRoots())).single;
        final folder = root.folders.firstWhere((f) => f.name == _matched);
        final candidate = await _candidate(harness, folder.name);
        await ok(import.addExisting(candidate, _choices(harness), folder));

        final after = (await ok(import.importRoots())).single;

        expect(after.folders.map((f) => f.name), isNot(contains(_matched)));
      });

      test(
        'a path the server does not list as unmapped is never sent',
        () async {
          final harness = _harness(version);
          final import = _import(harness);
          final candidate = await _candidate(harness, _matched);
          harness.server.requests.clear();

          for (final path in ['/elsewhere/folder', '$_root/not-listed']) {
            final result = await import.addExisting(
              candidate,
              _choices(harness),
              UnmappedFolder(name: 'x', path: path, relativePath: 'x'),
            );

            expect(result, isA<Err<ItemRef, ServiceFailure>>());
            expect(
              (result as Err<ItemRef, ServiceFailure>).error,
              isA<Conflict>(),
            );
          }
          expect(harness.server.writes, isEmpty);
        },
      );

      test(
        'a root folder that is not on the server is refused unsent',
        () async {
          final harness = _harness(version);
          final import = _import(harness);
          final root = (await ok(import.importRoots())).single;
          final candidate = await _candidate(harness, _matched);
          harness.server.requests.clear();
          final choices = AddChoices(
            rootFolderId: 99,
            qualityProfileId: 1,
            monitorOptionId: 'all',
            searchNow: false,
          );

          final result = await import.addExisting(
            candidate,
            choices,
            root.folders.first,
          );

          expect(result, isA<Err<ItemRef, ServiceFailure>>());
          expect(harness.server.writes, isEmpty);
        },
      );

      test(
        'a folder already used by a series is refused by the server',
        () async {
          final harness = _harness(version);
          final import = _import(harness);
          final root = (await ok(import.importRoots())).single;
          final folder = root.folders.firstWhere((f) => f.name == _matched);
          final candidate = await _candidate(harness, folder.name);
          harness.server.addAnswer = FakeSonarr.body(
            jsonEncode(_fixture(version, 'series_add_path_taken')),
            status: 400,
            write: true,
          );

          final result = await import.addExisting(
            candidate,
            _choices(harness),
            folder,
          );

          expect(result, isA<Err<ItemRef, ServiceFailure>>());
          final failure = (result as Err<ItemRef, ServiceFailure>).error;
          expect(failure, isA<Validation>());
          expect((failure as Validation).messages, ['redacted-1']);
        },
      );
    });
  }

  test('a series that is already in the library is not added again', () async {
    final harness = _harness('4.0.20.3014');
    final import = _import(harness);
    harness.server.rootFolders.first['unmappedFolders'] = [
      {'name': _held, 'path': '$_root/$_held', 'relativePath': _held},
    ];
    final root = (await ok(import.importRoots())).single;
    final candidate = await _candidate(harness, _held);
    harness.server.requests.clear();

    expect(candidate.existingRefs, isNotEmpty);
    final result = await import.addExisting(
      candidate,
      _choices(harness),
      root.folders.single,
    );

    expect((result as Err<ItemRef, ServiceFailure>).error, isA<Conflict>());
    expect(harness.server.writes, isEmpty);
  });

  test('the server saying the series exists reads as a conflict', () async {
    final harness = _harness('4.0.20.3014');
    final import = _import(harness);
    final root = (await ok(import.importRoots())).single;
    final folder = root.folders.firstWhere((f) => f.name == _matched);
    final candidate = await _candidate(harness, folder.name);
    harness.server.series.add({'tvdbId': 79257, 'id': 7});

    final result = await import.addExisting(
      candidate,
      _choices(harness),
      folder,
    );

    expect((result as Err<ItemRef, ServiceFailure>).error, isA<Conflict>());
  });

  test('a folder name nothing matches finds nothing', () async {
    final harness = _harness('4.0.20.3014');

    expect(await ok(harness.lookup.lookup('redacted-none')), isEmpty);
  });

  test('a lookup that fails is a failure, not an empty list', () async {
    final harness = _harness('4.0.20.3014');
    harness.server.goOffline();

    final result = await harness.lookup.lookup('redacted-1');

    expect(result, isA<Err<List<AddCandidate>, ServiceFailure>>());
  });

  test('a root folder record without a path is malformed', () async {
    final harness = _harness('4.0.20.3014');
    harness.server.rootFolders.first.remove('path');

    final result = await _import(harness).importRoots();

    expect(
      (result as Err<List<ImportRoot>, ServiceFailure>).error,
      isA<MalformedResponse>(),
    );
  });

  test('a root folder without unmapped folders lists none', () async {
    final harness = Harness();

    final roots = await ok(_import(harness).importRoots());

    expect(roots.every((root) => root.folders.isEmpty), isTrue);
  });
}
