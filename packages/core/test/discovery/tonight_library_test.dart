import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

LibraryCandidate _movie(
  int id, {
  String instance = 'a',
  ItemState state = ItemState.downloaded,
  DateTime? addedAt,
}) => (
  instanceId: instance,
  item: Movie(
    ref: ItemRef(instanceId: instance, kind: MediaKind.movie, remoteId: id),
    title: 'Film $id',
    sortTitle: 'Film $id',
    monitored: true,
    state: state,
    addedAt: addedAt,
  ),
);

LibraryCandidate _series(
  int id, {
  String instance = 'a',
  ItemState state = ItemState.downloaded,
}) => (
  instanceId: instance,
  item: Series(
    ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id),
    title: 'Show $id',
    sortTitle: 'Show $id',
    monitored: true,
    state: state,
  ),
);

LibraryCandidate _album(int id) => (
  instanceId: 'a',
  item: Album(
    ref: ItemRef(instanceId: 'a', kind: MediaKind.album, remoteId: id),
    title: 'Album $id',
    sortTitle: 'Album $id',
    monitored: true,
    state: ItemState.downloaded,
  ),
);

List<String> _titles(List<LibraryCandidate> picks) => [
  for (final pick in picks) pick.item.title,
];

void main() {
  final many = [for (var i = 1; i <= 30; i++) _movie(i)];

  group('tonightLibrary', () {
    test('is the same order for the same day however the list comes', () {
      final first = tonightLibrary(many, seed: 20600);
      final again = tonightLibrary(many, seed: 20600);
      final reversed = tonightLibrary(many.reversed.toList(), seed: 20600);

      expect(_titles(first), _titles(again));
      expect(_titles(first), _titles(reversed));
    });

    test('is another order on another day', () {
      final today = tonightLibrary(many, seed: 20600);
      final tomorrow = tonightLibrary(many, seed: 20601);

      expect(_titles(today), isNot(_titles(tomorrow)));
      expect(_titles(today).toSet(), _titles(tomorrow).toSet());
    });

    test('is a shuffle of every held title, not the saved order', () {
      final picks = tonightLibrary(many, seed: 20600);

      expect(picks, hasLength(30));
      expect(_titles(picks), isNot(_titles(many)));
      expect(_titles(picks).toSet(), _titles(many).toSet());
    });

    test('keeps only downloaded and partial titles', () {
      final picks = tonightLibrary([
        _movie(1),
        _movie(2, state: ItemState.partial),
        _movie(3, state: ItemState.missing),
        _movie(4, state: ItemState.unreleased),
        _movie(5, state: ItemState.unmonitored),
        _movie(6, state: ItemState.downloading),
        _series(7, state: ItemState.missing),
      ], seed: 1);

      expect(_titles(picks)..sort(), ['Film 1', 'Film 2']);
    });

    test('merges services and orders by service then id before shuffling', () {
      final one = tonightLibrary([
        _movie(2, instance: 'b'),
        _movie(1, instance: 'a'),
        _movie(1, instance: 'b'),
      ], seed: 5);
      final other = tonightLibrary([
        _movie(1, instance: 'b'),
        _movie(1, instance: 'a'),
        _movie(2, instance: 'b'),
      ], seed: 5);

      expect(
        [for (final p in one) (p.instanceId, p.item.ref.remoteId)],
        [for (final p in other) (p.instanceId, p.item.ref.remoteId)],
      );
      expect(one, hasLength(3));
    });

    test('Both is films and series, never music', () {
      final saved = [_movie(1), _series(2), _album(3)];

      expect(_titles(tonightLibrary(saved, seed: 1))..sort(), [
        'Film 1',
        'Show 2',
      ]);
    });

    test('Movies is films only and Series is series only', () {
      final saved = [_movie(1), _series(2), _album(3)];

      expect(
        _titles(tonightLibrary(saved, seed: 1, kind: TonightKind.movies)),
        ['Film 1'],
      );
      expect(
        _titles(tonightLibrary(saved, seed: 1, kind: TonightKind.series)),
        ['Show 2'],
      );
    });

    test('music and books are never picked', () {
      final saved = [_movie(1), _series(2), _album(3)];

      expect(tonightLibrary(saved, seed: 1, kind: TonightKind.music), isEmpty);
      expect(tonightLibrary(saved, seed: 1, kind: TonightKind.books), isEmpty);
    });

    test('an empty saved list picks nothing', () {
      expect(tonightLibrary(const [], seed: 1), isEmpty);
    });
  });

  group('libraryAddedDaysAgo', () {
    final now = DateTime(2026, 12, 27, 12);

    test('is unknown without an added date', () {
      expect(libraryAddedDaysAgo(_movie(1).item, now), isNull);
    });

    test('counts local days, so today is 0 and last night is 1', () {
      expect(
        libraryAddedDaysAgo(
          _movie(1, addedAt: DateTime(2026, 12, 27, 0, 5)).item,
          now,
        ),
        0,
      );
      expect(
        libraryAddedDaysAgo(
          _movie(1, addedAt: DateTime(2026, 12, 26, 23, 55)).item,
          now,
        ),
        1,
      );
      expect(
        libraryAddedDaysAgo(
          _movie(1, addedAt: DateTime(2026, 12, 17, 9)).item,
          now,
        ),
        10,
      );
    });

    test('the day is the local day of an instant given in UTC', () {
      final local = DateTime(2026, 12, 27, 0, 10);

      expect(
        libraryAddedDaysAgo(_movie(1, addedAt: local.toUtc()).item, now),
        0,
      );
      expect(
        libraryAddedDaysAgo(
          _movie(1, addedAt: DateTime(2026, 12, 26, 23, 50).toUtc()).item,
          now.toUtc(),
        ),
        1,
      );
    });

    test('a date in the future is not claimed', () {
      expect(
        libraryAddedDaysAgo(
          _movie(1, addedAt: DateTime(2026, 12, 28, 1)).item,
          now,
        ),
        isNull,
      );
    });
  });

  group('tonightSuggestions over library picks', () {
    test('steps through the list and wraps', () {
      final picks = tonightLibrary(many, seed: 3);

      final first = tonightSuggestions(picks, step: 0, limit: 4);
      final next = tonightSuggestions(picks, step: 4, limit: 4);
      final wrapped = tonightSuggestions(picks, step: 30, limit: 4);

      expect(_titles(first), _titles(picks.sublist(0, 4)));
      expect(_titles(next), _titles(picks.sublist(4, 8)));
      expect(_titles(wrapped), _titles(first));
    });
  });
}
