library;

import 'package:core/core.dart';

import '../calendar/service_answer.dart';
import 'library_suggestions.dart';

enum NumberKind { movies, shows, albums, books }

enum FactKind { longestSeries, oldestFilm, mostAlbums, mostBooks }

typedef NumberTile = ({
  NumberKind kind,
  int count,
  String instanceId,
  String instanceName,
  int services,
});

typedef NumbersFact = ({FactKind kind, String title, int value});

const minimumFactSize = 2;

final class LibraryNumbers {
  const LibraryNumbers({
    required this.tiles,
    this.watchTime,
    this.watchAtLeast = false,
    this.sizeOnDisk,
    this.fact,
  });

  static const none = LibraryNumbers(tiles: []);

  final List<NumberTile> tiles;

  final Duration? watchTime;

  final bool watchAtLeast;

  final int? sizeOnDisk;

  final NumbersFact? fact;
}

typedef _Counts = Map<NumberKind, Map<String, int>>;

int _seasonsOf(Series series) =>
    series.seasonCount ??
    series.seasons.where((season) => season.number > 0).length;

bool _before(LibraryItem a, LibraryItem b) {
  final byTitle = a.sortTitle.compareTo(b.sortTitle);
  if (byTitle != 0) return byTitle < 0;
  final byInstance = a.ref.instanceId.compareTo(b.ref.instanceId);
  if (byInstance != 0) return byInstance < 0;
  return a.ref.remoteId < b.ref.remoteId;
}

typedef _Best<T extends LibraryItem> = ({T item, int value});

_Best<T>? _better<T extends LibraryItem>(
  _Best<T>? best,
  T item,
  int value, {
  required bool largest,
}) {
  if (best == null) return (item: item, value: value);
  if (value == best.value) {
    return _before(item, best.item) ? (item: item, value: value) : best;
  }
  final wins = largest ? value > best.value : value < best.value;
  return wins ? (item: item, value: value) : best;
}

LibraryNumbers libraryNumbers(ServiceAnswers<SavedItem>? answers, int seed) {
  if (answers == null) return LibraryNumbers.none;
  final counts = <NumberKind, Map<String, int>>{};
  final names = <String, String>{};
  var runtime = Duration.zero;
  var atLeast = false;
  var size = 0;
  var allReport = answers.isNotEmpty;
  _Best<Series>? longest;
  _Best<Movie>? oldest;
  _Best<Artist>? mostAlbums;
  _Best<Author>? mostBooks;

  void count(NumberKind kind, String instanceId, int by) {
    if (by <= 0) return;
    final per = counts.putIfAbsent(kind, () => {});
    per.update(instanceId, (n) => n + by, ifAbsent: () => by);
  }

  for (final answer in answers) {
    final items = answer.value;
    names[answer.instanceId] = answer.name;
    var answerSize = 0;
    for (final saved in items ?? const <SavedItem>[]) {
      final item = saved.item;
      answerSize += item.sizeOnDisk;
      switch (item) {
        case Movie():
          count(NumberKind.movies, answer.instanceId, 1);
          if (item.hasFile) {
            final length = item.runtime;
            if (length == null || length <= Duration.zero) {
              atLeast = true;
            } else {
              runtime += length;
            }
          }
          final year = item.year;
          if (year != null && year > 0) {
            oldest = _better(oldest, item, year, largest: false);
          }
        case Series():
          count(NumberKind.shows, answer.instanceId, 1);
          if (item.episodeFileCount > 0) {
            final length = item.runtime;
            if (length == null || length <= Duration.zero) {
              atLeast = true;
            } else {
              runtime += length * item.episodeFileCount;
            }
          }
          final seasons = _seasonsOf(item);
          if (seasons >= minimumFactSize) {
            longest = _better(longest, item, seasons, largest: true);
          }
        case Artist():
          count(NumberKind.albums, answer.instanceId, item.albumCount);
          if (item.albumCount >= minimumFactSize) {
            mostAlbums = _better(
              mostAlbums,
              item,
              item.albumCount,
              largest: true,
            );
          }
        case Author():
          count(NumberKind.books, answer.instanceId, item.totalBookCount);
          if (item.totalBookCount >= minimumFactSize) {
            mostBooks = _better(
              mostBooks,
              item,
              item.totalBookCount,
              largest: true,
            );
          }
        case _:
          break;
      }
    }
    if (items == null || items.isEmpty || answerSize <= 0) allReport = false;
    size += answerSize;
  }

  final tiles = _tiles(counts, names);
  if (tiles.isEmpty) return LibraryNumbers.none;
  final facts = <NumbersFact>[
    if (longest != null)
      (
        kind: FactKind.longestSeries,
        title: longest.item.title,
        value: longest.value,
      ),
    if (oldest != null)
      (
        kind: FactKind.oldestFilm,
        title: oldest.item.title,
        value: oldest.value,
      ),
    if (mostAlbums != null)
      (
        kind: FactKind.mostAlbums,
        title: mostAlbums.item.title,
        value: mostAlbums.value,
      ),
    if (mostBooks != null)
      (
        kind: FactKind.mostBooks,
        title: mostBooks.item.title,
        value: mostBooks.value,
      ),
  ];
  return LibraryNumbers(
    tiles: tiles,
    watchTime: runtime > Duration.zero ? runtime : null,
    watchAtLeast: atLeast,
    sizeOnDisk: allReport ? size : null,
    fact: facts.isEmpty ? null : facts[seed % facts.length],
  );
}

List<NumberTile> _tiles(_Counts counts, Map<String, String> names) => [
  for (final kind in NumberKind.values)
    if (counts[kind] case final per? when per.isNotEmpty)
      _tileOf(kind, per, names),
];

NumberTile _tileOf(
  NumberKind kind,
  Map<String, int> per,
  Map<String, String> names,
) {
  final ordered = per.entries.toList()
    ..sort((a, b) {
      final byCount = b.value.compareTo(a.value);
      return byCount != 0 ? byCount : a.key.compareTo(b.key);
    });
  final lead = ordered.first;
  return (
    kind: kind,
    count: per.values.fold(0, (sum, n) => sum + n),
    instanceId: lead.key,
    instanceName: names[lead.key] ?? lead.key,
    services: per.length,
  );
}
