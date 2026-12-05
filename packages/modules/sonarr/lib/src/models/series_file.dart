library;

import 'package:core/core.dart';

import 'json_fields.dart';

final class SeriesFile {
  const SeriesFile({
    required this.id,
    required this.seasonNumber,
    required this.relativePath,
    required this.path,
    required this.size,
    this.quality,
    this.revision,
    this.languages = const [],
    this.releaseGroup,
    this.sceneName,
    this.cutoffNotMet,
    this.customFormats = const [],
    this.customFormatScore,
    this.addedAt,
    this.video,
    this.audio,
    this.subtitles,
    this.runTime,
  });

  final int id;

  final int seasonNumber;

  final String relativePath;

  final String path;

  final int size;

  final Quality? quality;

  final JsonObject? revision;

  final List<Language> languages;

  final String? releaseGroup;

  final String? sceneName;

  final bool? cutoffNotMet;

  final List<String> customFormats;

  final int? customFormatScore;

  final DateTime? addedAt;

  final String? video;

  final String? audio;

  final String? subtitles;

  final String? runTime;
}

SeriesFile readSeriesFile(JsonObject record) {
  final media = switch (record['mediaInfo']) {
    final JsonObject media => media,
    _ => const <String, Object?>{},
  };
  final path = requireText(record, 'path');
  return SeriesFile(
    id: requireInt(record, 'id'),
    seasonNumber: requireInt(record, 'seasonNumber'),
    relativePath: optionalText(record, 'relativePath') ?? path,
    path: path,
    size: optionalNumber(record, 'size')?.toInt() ?? 0,
    quality: switch (record['quality']) {
      {'quality': {'id': final int id, 'name': final String name}} => Quality(
        id: id,
        name: name,
      ),
      _ => null,
    },
    revision: switch (record['quality']) {
      {'revision': final JsonObject revision} => revision,
      _ => null,
    },
    languages: [
      if (record['languages'] case final List<Object?> languages)
        for (final language in languages)
          if (language case {'id': final int id, 'name': final String name})
            Language(id: id, name: name),
    ],
    releaseGroup: optionalText(record, 'releaseGroup'),
    sceneName: optionalText(record, 'sceneName'),
    cutoffNotMet: switch (record['qualityCutoffNotMet']) {
      final bool value => value,
      _ => null,
    },
    customFormats: [
      if (record['customFormats'] case final List<Object?> formats)
        for (final format in formats.whereType<JsonObject>())
          ?optionalText(format, 'name'),
    ],
    customFormatScore: switch (record['customFormatScore']) {
      final int score => score,
      _ => null,
    },
    addedAt: DateTime.tryParse(optionalText(record, 'dateAdded') ?? '')
        ?.toUtc(),
    video: _words([
      optionalText(media, 'videoCodec'),
      optionalText(media, 'resolution'),
      optionalText(media, 'videoDynamicRangeType'),
    ]),
    audio: _words([
      optionalText(media, 'audioCodec'),
      switch (optionalNumber(media, 'audioChannels')) {
        final channels? when channels > 0 => '${channels.toDouble()}',
        _ => null,
      },
      optionalText(media, 'audioLanguages'),
    ]),
    subtitles: optionalText(media, 'subtitles'),
    runTime: optionalText(media, 'runTime'),
  );
}

String? _words(List<String?> words) {
  final text = words.nonNulls.where((word) => word.isNotEmpty).join(' ');
  return text.isEmpty ? null : text;
}

final class QualityChoice {
  const QualityChoice({required this.quality, required this.definition});

  final Quality quality;

  final JsonObject definition;
}

final class FileChoices {
  const FileChoices({required this.qualities, required this.languages});

  final List<QualityChoice> qualities;

  final List<Language> languages;
}

final class FileChange {
  const FileChange({this.quality, this.languages, this.releaseGroup});

  final QualityChoice? quality;

  final List<Language>? languages;

  final String? releaseGroup;

  bool get isEmpty =>
      quality == null && languages == null && releaseGroup == null;
}

FileChoices readFileChoices(
  List<JsonObject> definitions,
  List<JsonObject> languages,
) => FileChoices(
  qualities: [
    for (final record in definitions)
      if (record['quality'] case {'id': final int id, 'name': final String name}
          when record['quality'] is JsonObject)
        QualityChoice(
          quality: Quality(id: id, name: name),
          definition: record['quality']! as JsonObject,
        ),
  ],
  languages: [
    for (final record in languages)
      if (record case {'id': final int id, 'name': final String name})
        if (id >= 0) Language(id: id, name: name),
  ],
);

List<JsonObject> fileChanges(List<SeriesFile> files, FileChange change) => [
  for (final file in files)
    {
      'id': file.id,
      if (change.quality case final choice?)
        'quality': {'quality': choice.definition, 'revision': ?file.revision},
      if (change.languages case final languages?)
        'languages': [
          for (final language in languages)
            {'id': language.id, 'name': language.name},
        ],
      'releaseGroup': ?change.releaseGroup,
    },
];
