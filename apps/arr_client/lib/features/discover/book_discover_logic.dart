library;

import 'package:core/core.dart';

const bookDiscoverDays = 90;

const bookDiscoverLimit = 20;

const seriesAuthorLimit = 12;

const genreChipLimit = 12;

DateTime releaseDayOf(DateTime release) {
  final utc = release.toUtc();
  return DateTime.utc(utc.year, utc.month, utc.day);
}

DateTime todayOf(DateTime now) {
  final local = now.toLocal();
  return DateTime.utc(local.year, local.month, local.day);
}

int? _daysSince(Book book, DateTime today) {
  final release = book.releaseDate;
  if (release == null) return null;
  return today.difference(releaseDayOf(release)).inDays;
}

List<Book> newFromAuthors(List<Book> books, DateTime today) {
  final fresh = <(Book, int)>[];
  for (final book in books) {
    if (book.state != ItemState.unmonitored || book.hasFile) continue;
    final age = _daysSince(book, today);
    if (age != null && age >= 0 && age <= bookDiscoverDays) {
      fresh.add((book, age));
    }
  }
  fresh.sort((a, b) {
    final byAge = a.$2.compareTo(b.$2);
    return byAge != 0 ? byAge : a.$1.sortTitle.compareTo(b.$1.sortTitle);
  });
  return [for (final entry in fresh.take(bookDiscoverLimit)) entry.$1];
}

List<Book> comingSoon(List<Book> books, DateTime today) {
  final ahead = <(Book, int)>[];
  for (final book in books) {
    if (book.hasFile) continue;
    final age = _daysSince(book, today);
    if (age != null && age < 0 && age >= -bookDiscoverDays) {
      ahead.add((book, -age));
    }
  }
  ahead.sort((a, b) {
    final byDays = a.$2.compareTo(b.$2);
    return byDays != 0 ? byDays : a.$1.sortTitle.compareTo(b.$1.sortTitle);
  });
  return [for (final entry in ahead.take(bookDiscoverLimit)) entry.$1];
}

final class GenreCount {
  const GenreCount(this.name, this.count);

  final String name;

  final int count;
}

String _genreKey(String name) => name.trim().toLowerCase();

List<GenreCount> genreCounts(List<Book> books) {
  final names = <String, String>{};
  final counts = <String, int>{};
  for (final book in books) {
    final seen = <String>{};
    for (final genre in book.genres) {
      final key = _genreKey(genre);
      if (key.isEmpty || !seen.add(key)) continue;
      names.putIfAbsent(key, () => genre.trim());
      counts.update(key, (count) => count + 1, ifAbsent: () => 1);
    }
  }
  final all = [
    for (final entry in counts.entries)
      GenreCount(names[entry.key]!, entry.value),
  ];
  all.sort((a, b) {
    final byCount = b.count.compareTo(a.count);
    return byCount != 0
        ? byCount
        : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return all.take(genreChipLimit).toList();
}

List<Book> booksOfGenre(List<Book> books, String genre) {
  final key = _genreKey(genre);
  final found = [
    for (final book in books)
      if (book.genres.any((each) => _genreKey(each) == key)) book,
  ];
  found.sort((a, b) {
    final left = a.releaseDate;
    final right = b.releaseDate;
    if (left != null && right != null) {
      final byDate = right.compareTo(left);
      if (byDate != 0) return byDate;
    } else if (left != null) {
      return -1;
    } else if (right != null) {
      return 1;
    }
    return a.sortTitle.compareTo(b.sortTitle);
  });
  return found;
}

final class SeriesWindow {
  const SeriesWindow({required this.authors, required this.total});

  final List<ItemRef> authors;

  final int total;

  bool get partial => total > authors.length;
}

SeriesWindow seriesWindow(List<Book> books) {
  final newest = <ItemRef, DateTime?>{};
  for (final book in books) {
    final author = book.parent;
    final series = book.seriesTitle;
    if (author == null || !book.hasFile) continue;
    if (series == null || series.trim().isEmpty) continue;
    final added = book.addedAt;
    final held = newest[author];
    if (!newest.containsKey(author) ||
        (added != null && (held == null || added.isAfter(held)))) {
      newest[author] = added;
    }
  }
  final ordered = newest.keys.toList()
    ..sort((a, b) {
      final left = newest[a];
      final right = newest[b];
      if (left != null && right != null) {
        final byDate = right.compareTo(left);
        if (byDate != 0) return byDate;
      } else if (left != null) {
        return -1;
      } else if (right != null) {
        return 1;
      }
      return a.remoteId.compareTo(b.remoteId);
    });
  return SeriesWindow(
    authors: ordered.take(seriesAuthorLimit).toList(),
    total: ordered.length,
  );
}

final class NextInSeries {
  const NextInSeries({
    required this.book,
    required this.seriesTitle,
    required this.position,
  });

  final Book book;

  final String seriesTitle;

  final String? position;
}

List<NextInSeries> nextInSeries(
  List<Book> books,
  Iterable<List<BookSeries>> read,
) {
  final byId = {
    for (final book in books)
      if (book.ref.kind == MediaKind.book) book.ref.remoteId: book,
  };
  final found = <NextInSeries>[];
  final shown = <(int, String)>{};
  for (final all in read) {
    for (final series in all) {
      final next = _nextOf(series, byId);
      if (next == null) continue;
      if (!shown.add((next.book.ref.remoteId, series.title))) continue;
      found.add(next);
    }
  }
  found.sort((a, b) {
    final byTitle = a.seriesTitle.toLowerCase().compareTo(
      b.seriesTitle.toLowerCase(),
    );
    return byTitle != 0
        ? byTitle
        : a.book.ref.remoteId.compareTo(b.book.ref.remoteId);
  });
  return found.take(bookDiscoverLimit).toList();
}

NextInSeries? _nextOf(BookSeries series, Map<int, Book> byId) {
  final placed = <int, BookSeriesEntry>{};
  for (final entry in series.entries) {
    if (entry.order <= 0) continue;
    placed.putIfAbsent(entry.bookId, () => entry);
  }
  final ranked = placed.values.toList()
    ..sort((a, b) => a.order.compareTo(b.order));
  var highest = -1;
  for (var index = 0; index < ranked.length; index++) {
    if (byId[ranked[index].bookId]?.hasFile ?? false) highest = index;
  }
  if (highest < 0) return null;
  for (var index = highest + 1; index < ranked.length; index++) {
    if (ranked[index].order == ranked[highest].order) continue;
    final book = byId[ranked[index].bookId];
    if (book == null || book.hasFile) return null;
    final position = ranked[index].position;
    return NextInSeries(
      book: book,
      seriesTitle: series.title,
      position: position == null || position.isEmpty ? null : position,
    );
  }
  return null;
}
