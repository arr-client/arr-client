import 'package:core/core.dart';

import 'json_fields.dart';
import 'media_record.dart';

QueueAlbum? queueAlbum(JsonObject record) {
  final album = record['album'];
  if (album is! JsonObject) return null;
  final title = optionalText(album, 'title');
  if (title == null) return null;
  return QueueAlbum(
    title: title,
    artist: optionalText(objectIn(record, 'artist'), 'artistName'),
    images: readImages(album['images']),
  );
}

QueueDetails queueDetails(JsonObject record) => QueueDetails(
  seriesTitle: optionalText(objectIn(record, 'artist'), 'artistName'),
  indexer: optionalText(record, 'indexer'),
  added: optionalTime(record, 'added'),
  estimatedCompletion: optionalTime(record, 'estimatedCompletionTime'),
  customFormatScore: switch (record['customFormatScore']) {
    final int score => score,
    _ => null,
  },
  outputPath: optionalText(record, 'outputPath'),
);
