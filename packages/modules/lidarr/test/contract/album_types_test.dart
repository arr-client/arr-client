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
