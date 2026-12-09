import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/src/adapters/series.dart';
import 'package:readarr/src/api/readarr_api.dart';

import 'support.dart';

(Harness, ReadarrSeries) _held({String version = recordedVersion}) {
  final harness = Harness()..server.holdPage(version: version);
  return (harness, ReadarrSeries(ReadarrApi(harness.context)));
}

void main() {
  for (final version in [recordedVersion, bookshelfVersion]) {
    group('the series of an author of $version', () {
      test('come in series order, with the position text kept', () async {
        final (harness, adapter) = _held(version: version);

        final series = await ok(adapter.ofAuthor(authorRef(1)));

        expect(series, hasLength(1));
        expect(series.single.entries.map((entry) => entry.bookId), [
          3,
          5,
          1,
          2,
          4,
          6,
          8,
          11,
        ]);
        expect(series.single.entries.first.position, '0.5');
        expect(harness.server.requests.last.query, {
          'authorId': ['1'],
        });
      });

      test('are one request for the author', () async {
        final (harness, adapter) = _held(version: version);

        await ok(adapter.ofAuthor(authorRef(1)));

        expect(
          harness.server.requests.where(
            (request) => request.path == 'api/v1/series',
          ),
          hasLength(1),
        );
      });
    });
  }

  test('series of another author are not listed', () async {
    final (_, adapter) = _held();

    expect(await ok(adapter.ofAuthor(authorRef(2))), isEmpty);
  });

  test('a refused read is reported', () async {
    final (harness, adapter) = _held();
    harness.server.overrides['series'] = FakeReadarr.body('', status: 500);

    expect(await adapter.ofAuthor(authorRef(1)), isA<Err<Object?, Object?>>());
  });

  test('an entry without an id is a malformed answer', () async {
    final (harness, adapter) = _held();
    harness.server.series = [
      {'title': 'x'},
    ];

    final result = await adapter.ofAuthor(authorRef(1));

    expect((result as Err).error, isA<MalformedResponse>());
  });

  group('what an author and a book carry', () {
    test('an author has its links', () async {
      final harness = Harness()..server.holdPage();

      final author = await ok(harness.library.item(authorRef(1))) as Author;

      expect(author.links.single.url.scheme, 'https');
    });

    test('a book has pages, links and no placeholder genre', () async {
      final harness = Harness()..server.holdPage();

      final book = await ok(harness.library.item(bookRef(1))) as Book;

      expect(book.links, isNotEmpty);
      expect(book.genres, isNot(contains('none')));
      expect(book.overview, isNotEmpty);
    });

    test('a file carries its cutoff, date added and audio facts', () async {
      final harness = Harness()..server.holdPage();

      final epub = (await ok(harness.library.files(bookRef(1)))).single;
      final mp3 = (await ok(harness.library.files(bookRef(2)))).single;

      expect(epub.qualityCutoffNotMet, isTrue);
      expect(epub.addedAt, DateTime.utc(2026, 12, 8, 23, 33));
      expect(mp3.qualityCutoffNotMet, isFalse);
      expect(mp3.audioCodec, 'MP3');
      expect(mp3.audioBitRate, '128 kbps');
      expect(mp3.audioSampleRate, '44.1kHz');
      expect(mp3.audioChannels, 2);
      expect(mp3.audioBitDepth, isNull);
    });
  });
}
