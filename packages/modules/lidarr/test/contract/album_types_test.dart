import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';
import 'support.dart';

Harness _library() {
  final harness = Harness();
  harness.server.albums
    ..clear()
    ..addAll(records('album_library'));
  return harness;
}

Map<String, int> _asked(List<AlbumTypeCount> counts) => {
  for (final count in counts) count.type: count.count,
};

AlbumTypeStatistics _statistics(Harness harness) =>
    harness.library as AlbumTypeStatistics;

void main() {
  group('albums by type', () {
    test('counts every album of the library by the type it has', () async {
      final harness = _library();
      final raw = records('album_library');

      final counts = await ok(_statistics(harness).albumTypeCounts());

      final expected = <String, int>{};
      for (final record in raw) {
        expected.update(
          record['albumType']! as String,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
      expect(_asked(counts), expected);
      expect(
        counts.fold<int>(0, (sum, count) => sum + count.count),
        raw.length,
      );
      expect(expected.keys, containsAll(['Album', 'EP', 'Single']));
    });

    test('asks for the whole album list once and writes nothing', () async {
      final harness = _library();

      await ok(_statistics(harness).albumTypeCounts());

      final reads = harness.server.requests;
      expect(reads, hasLength(1));
      expect(reads.single.method, HttpMethod.get);
      expect(reads.single.path, 'api/v1/album');
      expect(reads.single.query, anyOf(isNull, isEmpty));
      expect(harness.server.writes, isEmpty);
      expect(allowList.permits(reads.single), isTrue);
    });

    test('an album with no type counts as Other', () async {
      final harness = _library();
      harness.server.albums
        ..clear()
        ..addAll([
          for (final record in records('album_library').take(3))
            {...record}..remove('albumType'),
        ]);

      final counts = await ok(_statistics(harness).albumTypeCounts());

      expect(_asked(counts), {'Other': 3});
    });

    test('a library with no album has no count', () async {
      final harness = _library();
      harness.server.albums.clear();

      expect(await ok(_statistics(harness).albumTypeCounts()), isEmpty);
    });

    test('counts the monitored and the unmonitored albums alike', () async {
      final harness = _library();
      final raw = records('album_library');
      harness.server.albums
        ..clear()
        ..addAll([
          for (final (index, record) in raw.indexed)
            {...record, 'monitored': index.isEven},
        ]);

      final counts = await ok(_statistics(harness).albumTypeCounts());

      expect(
        counts.fold<int>(0, (sum, count) => sum + count.count),
        raw.length,
      );
      expect(
        harness.server.albums.where((album) => album['monitored'] == true),
        isNotEmpty,
      );
      expect(
        harness.server.albums.where((album) => album['monitored'] == false),
        isNotEmpty,
      );
    });

    test(
      'an answer over the size the app accepts is said as too large',
      () async {
        final harness = _library();
        harness.server.overrides['album'] = const Err(
          HttpError(MalformedResponse(tooLarge: true)),
        );

        final failure = await failureOf(_statistics(harness).albumTypeCounts());

        expect(failure, isA<MalformedResponse>());
        expect((failure as MalformedResponse).tooLarge, isTrue);
        expect(harness.server.requests, hasLength(1));
      },
    );

    test('an answer that is not a list of albums is malformed', () async {
      for (final body in ['{"albums":[]}', '[1,2]', 'not json']) {
        final harness = _library();
        harness.server.overrides['album'] = FakeLidarr.body(body);

        final failure = await failureOf(_statistics(harness).albumTypeCounts());

        expect(failure, isA<MalformedResponse>(), reason: body);
        expect((failure as MalformedResponse).tooLarge, isFalse);
      }
    });

    test('counts a synthetic library of 6000 albums', () async {
      final harness = _library();
      final raw = records('album_library');
      final synthetic = [
        for (var i = 0; i < 6000; i++) {...raw[i % raw.length], 'id': i + 1},
      ];
      final body = jsonEncode(synthetic);
      harness.server.overrides['album'] = FakeLidarr.body(body);

      final watch = Stopwatch()..start();
      final counts = await ok(_statistics(harness).albumTypeCounts());
      watch.stop();

      expect(counts.fold<int>(0, (sum, count) => sum + count.count), 6000);
      expect(body.length, greaterThan(20 * 1024 * 1024));
      expect(watch.elapsed, lessThan(const Duration(minutes: 1)));
      printOnFailure('${body.length} bytes in ${watch.elapsedMilliseconds} ms');
    });

    test('says why when the server cannot be read', () async {
      final harness = _library();
      harness.server.goOffline();

      expect(
        await failureOf(_statistics(harness).albumTypeCounts()),
        isA<Unreachable>(),
      );
    });
  });
}
