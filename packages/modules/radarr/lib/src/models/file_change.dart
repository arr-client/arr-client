library;

import 'package:core/core.dart';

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
      if (record['quality'] case final JsonObject quality)
        if (quality case {'id': final int id, 'name': final String name})
          QualityChoice(
            quality: Quality(id: id, name: name),
            definition: quality,
          ),
  ],
  languages: [
    for (final record in languages)
      if (record case {'id': final int id, 'name': final String name})
        if (id >= 0) Language(id: id, name: name),
  ],
);

JsonObject fileChange(MediaFile file, FileChange change) => {
  'movieFileIds': [file.id],
  if (change.quality case final choice?)
    'quality': {
      'quality': choice.definition,
      'revision': ?file.qualityRevision,
    },
  if (change.languages case final languages?)
    'languages': [
      for (final language in languages)
        {'id': language.id, 'name': language.name},
    ],
  'releaseGroup': ?change.releaseGroup,
};
