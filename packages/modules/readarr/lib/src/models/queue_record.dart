library;

import 'package:core/core.dart';

import 'json_fields.dart';
import 'media_record.dart';

QueueBook? queueBook(JsonObject record) {
  final title = optionalText(objectIn(record, 'book'), 'title');
  if (title == null) return null;
  return QueueBook(
    title: title,
    author: optionalText(objectIn(record, 'author'), 'authorName'),
    images: embeddedBookImages(record),
  );
}

QueueDetails queueDetails(JsonObject record) => QueueDetails(
  seriesTitle: optionalText(objectIn(record, 'author'), 'authorName'),
  indexer: optionalText(record, 'indexer'),
  added: optionalTime(record, 'added'),
  estimatedCompletion: optionalTime(record, 'estimatedCompletionTime'),
  customFormatScore: switch (record['customFormatScore']) {
    final int score => score,
    _ => null,
  },
  outputPath: optionalText(record, 'outputPath'),
);
