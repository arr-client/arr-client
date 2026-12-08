library;

import 'package:core/core.dart';

final class QualityChoice {
  const QualityChoice({required this.quality, required this.definition});

  final Quality quality;

  final JsonObject definition;
}

List<QualityChoice> readQualityChoices(List<JsonObject> definitions) => [
  for (final record in definitions)
    if (record['quality'] case final JsonObject quality)
      if (quality case {'id': final int id, 'name': final String name})
        QualityChoice(
          quality: Quality(id: id, name: name),
          definition: quality,
        ),
];
