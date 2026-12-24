library;

import 'package:arr_client/features/discover/book_discover_logic.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'book_discover_support.dart';

List<int> _ids(List<Book> books) => [
  for (final book in books) book.ref.remoteId,
];

List<(int, String, String?)> _next(List<Book> books, List<BookSeries> series) =>
    [
      for (final entry in nextInSeries(books, [series]))
        (entry.book.ref.remoteId, entry.seriesTitle, entry.position),
    ];

void main() {
  group('next in your series', () {
    final wayfarers = seriesOf(1, 'Wayfarers', [
      (1, 1, '1'),
      (2, 2, '2'),
      (3, 3, '3'),
      (4, 4, '4'),
    ]);

    test('is the book after the highest one on disk', () {
      final books = [
        bookOf(1, hasFile: true),
        bookOf(2, hasFile: true),
        bookOf(3),
        bookOf(4),
      ];

      expect(_next(books, [wayfarers]), [(3, 'Wayfarers', '3')]);
    });

    test(
      'is the book after the highest one even when an earlier one is missing',
      () {
        final books = [
          bookOf(1),
          bookOf(2),
          bookOf(3, hasFile: true),
          bookOf(4),
        ];

        expect(_next(books, [wayfarers]), [(4, 'Wayfarers', '4')]);
      },
    );

    test('is nothing when nothing of the series is on disk', () {
      final books = [for (var i = 1; i <= 4; i++) bookOf(i)];

      expect(_next(books, [wayfarers]), isEmpty);
    });

    test('is nothing when the last book is on disk', () {
      final books = [bookOf(1), bookOf(2), bookOf(3), bookOf(4, hasFile: true)];

      expect(_next(books, [wayfarers]), isEmpty);
    });

    test('is nothing when the next book is not in the library', () {
      final books = [bookOf(1, hasFile: true), bookOf(2, hasFile: true)];

      expect(_next(books, [wayfarers]), isEmpty);
    });

    test('does not jump over a book that is not in the library', () {
      final books = [bookOf(1, hasFile: true), bookOf(3), bookOf(4)];

      expect(_next(books, [wayfarers]), isEmpty);
    });

    test('does not guess from entries whose order is not given', () {
      final unordered = seriesOf(2, 'Loose', [
        (1, 0, '1'),
        (2, 0, '2'),
        (3, 0, '3'),
      ]);
      final books = [bookOf(1, hasFile: true), bookOf(2), bookOf(3)];

      expect(_next(books, [unordered]), isEmpty);
    });

    test('does not place a book that has no order before the others', () {
      final partly = seriesOf(9, 'Partly', [
        (1, 0, null),
        (2, 1, '1'),
        (3, 2, '2'),
      ]);
      final books = [bookOf(1, hasFile: true), bookOf(2), bookOf(3)];

      expect(_next(books, [partly]), isEmpty);
    });

    test('orders by the order of the series, not by the list', () {
      final shuffled = seriesOf(3, 'Shuffled', [
        (3, 3, '3'),
        (1, 1, '1'),
        (2, 2, '2'),
      ]);
      final books = [bookOf(1), bookOf(2, hasFile: true), bookOf(3)];

      expect(_next(books, [shuffled]), [(3, 'Shuffled', '3')]);
    });

    test('keeps the place as the server writes it', () {
      final halves = seriesOf(4, 'Halves', [(1, 1, '0.5'), (2, 2, '1')]);
      final books = [bookOf(1, hasFile: true), bookOf(2)];

      expect(_next(books, [halves]), [(2, 'Halves', '1')]);
    });

    test('names no place when the server gives none', () {
      final bare = seriesOf(5, 'Bare', [(1, 1, null), (2, 2, '')]);
      final books = [bookOf(1, hasFile: true), bookOf(2)];

      expect(_next(books, [bare]), [(2, 'Bare', null)]);
    });

    test('counts a book once when it is listed twice', () {
      final twice = seriesOf(6, 'Twice', [
        (1, 1, '1'),
        (1, 2, '1'),
        (2, 3, '2'),
      ]);
      final books = [bookOf(1, hasFile: true), bookOf(2)];

      expect(_next(books, [twice]), [(2, 'Twice', '2')]);
    });

    test('lists one row for each series, by series title', () {
      final other = seriesOf(7, 'Anthology', [(1, 1, '1'), (2, 2, '2')]);
      final books = [
        bookOf(1, hasFile: true),
        bookOf(2),
        bookOf(3, hasFile: true),
        bookOf(4),
      ];
      final second = seriesOf(8, 'Zeta', [(3, 1, '1'), (4, 2, '2')]);

      expect(
        [
          for (final entry in nextInSeries(books, [
            [second],
            [other],
          ]))
            entry.seriesTitle,
        ],
        ['Anthology', 'Zeta'],
      );
    });

    test('keeps twenty of thirty', () {
      final books = <Book>[];
      final all = <BookSeries>[];
      for (var i = 0; i < 30; i++) {
        books
          ..add(bookOf(i * 2 + 1, hasFile: true))
          ..add(bookOf(i * 2 + 2));
        all.add(
          seriesOf(i + 1, 'S$i', [(i * 2 + 1, 1, '1'), (i * 2 + 2, 2, '2')]),
        );
      }

      expect(nextInSeries(books, [all]), hasLength(20));
    });
  });

  group('the authors whose series are read', () {
    List<Book> authors(int count, {int withFile = 1}) => [
      for (var i = 1; i <= count; i++)
        bookOf(
          i,
          author: i,
          hasFile: i <= withFile || withFile < 0,
          series: 'S$i',
          added: DateTime.utc(2026, 1, i),
        ),
    ];

    test('are those with a series book on disk, the newest first', () {
      final window = seriesWindow(authors(3, withFile: -1));

      expect([for (final ref in window.authors) ref.remoteId], [3, 2, 1]);
      expect(window.total, 3);
      expect(window.partial, isFalse);
    });

    test('are twelve at most, and say that the window is partial', () {
      final window = seriesWindow(authors(15, withFile: -1));

      expect(window.authors, hasLength(12));
      expect(window.total, 15);
      expect(window.partial, isTrue);
      expect(window.authors.first.remoteId, 15);
      expect(window.authors.last.remoteId, 4);
    });

    test('leave out a book without a series or without a file', () {
      final window = seriesWindow([
        bookOf(1, author: 1, hasFile: true),
        bookOf(2, author: 2, series: '  ', hasFile: true),
        bookOf(3, author: 3, series: 'S'),
        bookOf(4, author: 4, series: 'S', hasFile: true),
      ]);

      expect([for (final ref in window.authors) ref.remoteId], [4]);
    });

    test('put an author without a date after those with one', () {
      final window = seriesWindow([
        bookOf(1, author: 1, series: 'S', hasFile: true),
        bookOf(
          2,
          author: 2,
          series: 'S',
          hasFile: true,
          added: DateTime.utc(2020),
        ),
      ]);

      expect([for (final ref in window.authors) ref.remoteId], [2, 1]);
    });
  });

  group('genres', () {
    test('count a book once for each genre and join spellings', () {
      final counts = genreCounts([
        bookOf(1, genres: ['Fantasy', 'fantasy', 'Horror']),
        bookOf(2, genres: ['FANTASY ']),
        bookOf(3, genres: ['Horror', '']),
      ]);

      expect(
        [for (final c in counts) (c.name, c.count)],
        [('Fantasy', 2), ('Horror', 2)],
      );
    });

    test('are ordered by count and then by name, twelve at most', () {
      final counts = genreCounts([
        for (var i = 0; i < 15; i++)
          bookOf(i + 1, genres: ['G${(i + 10).toString()}']),
        bookOf(100, genres: ['G10']),
      ]);

      expect(counts, hasLength(12));
      expect(counts.first.name, 'G10');
      expect(counts.first.count, 2);
      expect(counts[1].name, 'G11');
    });

    test('gather every book of one genre, newest first', () {
      final books = [
        bookOf(1, genres: ['Fantasy'], released: DateTime.utc(2020)),
        bookOf(2, genres: ['fantasy'], released: DateTime.utc(2024)),
        bookOf(3, genres: ['Horror']),
        bookOf(4, genres: ['Fantasy']),
      ];

      expect(_ids(booksOfGenre(books, 'Fantasy')), [2, 1, 4]);
    });
  });
}
