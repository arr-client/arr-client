import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/src/adapters/series.dart';
import 'package:readarr/src/api/readarr_api.dart';

import 'support.dart';

void main() {
  group('the series strip of a book of Readarr $recordedVersion', () {
    late Harness harness;
    late ReadarrSeries adapter;

    setUp(() {
      harness = Harness()..server.holdPage();
      adapter = ReadarrSeries(ReadarrApi(harness.context));
    });

    test('is held by exactly one series of the read of the author', () async {
      final series = await ok(adapter.ofAuthor(authorRef(1)));

      for (final id in [3, 5, 1, 2, 4, 6, 8, 11]) {
        final holding = series.where(
          (each) => each.entries.any((entry) => entry.bookId == id),
        );
        expect(holding, hasLength(1), reason: 'book $id');
      }
    });

    test('lists each book once, in order, with its place', () async {
      final series = (await ok(adapter.ofAuthor(authorRef(1)))).single;

      expect(series.entries.map((entry) => entry.bookId), [
        3,
        5,
        1,
        2,
        4,
        6,
        8,
        11,
      ]);
      expect(series.entries.map((entry) => entry.order), [
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
      ]);
      expect(series.entries.map((entry) => entry.position).take(5), [
        '0.5',
        '0.6',
        '1',
        '2',
        '3',
      ]);
    });

    test('is one GET of series and nothing of a book', () async {
      await ok(adapter.ofAuthor(authorRef(1)));

      final request = harness.server.requests.single;
      expect(request.method, HttpMethod.get);
      expect(request.path, 'api/v1/series');
      expect(request.query, {
        'authorId': ['1'],
      });
      expect(request.body, isNull);
    });

    test('every book it names is a book of the recorded author', () async {
      final series = (await ok(adapter.ofAuthor(authorRef(1)))).single;
      final held = {for (final book in harness.server.books) book['id']};

      for (final entry in series.entries) {
        expect(held, contains(entry.bookId));
      }
    });
  });
}
