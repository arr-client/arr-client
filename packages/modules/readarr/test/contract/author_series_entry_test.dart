import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  group('the series of an author through the library of Readarr', () {
    late Harness harness;
    late AuthorSeriesEntry library;

    setUp(() {
      harness = Harness()..server.holdPage();
      library = harness.library as AuthorSeriesEntry;
    });

    test(
      'keeps the order and the place of each book of the recording',
      () async {
        final series = (await ok(library.seriesOfAuthor(authorRef(1)))).single;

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
      },
    );

    test('is one GET of series of that author', () async {
      await ok(library.seriesOfAuthor(authorRef(1)));

      final request = harness.server.requests.single;
      expect(request.method, HttpMethod.get);
      expect(request.path, 'api/v1/series');
      expect(request.query, {
        'authorId': ['1'],
      });
    });

    test('answers the failure of the server as it is', () async {
      harness.server.overrides['series'] = FakeReadarr.body('', status: 500);

      expect(
        await failureOf(library.seriesOfAuthor(authorRef(1))),
        isA<ServerError>(),
      );
    });
  });
}
