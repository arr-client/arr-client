library;

import 'package:core/core.dart';

import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'statistics_logic.dart';

const authorSizeLimit = 10;

const mostMissingLimit = 10;

typedef AuthorSize = ({String title, int size, int books});

typedef AuthorGap = ({ItemRef ref, String title, int missing, int books});

List<AuthorGap> authorGaps(Iterable<Author> library) =>
    [
      for (final author in library)
        if (author.monitored &&
            author.bookCount - author.availableBookCount > 0)
          (
            ref: author.ref,
            title: author.title,
            missing: author.bookCount - author.availableBookCount,
            books: author.bookCount,
          ),
    ]..sort((a, b) {
      final byGap = b.missing.compareTo(a.missing);
      return byGap != 0 ? byGap : a.title.compareTo(b.title);
    });

final class BookStats {
  const BookStats._({
    required this.authorCount,
    required this.monitoredAuthors,
    required this.bookCount,
    required this.booksOnDisk,
    required this.missingBooks,
    required this.sizeOnDisk,
    required this.byProfile,
    required this.byTag,
    required this.biggest,
    required this.mostMissing,
  });

  factory BookStats.of(Iterable<Author> library) {
    var count = 0;
    var monitored = 0;
    var books = 0;
    var onDisk = 0;
    var missing = 0;
    var size = 0;
    for (final author in library) {
      count++;
      books += author.totalBookCount;
      onDisk += author.availableBookCount;
      size += author.sizeOnDisk;
      if (!author.monitored) continue;
      monitored++;
      final gap = author.bookCount - author.availableBookCount;
      if (gap > 0) missing += gap;
    }
    List<StatGroup> groups(Iterable<int> Function(Author author) keys) =>
        statGroups<int, Author>(
          null,
          library,
          keys,
          files: (author) => author.availableBookCount,
          size: (author) => author.sizeOnDisk,
        );
    final sized =
        [
          for (final author in library)
            if (author.sizeOnDisk > 0)
              (
                title: author.title,
                size: author.sizeOnDisk,
                books: author.availableBookCount,
              ),
        ]..sort((a, b) {
          final bySize = b.size.compareTo(a.size);
          return bySize != 0 ? bySize : a.title.compareTo(b.title);
        });
    return BookStats._(
      authorCount: count,
      monitoredAuthors: monitored,
      bookCount: books,
      booksOnDisk: onDisk,
      missingBooks: missing,
      sizeOnDisk: size,
      byProfile: groups((author) {
        final id = author.qualityProfileId;
        return id == null ? const [] : [id];
      }),
      byTag: groups((author) => author.tagIds),
      biggest: sized.take(authorSizeLimit).toList(),
      mostMissing: authorGaps(library).take(mostMissingLimit).toList(),
    );
  }

  final int authorCount;
  final int monitoredAuthors;
  final int bookCount;
  final int booksOnDisk;
  final int missingBooks;
  final int sizeOnDisk;
  final List<StatGroup> byProfile;
  final List<StatGroup> byTag;
  final List<AuthorSize> biggest;
  final List<AuthorGap> mostMissing;

  int get percentOnDisk => percentOf(booksOnDisk, bookCount);

  int get averageBookSize =>
      booksOnDisk == 0 ? 0 : (sizeOnDisk / booksOnDisk).round();
}
