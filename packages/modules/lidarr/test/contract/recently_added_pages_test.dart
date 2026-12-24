import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _versions = ['3.1.6.5079', '2.0.7.3849'];

typedef _Wire = Map<String, Object?>;

class _Track {
  const _Track(this.album, this.at);

  final int album;
  final DateTime at;
}

_Wire _recordedImport(String version) {
  final page =
      jsonDecode(
            File('test/fixtures/$version/overview_history_imports.json')
                .readAsStringSync(),
          )!
          as _Wire;
  return (page['records']! as List<Object?>).first! as _Wire;
}

List<_Wire> _editedCopies(String version, List<_Track> tracks) {
  final recorded = _recordedImport(version);
  return [
    for (final (index, track) in tracks.indexed)
      (jsonDecode(jsonEncode(recorded))! as _Wire)
        ..['id'] = 1000 + index
        ..['albumId'] = track.album
        ..['trackId'] = 5000 + index
        ..['date'] = track.at.toUtc().toIso8601String()
        ..['album'] = {
          ...(recorded['album']! as _Wire),
          'id': track.album,
          'title': 'Album ${track.album}',
        },
  ];
}

List<_Track> _imports({
  required int albums,
  required int tracksEach,
  required DateTime newest,
  Duration step = const Duration(minutes: 1),
}) => [
  for (var album = 1; album <= albums; album++)
    for (var track = 0; track < tracksEach; track++)
      _Track(album, newest.subtract(step * ((album - 1) * tracksEach + track))),
];

class _PagedLidarr extends FakeLidarr {
  _PagedLidarr(this.rows, {this.failFromPage});

  final List<_Wire> rows;
  final int? failFromPage;

  List<int> get pagesAsked => [
    for (final request in requests)
      if (request.path == 'api/v1/history')
        int.parse(request.query['page']!.single),
  ];

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (request.path != 'api/v1/history') return super.send(request);
    requests.add(request);
    final page = int.parse(request.query['page']!.single);
    final size = int.parse(request.query['pageSize']!.single);
    final from = failFromPage;
    if (from != null && page >= from) {
      return FakeLidarr.body('{"message":"boom"}', status: 500);
    }
    return FakeLidarr.body(
      jsonEncode({
        'page': page,
        'pageSize': size,
        'totalRecords': rows.length,
        'records': rows.skip((page - 1) * size).take(size).toList(),
      }),
    );
  }
}

Future<(_PagedLidarr, List<ImportedItem>)> _read(
  String version,
  List<_Track> tracks, {
  int? failFromPage,
}) async {
  final server = _PagedLidarr(
    _editedCopies(version, tracks),
    failFromPage: failFromPage,
  );
  final items = await ok(
    Harness(server: server, version: version).calendar.recentlyAdded(),
  );
  return (server, items);
}

