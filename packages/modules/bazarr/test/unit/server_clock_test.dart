import 'package:bazarr/src/models/bazarr_records.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../contract/support.dart';

void main() {
  test('reads the month, day and year Bazarr printed as it printed them', () {
    expect(
      parseServerClock('11/26/26 22:07:44'),
      DateTime(2026, 11, 26, 22, 7, 44),
    );
    expect(
      parseServerClock(' 1/2/2027 3:04:05 '),
      DateTime(2027, 1, 2, 3, 4, 5),
    );
  });

  test('reads the printed day and does not shift it to another zone', () {
    final read = parseServerClock('12/31/26 23:59:59')!;

    expect(read.isUtc, isFalse);
    expect([read.year, read.month, read.day, read.hour], [2026, 12, 31, 23]);
  });

  test('leaves out anything that is not a month, day and year', () {
    for (final text in [
      null,
      '',
      'now',
      '2 minutes ago',
      '2026-12-10 07:05:33',
      '17/12/26 10:00:00',
      '12/32/26 10:00:00',
      '2/30/26 10:00:00',
      '12/16/26 24:00:00',
      '12/16/26 10:60:00',
      '12/16/26 10:00:60',
      '12/16/26 10:00',
      '12/16/26',
    ]) {
      expect(parseServerClock(text), isNull, reason: '$text');
    }
  });

  test('every recorded history event is read or left out, never guessed', () {
    final events = [
      for (final record in records('movies_history'))
        (record, SubtitleMediaType.movie),
      for (final name in ['episodes_history', 'episodes_history_actions'])
        for (final record in records(name)) (record, SubtitleMediaType.episode),
    ];
    for (final (record, type) in events) {
      final printed = record['parsed_timestamp'];
      final read = historyRecord(record, type).when;
      if (printed is! String) {
        expect(read, isNull);
        continue;
      }
      final parts = printed.split(RegExp('[/ :]'));
      expect(read, isNotNull, reason: printed);
      expect(read!.month, int.parse(parts[0]));
      expect(read.day, int.parse(parts[1]));
      expect(read.hour, int.parse(parts[3]));
    }
  });
}
