import 'package:core/core.dart';

import 'image_record.dart';
import 'json_fields.dart';

QueueMovie? queueMovie(JsonObject record) {
  final movie = record['movie'];
  if (movie is! JsonObject) return null;
  final title = optionalText(movie, 'title');
  if (title == null) return null;
  return QueueMovie(
    title: title,
    year: switch (movie['year']) {
      final int year when year > 0 => year,
      _ => null,
    },
    images: readImages(movie),
  );
}

QueueDetails queueDetails(JsonObject record) => QueueDetails(
  seriesTitle: switch (record['movie']) {
    final JsonObject movie => optionalText(movie, 'title'),
    _ => null,
  },
  indexer: optionalText(record, 'indexer'),
  added: _instant(record['added']),
  estimatedCompletion: _instant(record['estimatedCompletionTime']),
  languages: [
    for (final language in objectsIn(record, 'languages'))
      if (optionalText(language, 'name') case final name?)
        if (name != 'Unknown') name,
  ],
  customFormatScore: switch (record['customFormatScore']) {
    final int score => score,
    _ => null,
  },
  outputPath: optionalText(record, 'outputPath'),
);

DateTime? _instant(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;
