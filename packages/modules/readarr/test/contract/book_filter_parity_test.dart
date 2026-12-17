import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/src/models/library_record.dart';
import 'package:readarr/src/screens/book_filter.dart';

import 'support.dart';

final _now = DateTime.utc(2026, 12, 17);

Map<String, Object?> _record({
  required bool monitored,
  required bool file,
  required int bookCount,
  required DateTime? released,
}) => {
  'title': 'Title',
  'monitored': monitored,
  'releaseDate': ?released?.toIso8601String(),
  'statistics': {'bookFileCount': file ? 1 : 0, 'bookCount': bookCount},
};

void main() {
  final releases = <String, DateTime?>{
    'before': _now.subtract(const Duration(days: 1)),
    'on': _now,
    'after': _now.add(const Duration(days: 1)),
    'none': null,
  };

  for (final monitored in [true, false]) {
    for (final file in [true, false]) {
      for (final bookCount in [0, 1]) {
        for (final MapEntry(key: name, value: released) in releases.entries) {
          for (final queue in QueueEffect.values) {
            test('the row and the filter agree: monitored $monitored, '
                'file $file, bookCount $bookCount, release $name, queue '
                '${queue.name}', () {
              final record = _record(
                monitored: monitored,
                file: file,
                bookCount: bookCount,
                released: released,
              );
              final state = bookState(record, queue: queue, now: _now);
              final quiet = bookState(
                record,
                queue: QueueEffect.none,
                now: _now,
              );
              final book = readBook(
                record,
                ref: bookRef(1),
                author: authorRef(1),
                authorName: null,
                state: state,
              );

              final missing = bookIsMissing(book, now: _now);

              expect(missing, quiet == ItemState.missing);
              if (queue == QueueEffect.none) {
                expect(missing, state == ItemState.missing);
              }
              expect(
                state == ItemState.unreleased,
                queue == QueueEffect.none && monitored && !file && !missing,
              );
            });
          }
        }
      }
    }
  }
}
