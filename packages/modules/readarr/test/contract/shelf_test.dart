import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _versions = [recordedVersion, bookshelfVersion];

Harness _recording([String version = recordedVersion]) {
  final harness = Harness();
  harness.server
    ..authors.clear()
    ..authors.addAll(records('shelf_author', version))
    ..books.clear()
    ..books.addAll(records('shelf_book', version))
    ..queue.clear();
  return harness;
}

LibraryOrdering _shelf(Harness harness) =>
    (harness.library as LibraryShelves).shelf as LibraryOrdering;

LibraryOrdering _authors(Harness harness) => harness.library as LibraryOrdering;

LibraryBulk _bulk(Harness harness) => harness.library as LibraryBulk;

Future<Map<int, Book>> _books(Harness harness) async => {
  for (final item in await ok(_shelf(harness).list()))
    item.ref.remoteId: item as Book,
};

Future<Map<int, Author>> _list(Harness harness) async => {
  for (final item in await ok(harness.library.list()))
    item.ref.remoteId: item as Author,
};

Set<int> _matching(
  LibraryOrdering library,
  Iterable<LibraryItem> items,
  String filter,
) => {
  for (final item in items)
    if (library.matches(filter, item)) item.ref.remoteId,
};

void main() {
  group('the books shelf', () {
    for (final version in _versions) {
      test('of $version lists every book with its author', () async {
        final harness = _recording(version);

        final books = await _books(harness);

        expect(books.keys, unorderedEquals([1, 2, 3, 4, 5, 6]));
        final first = books[1]!;
        final author = byId(harness.server.authors, 1);
        expect(first.parent, authorRef(1));
        expect(first.parentTitle, author['authorName']);
        expect(first.parentSortTitle, author['sortName']);
        expect(first.qualityProfileId, author['qualityProfileId']);
        expect(first.seriesTitle, isNotEmpty);
        expect(first.releaseDate, DateTime.utc(1901, 1, 1, 8));
        expect(first.hasFile, isTrue);
        expect(first.state, ItemState.downloaded);
        expect(first.genres, hasLength(1));
        expect(first.ratings.single.value, 4.2);
        expect(first.sizeOnDisk, 1000);
        expect(first.images, isNotEmpty);
        expect(books[2]!.state, ItemState.missing);
        expect(books[3]!.state, ItemState.unreleased);
        expect(books[3]!.ratings, isEmpty);
        expect(books[6]!.releaseDate, isNull);
      });
    }

    test('asks for no book or author on its own', () async {
      final harness = _recording();

      await _books(harness);

      expect(harness.asked, [
        line(HttpMethod.get, 'book'),
        line(HttpMethod.get, 'author'),
        line(HttpMethod.get, 'queue'),
      ]);
      expect(harness.server.requests.first.query, isEmpty);
    });

    test('is read again from the cache', () async {
      final harness = _recording();
      final live = await _books(harness);
      harness.server.requests.clear();

      final cached = (await ok(_shelf(harness).cachedList()))!.value;

      expect(harness.server.requests, isEmpty);
      expect(cached, hasLength(live.length));
      for (final book in cached.cast<Book>()) {
        final shown = live[book.ref.remoteId]!;
        expect(book.title, shown.title);
        expect(book.parentTitle, shown.parentTitle);
        expect(book.qualityProfileId, shown.qualityProfileId);
        expect(book.state, shown.state);
      }
    });

    test('keeps the editions a book page has read', () async {
      final harness = Harness();
      await ok(harness.library.item(bookRef(8)));

      await ok(_shelf(harness).list());

      final held = await ok(harness.library.cachedItem(bookRef(8)));
      expect((held!.value as Book).editions, isNotEmpty);
    });

    test('has nothing cached before it is read', () async {
      expect(await ok(_shelf(_recording()).cachedList()), isNull);
    });

    test('offers the orders and filters of a book list', () async {
      final harness = _recording();
      final shelf = _shelf(harness);
      final books = await _books(harness);

      expect(shelf.itemKind, MediaKind.book);
      expect(shelf, isNot(isA<LibraryBulk>()));
      expect(shelf.sortFields, [
        'title',
        'author',
        'releaseDate',
        'added',
        'rating',
        'size',
      ]);
      expect(_matching(shelf, books.values, 'missing'), {2, 3, 6});
      expect(_matching(shelf, books.values, 'wanted'), {2});
      expect(shelf.facetFields, [facetGenre]);
      expect(shelf.facet(facetGenre, books[2]!), hasLength(2));
      const names = LibraryNames();
      expect(
        (shelf.fact('author', books[1]!, names)! as TextFact).text,
        books[1]!.parentSortTitle,
      );
      expect(
        (shelf.fact('releaseDate', books[5]!, names)! as DateFact).date.year,
        1870,
      );
      expect(shelf.fact('releaseDate', books[6]!, names), isNull);
      expect(shelf.fact('rating', books[3]!, names), isNull);
    });

    test('reports a server that cannot be reached', () async {
      final harness = _recording()..server.goOffline();

      expect(await failureOf(_shelf(harness).list()), isA<Unreachable>());
    });

    test('reports a record without a title as malformed', () async {
      final harness = _recording();
      harness.server.books.first.remove('title');

      expect(await failureOf(_shelf(harness).list()), isA<MalformedResponse>());
    });
  });

  group('the author index', () {
    for (final version in _versions) {
      test('of $version reads status, counts and dates', () async {
        final authors = await _list(_recording(version));

        final first = authors[1]!;
        expect(first.status, SeriesStatus.continuing);
        expect(first.bookCount, 2);
        expect(first.availableBookCount, 1);
        expect(first.totalBookCount, 3);
        expect(first.bookFileCount, 1);
        expect(first.nextBook, DateTime.utc(2031, 3, 1, 8));
        expect(first.lastBook, isNull);
        expect(first.sortNameLastFirst, isNotNull);
        expect(first.genres, hasLength(2));
        expect(authors[2]!.status, SeriesStatus.ended);
        expect(authors[2]!.lastBook, DateTime.utc(1875, 1, 1, 8));
      });
    }

    test('offers the orders and filters of the web index', () async {
      final harness = _recording();
      final library = _authors(harness);
      final authors = await _list(harness);

      expect(library.sortFields, [
        'title',
        'lastName',
        'monitoredStatus',
        'qualityProfile',
        'metadataProfile',
        'nextBook',
        'lastBook',
        'added',
        'books',
        'bookProgress',
        'size',
        'rating',
        'path',
        'tags',
      ]);
      expect(_matching(library, authors.values, 'missing'), {1, 3});
      expect(_matching(library, authors.values, 'continuing'), {1, 3});
      expect(_matching(library, authors.values, 'ended'), {2});
      expect(library.facetFields, [facetGenre, facetMetadataProfile]);
      expect(library.facet(facetMetadataProfile, authors[1]!), {
        '1@$instanceId',
      });
      const names = LibraryNames(metadataProfiles: {1: 'Standard'});
      final progress =
          library.fact('bookProgress', authors[1]!, names)! as ProgressFact;
      expect((progress.files, progress.episodes), (1, 2));
      expect(
        (library.fact('metadataProfile', authors[1]!, names)! as TextFact).text,
        'Standard',
      );
    });
  });

  group('several authors', () {
    final both = [authorRef(1), authorRef(2)];

    test('are monitored in one request', () async {
      final harness = _recording();

      await ok(_bulk(harness).bulkMonitoring(both, 'missing'));

      expect(harness.asked, [line(HttpMethod.post, 'bookshelf')]);
      expect(sentBody(harness.server.writes.single), {
        'authors': [
          {'id': 1},
          {'id': 2},
        ],
        'monitoringOptions': {'monitor': 'missing'},
      });
    });

    test('have their files renamed by one command', () async {
      final harness = _recording();

      await ok(_bulk(harness).bulkRename(both));

      expect(sentBody(harness.server.writes.single), {
        'name': 'RenameAuthor',
        'authorIds': [1, 2],
      });
    });

    test('get another metadata profile and new book rule', () async {
      final harness = _recording();

      await ok(
        harness.library.bulkEdit(
          both,
          const BulkEdit(
            metadataProfileId: 2,
            monitorNewItems: MonitorNewItems.newOnes,
          ),
        ),
      );

      expect(sentBody(harness.server.writes.single), {
        'authorIds': [1, 2],
        'metadataProfileId': 2,
        'monitorNewItems': 'new',
      });
    });

    for (final (files, exclude) in [(false, false), (true, true)]) {
      test('are deleted one by one with files $files', () async {
        final harness = _recording();
        await _list(harness);
        harness.server.requests.clear();

        await ok(
          _bulk(
            harness,
          ).bulkDelete(both, deleteFiles: files, addImportExclusion: exclude),
        );

        expect(harness.asked, [
          line(HttpMethod.delete, 'author/1'),
          line(HttpMethod.delete, 'author/2'),
        ]);
        for (final request in harness.server.writes) {
          expect(request.query, {
            'deleteFiles': ['$files'],
            'addImportListExclusion': ['$exclude'],
          });
          expect(request.body, isNull);
        }
        expect(await harness.cache.entry(MediaKind.author, 1), isNull);
        expect(await harness.cache.entry(MediaKind.author, 2), isNull);
      });
    }

    test('already gone count as deleted', () async {
      final harness = _recording()
        ..server.writeAnswer = FakeReadarr.body('', status: 404);

      await ok(
        _bulk(harness)
            .bulkDelete(both, deleteFiles: false, addImportExclusion: false),
      );

      expect(harness.server.writes, hasLength(2));
    });

    test('stop at a refused deletion and keep the rest', () async {
      final harness = _recording()
        ..server.writeAnswer = FakeReadarr.body('', status: 403);
      await _list(harness);

      expect(
        await failureOf(
          _bulk(harness)
              .bulkDelete(both, deleteFiles: true, addImportExclusion: false),
        ),
        isA<Forbidden>(),
      );
      expect(harness.server.writes, hasLength(1));
      expect(await harness.cache.entry(MediaKind.author, 1), isNotNull);
    });

    for (final (name, failing, cause) in [
      ('a refusal', 2, isA<Forbidden>()),
      ('an unknown outcome', 2, isA<OutcomeUnknown>()),
      ('a refusal in the middle', 2, isA<Forbidden>()),
    ]) {
      test('report how far $name let the deletion get', () async {
        final three = [...both, authorRef(3)];
        final selected = name == 'a refusal in the middle' ? three : both;
        final harness = _recording()
          ..server.writeAnswers.addAll({
            'author/$failing': name == 'an unknown outcome'
                ? const Err(HttpError(OutcomeUnknown()))
                : FakeReadarr.body('', status: 403),
          });

        final failure = await failureOf(
          _bulk(
            harness,
          ).bulkDelete(selected, deleteFiles: false, addImportExclusion: false),
        );

        expect(
          failure,
          isA<PartlyDeleted>()
              .having((f) => f.deleted, 'deleted', 1)
              .having((f) => f.notSent, 'not sent', selected.length - 2)
              .having((f) => f.cause, 'cause', cause),
        );
        expect(harness.server.writes, hasLength(2));
      });
    }

    for (final (name, refs) in [
      ('nobody', <ItemRef>[]),
      ('a book', [bookRef(1)]),
      ('another instance', [authorRef(1), elsewhere]),
    ]) {
      test('with $name sends nothing', () async {
        final harness = _recording();

        await expectProgrammingError(
          () => _bulk(harness).bulkMonitoring(refs, 'all'),
        );
        await expectProgrammingError(() => _bulk(harness).bulkRename(refs));
        await expectProgrammingError(
          () => _bulk(harness)
              .bulkDelete(refs, deleteFiles: false, addImportExclusion: false),
        );

        expect(harness.server.requests, isEmpty);
      });
    }

    test('are not given an option that does not exist', () async {
      final harness = _recording();

      await expectProgrammingError(
        () => _bulk(harness).bulkMonitoring(both, 'pilot'),
      );

      expect(harness.server.requests, isEmpty);
    });
  });
}
