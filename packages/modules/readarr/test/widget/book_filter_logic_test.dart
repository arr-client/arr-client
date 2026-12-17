import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/src/screens/book_filter.dart';

import '../contract/support.dart';

final _now = DateTime.utc(2026, 12, 17);

Book _book({
  bool monitored = true,
  DateTime? released,
  bool hasFile = false,
  int bookCount = 1,
  ItemState state = ItemState.missing,
}) => Book(
  ref: bookRef(1),
  title: 'Title',
  sortTitle: 'title',
  monitored: monitored,
  state: state,
  releaseDate: released,
  hasFile: hasFile,
  bookCount: bookCount,
);

void main() {
  final past = DateTime.utc(2000);
  final future = DateTime.utc(2030);

  group('missing', () {
    test('is released, monitored and without a file', () {
      expect(bookIsMissing(_book(released: past), now: _now), isTrue);
    });

    test('is not so while the book is not released yet', () {
      expect(bookIsMissing(_book(released: future), now: _now), isFalse);
    });

    test('is so on the day of release', () {
      expect(bookIsMissing(_book(released: _now), now: _now), isTrue);
    });

    test('is not so when the book is not monitored', () {
      expect(
        bookIsMissing(_book(monitored: false, released: past), now: _now),
        isFalse,
      );
    });

    test('is not so when the book has a file', () {
      expect(
        bookIsMissing(_book(released: past, hasFile: true), now: _now),
        isFalse,
      );
    });

    test('is so for a book being downloaded that has no file yet', () {
      expect(
        bookIsMissing(
          _book(released: past, state: ItemState.downloading),
          now: _now,
        ),
        isTrue,
      );
    });

    test('is so for a book that needs attention and has no file', () {
      expect(
        bookIsMissing(
          _book(released: past, state: ItemState.needsAttention),
          now: _now,
        ),
        isTrue,
      );
    });

    test('is so with no release date when the server counts the book', () {
      expect(bookIsMissing(_book(), now: _now), isTrue);
    });

    test('is not so with no release date and no book counted', () {
      expect(bookIsMissing(_book(bookCount: 0), now: _now), isFalse);
    });
  });

  group('the filters', () {
    final books = [
      _book(released: past),
      _book(released: past, hasFile: true),
      _book(released: future),
      _book(monitored: false, released: past),
      _book(monitored: false, released: past, hasFile: true),
    ];

    test('all keeps every book', () {
      expect(
        books.where((book) => bookMatches(BookFilter.all, book, now: _now)),
        hasLength(5),
      );
    });

    test('count each kind', () {
      expect(bookFilterCounts(books, now: _now), {
        BookFilter.all: 5,
        BookFilter.missing: 1,
        BookFilter.monitored: 3,
        BookFilter.unmonitored: 2,
      });
    });

    test('count nothing for no books', () {
      expect(bookFilterCounts(const [], now: _now).values.toSet(), {0});
    });
  });
}
