library;

import 'package:arr_client/features/discover/book_discover_logic.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'book_discover_support.dart';

final _now = DateTime(2026, 11, 26, 12);

DateTime _today() => todayOf(_now);

DateTime _day(int fromToday) => DateTime.utc(2026, 11, 26 + fromToday);

List<int> _ids(List<Book> books) => [
  for (final book in books) book.ref.remoteId,
];

Book _free(int id, int fromToday, {ItemState state = ItemState.unmonitored}) =>
    bookOf(
      id,
      state: state,
      monitored: state != ItemState.unmonitored,
      released: _day(fromToday),
    );

void main() {
  group('new from your authors', () {
    test('keeps a book released today and one released 90 days ago', () {
      final shown = newFromAuthors([_free(1, 0), _free(2, -90)], _today());

      expect(_ids(shown), unorderedEquals([1, 2]));
    });

    test('leaves out the 91st day and tomorrow', () {
      final shown = newFromAuthors([_free(1, -91), _free(2, 1)], _today());

      expect(shown, isEmpty);
    });

    test('takes the day from the date as written, east or west of UTC', () {
      final lateUtc = bookOf(
        1,
        state: ItemState.unmonitored,
        monitored: false,
        released: DateTime.utc(2026, 11, 26, 23, 59),
      );
      final earlyUtc = bookOf(
        2,
        state: ItemState.unmonitored,
        monitored: false,
        released: DateTime.utc(2026, 8, 28, 0, 1),
      );

      final shown = newFromAuthors([lateUtc, earlyUtc], _today());

      expect(_ids(shown), unorderedEquals([1, 2]));
    });

    test('keeps only books that are not monitored and not on disk', () {
      final shown = newFromAuthors([
        _free(1, -5),
        _free(2, -5, state: ItemState.missing),
        _free(3, -5, state: ItemState.downloading),
        bookOf(4, hasFile: true, monitored: false, released: _day(-5)),
        bookOf(5, state: ItemState.unmonitored, monitored: false),
      ], _today());

      expect(_ids(shown), [1]);
    });

    test('puts the newest first and then by title', () {
      final shown = newFromAuthors([
        _free(1, -20),
        _free(2, -3),
        bookOf(
          3,
          title: 'A',
          state: ItemState.unmonitored,
          monitored: false,
          released: _day(-3),
        ),
      ], _today());

      expect(_ids(shown), [3, 2, 1]);
    });

    test('keeps twenty of thirty', () {
      final shown = newFromAuthors([
        for (var i = 1; i <= 30; i++) _free(i, -(i % 60)),
      ], _today());

      expect(shown, hasLength(20));
    });
  });

  group('coming soon', () {
    test('keeps tomorrow and 90 days ahead, not today and not the 91st', () {
      final shown = comingSoon([
        _free(1, 1, state: ItemState.unreleased),
        _free(2, 90, state: ItemState.unreleased),
        _free(3, 0, state: ItemState.unreleased),
        _free(4, 91, state: ItemState.unreleased),
        _free(5, -1, state: ItemState.unreleased),
      ], _today());

      expect(_ids(shown), [1, 2]);
    });

    test('puts the soonest first', () {
      final shown = comingSoon([
        _free(1, 30, state: ItemState.unreleased),
        _free(2, 2, state: ItemState.unreleased),
        _free(3, 10, state: ItemState.unreleased),
      ], _today());

      expect(_ids(shown), [2, 3, 1]);
    });

    test('leaves out a book that has a file and one without a date', () {
      final shown = comingSoon([
        bookOf(1, hasFile: true, released: _day(5)),
        bookOf(2, state: ItemState.unreleased),
      ], _today());

      expect(shown, isEmpty);
    });
  });

  group('the day written under a cover', () {
    testWidgets('is the date the server wrote, in every zone', (tester) async {
      final home = await openDiscover(
        tester,
        library: (id) => BookShelfLibrary(
          items: [
            bookOf(
              1,
              instanceId: id,
              title: 'Early',
              state: ItemState.unmonitored,
              monitored: false,
              released: DateTime.utc(2026, 11, 16),
            ),
            bookOf(
              2,
              instanceId: id,
              title: 'Late',
              state: ItemState.unmonitored,
              monitored: false,
              released: DateTime.utc(2026, 11, 17, 23, 59),
            ),
            bookOf(
              3,
              instanceId: id,
              title: 'Soon',
              state: ItemState.unreleased,
              released: DateTime.utc(2026, 12, 1),
            ),
          ],
        ),
      );

      expect(find.textContaining('November 16, 2026'), findsOneWidget);
      expect(find.textContaining('November 17, 2026'), findsOneWidget);
      expect(find.textContaining('December 1, 2026'), findsOneWidget);
      await finish(tester, home);
    });
  });

  group('today', () {
    test('is the calendar day of the user, written as a UTC date', () {
      final local = _now.toLocal();

      expect(_today(), DateTime.utc(local.year, local.month, local.day));
      expect(_today().isUtc, isTrue);
    });

    test('reads the day of a release from the date as the server wrote it', () {
      expect(
        releaseDayOf(DateTime.utc(2026, 11, 26, 23, 30)),
        DateTime.utc(2026, 11, 26),
      );
      expect(
        releaseDayOf(DateTime.utc(2026, 11, 26, 0, 30)),
        DateTime.utc(2026, 11, 26),
      );
    });
  });
}
