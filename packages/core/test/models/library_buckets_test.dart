import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 7, 12);

  group('the added bucket', () {
    test('follows the age of the title', () {
      expect(addedBucket(now, now), 'last7');
      expect(addedBucket(now.subtract(const Duration(days: 6)), now), 'last7');
      expect(addedBucket(now.subtract(const Duration(days: 7)), now), 'last30');
      expect(
        addedBucket(now.subtract(const Duration(days: 29)), now),
        'last30',
      );
      expect(
        addedBucket(now.subtract(const Duration(days: 30)), now),
        'last365',
      );
      expect(
        addedBucket(now.subtract(const Duration(days: 364)), now),
        'last365',
      );
      expect(
        addedBucket(now.subtract(const Duration(days: 365)), now),
        'older',
      );
    });

    test('is nothing without a date', () {
      expect(addedBucket(null, now), isNull);
    });
  });

  group('the next airing bucket', () {
    test('follows how far ahead the episode airs', () {
      expect(nextAiringBucket(now.add(const Duration(days: 1)), now), 'next7');
      expect(nextAiringBucket(now.add(const Duration(days: 7)), now), 'next7');
      expect(nextAiringBucket(now.add(const Duration(days: 8)), now), 'next30');
      expect(
        nextAiringBucket(now.add(const Duration(days: 30)), now),
        'next30',
      );
      expect(nextAiringBucket(now.add(const Duration(days: 31)), now), 'later');
    });

    test('an overdue episode is within the week', () {
      expect(
        nextAiringBucket(now.subtract(const Duration(days: 2)), now),
        'next7',
      );
    });

    test('is nothing without a date', () {
      expect(nextAiringBucket(null, now), isNull);
    });
  });

  test('every bucket the functions give is one the sheet lists', () {
    for (var days = -400; days < 400; days++) {
      final when = now.add(Duration(days: days));
      expect(addedBuckets, contains(addedBucket(when, now)));
      expect(nextAiringBuckets, contains(nextAiringBucket(when, now)));
    }
  });
}