void main() {
  final now = DateTime.now().toUtc();

  for (final version in _versions) {
    group('recently added over many pages, Lidarr $version', () {
      test('edited copy of a recorded fixture: ten albums of twelve tracks '
          'are found in three pages', () async {
        final (server, items) = await _read(
          version,
          _imports(albums: 14, tracksEach: 12, newest: now),
        );

        expect(items, hasLength(13));
        expect(items.take(10).map((item) => item.itemRef), [
          for (var id = 1; id <= 10; id++) albumRef(id),
        ]);
        expect(server.pagesAsked, [1, 2, 3]);
        expect(server.writes, isEmpty);
        expect((items as RecentImports).coverage, ImportCoverage.complete);
      });

      test('edited copy of a recorded fixture: one page of 50 tracks is '
          'only four albums and stays so when the history ends', () async {
        final (server, items) = await _read(
          version,
          _imports(albums: 4, tracksEach: 12, newest: now),
        );

        expect(items, hasLength(4));
        expect(server.pagesAsked, [1]);
        expect((items as RecentImports).coverage, ImportCoverage.complete);
      });

      test('edited copy of a recorded fixture: stops at five requests and '
          'says the list is cut short', () async {
        final (server, items) = await _read(
          version,
          _imports(albums: 6, tracksEach: 50, newest: now),
        );

        expect(server.pagesAsked, [1, 2, 3, 4, 5]);
        expect(items, hasLength(5));
        final recent = items as RecentImports;
        expect(recent.coverage, ImportCoverage.capped);
        expect(recent.interruption, isNull);
        expect(recent.partial, isTrue);
      });

      test('edited copy of a recorded fixture: stops once an event is '
          'older than seven days', () async {
        final (server, items) = await _read(
          version,
          _imports(
            albums: 6,
            tracksEach: 20,
            newest: now,
            step: const Duration(hours: 3),
          ),
        );

        expect(server.pagesAsked, [1, 2]);
        expect((items as RecentImports).coverage, ImportCoverage.complete);
        expect(items.length, lessThan(10));
      });

      test('edited copy of a recorded fixture: an album imported ten days ago '
          'is not the read\'s business, the read stops at seven days and '
          'says complete', () async {
        final (server, items) = await _read(version, [
          ..._imports(albums: 3, tracksEach: 2, newest: now),
          _Track(9, now.subtract(const Duration(days: 10))),
        ]);

        expect(server.pagesAsked, [1]);
        final recent = items as RecentImports;
        expect(recent.coverage, ImportCoverage.complete);
        final newest = items
            .map((item) => item.importedAt)
            .reduce((a, b) => a.isAfter(b) ? a : b);
        expect(now.difference(newest.toUtc()).inDays, lessThan(7));
        final oldest = items
            .map((item) => item.importedAt)
            .reduce((a, b) => a.isBefore(b) ? a : b);
        expect(now.difference(oldest.toUtc()).inDays, 10);
      });

      test('edited copy of a recorded fixture: a failed second page keeps '
          'the albums of the first and says so', () async {
        final (server, items) = await _read(
          version,
          _imports(albums: 14, tracksEach: 12, newest: now),
          failFromPage: 2,
        );

        expect(server.pagesAsked, [1, 2]);
        expect(items.map((item) => item.itemRef), [
          albumRef(1),
          albumRef(2),
          albumRef(3),
          albumRef(4),
          albumRef(5),
        ]);
        final recent = items as RecentImports;
        expect(recent.coverage, ImportCoverage.interrupted);
        expect(recent.interruption, isA<ServerError>());
      });

      test('edited copy of a recorded fixture: a failed first page is a '
          'failure, never an empty list', () async {
        final server = _PagedLidarr(
          _editedCopies(
            version,
            _imports(albums: 3, tracksEach: 12, newest: now),
          ),
          failFromPage: 1,
        );

        final result = await Harness(
          server: server,
          version: version,
        ).calendar.recentlyAdded();

        expect(result, isA<Err<List<ImportedItem>, ServiceFailure>>());
        expect(server.pagesAsked, [1]);
      });

      test('edited copy of a recorded fixture: a record without a date on the '
          'first page is a malformed answer, not a throw', () async {
        final rows = _editedCopies(
          version,
          _imports(albums: 14, tracksEach: 12, newest: now),
        );
        rows[3]['date'] = 'garbage';
        final server = _PagedLidarr(rows);

        final result = await Harness(
          server: server,
          version: version,
        ).calendar.recentlyAdded();

        expect(
          (result as Err<List<ImportedItem>, ServiceFailure>).error,
          isA<MalformedResponse>(),
        );
        expect(server.pagesAsked, [1]);
      });

      test('edited copy of a recorded fixture: a record without a date on a '
          'later page keeps the first page and says so', () async {
        final rows = _editedCopies(
          version,
          _imports(albums: 14, tracksEach: 12, newest: now),
        );
        rows[60]['date'] = 'garbage';
        final server = _PagedLidarr(rows);

        final items = await ok(
          Harness(server: server, version: version).calendar.recentlyAdded(),
        );

        final recent = items as RecentImports;
        expect(recent.coverage, ImportCoverage.interrupted);
        expect(recent.interruption, isA<MalformedResponse>());
        expect(items, hasLength(5));
        expect(server.pagesAsked, [1, 2]);
      });

      test('edited copy of a recorded fixture: an album split across pages '
          'is one tile with its newest import', () async {
        final tracks = [
          ..._imports(albums: 2, tracksEach: 30, newest: now),
          _Track(1, now.subtract(const Duration(hours: 5))),
          _Track(3, now.subtract(const Duration(hours: 6))),
        ];
        final newestOfOne = now;

        final (server, items) = await _read(version, tracks);

        expect(server.pagesAsked, [1, 2]);
        expect(items.map((item) => item.itemRef), [
          albumRef(1),
          albumRef(2),
          albumRef(3),
        ]);
        expect(
          items.first.importedAt.difference(newestOfOne).abs(),
          lessThan(const Duration(seconds: 1)),
        );
        final times = items.map((item) => item.importedAt).toList();
        expect([...times]..sort((a, b) => b.compareTo(a)), times);
      });
    });
  }
}
