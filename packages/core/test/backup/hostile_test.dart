/// Files made to break the reader or to keep it busy.
library;

import 'package:core/core.dart';
import 'package:core/src/backup/backup_names.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  group('an address that cannot be parsed refuses the file', () {
    for (final url in [
      // A port too large for an integer throws while parsing, or only when it
      // is read.
      'http://a:123456789012345678901234',
      'https://:99999999999999999999',
      // A RangeError.
      'https://[v1.é  ]',
      'http://[',
      'http://a:70000',
    ]) {
      test(url, () async {
        final device = await Device.fresh();
        final file = plainFile(
          payload(
            profiles: [profileJson(1, 'Restored')],
            instances: [instanceJson(2, 'Movies', profile: 1, url: url)],
          ),
        );

        expect(await device.refusal(file), BackupProblem.invalidContent);
        expect(device.log.entries, isEmpty);
      });
    }
  });

  group('numbering names', () {
    /// That [names] are all different, ignoring case, and short enough.
    void expectUnique(List<String> names) {
      expect({
        for (final name in names) name.toLowerCase(),
      }, hasLength(names.length));
      expect(names.every((name) => name.runes.length <= 40), isTrue);
    }

    // Takes minutes if each name tries the numbers one by one from the start.
    for (final shared in [32, 35, 36]) {
      test('of many that share $shared characters does not take long', () {
        final records = [
          for (var i = 0; i < 10000; i++)
            for (var twice = 0; twice < 2; twice++)
              (
                name: '${'a' * shared}${'$i'.padLeft(40 - shared, 'b')}',
                current: null,
              ),
        ];
        final watch = Stopwatch()..start();

        final names = uniqueNames(records, const []);

        expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
        expectUnique(names);
      });
    }

    test('takes the smallest number that is free', () {
      final long = 'x' * 40;
      final records = [
        for (var i = 0; i < 12; i++) (name: long, current: null),
      ];

      final names = uniqueNames(records, ['${'x' * 36} (3)']);

      expectUnique(names);
      expect(names.take(3), [long, '${'x' * 36} (2)', '${'x' * 36} (4)']);
      expect(names.last, '${'x' * 35} (13)');
    });
  });
}
