library;

import 'package:core/core.dart';

import 'json_fields.dart';

final class SeriesEntry {
  const SeriesEntry({required this.bookId, required this.order, this.position});

  final int bookId;

  final int order;

  final String? position;
}

final class AuthorSeries {
  const AuthorSeries({
    required this.id,
    required this.title,
    required this.entries,
  });

  final int id;

  final String title;

  final List<SeriesEntry> entries;
}

List<AuthorSeries> readSeries(List<JsonObject> records) {
  final series = [
    for (final record in records)
      AuthorSeries(
        id: requireInt(record, 'id'),
        title: requireText(record, 'title'),
        entries: _entries(record['links']),
      ),
  ];
  return series..sort(
    (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
  );
}

List<SeriesEntry> _entries(Object? links) {
  final entries = [
    if (links case final List<Object?> values)
      for (final link in values.whereType<JsonObject>())
        SeriesEntry(
          bookId: requireInt(link, 'bookId'),
          order: optionalNumber(link, 'seriesPosition')?.toInt() ?? 0,
          position: optionalText(link, 'position'),
        ),
  ];
  return entries..sort((a, b) {
    final byOrder = a.order.compareTo(b.order);
    if (byOrder != 0) return byOrder;
    final first = double.tryParse(a.position ?? '') ?? double.infinity;
    final second = double.tryParse(b.position ?? '') ?? double.infinity;
    return first.compareTo(second);
  });
}
