import 'package:core/core.dart';

import 'json_fields.dart';

MediaFile readMediaFile(JsonObject record) {
  final info = switch (record['mediaInfo']) {
    final JsonObject info => info,
    _ => const <String, Object?>{},
  };
  final path = requireText(record, 'path');
  return MediaFile(
    id: requireInt(record, 'id'),
    path: path,
    relativePath: optionalText(record, 'relativePath'),
    size: switch (record['size']) {
      final int size => size,
      _ => 0,
    },
    quality: switch (record['quality']) {
      {'quality': {'id': final int id, 'name': final String name}} => Quality(
        id: id,
        name: name,
      ),
      _ => null,
    },
    qualityRevision: switch (record['quality']) {
      {'revision': final JsonObject revision} => revision,
      _ => null,
    },
    languages: [
      for (final language in objectsIn(record, 'languages'))
        if (language case {'id': final int id, 'name': final String name})
          Language(id: id, name: name),
    ],
    addedAt: DateTime.tryParse(optionalText(record, 'dateAdded') ?? '')
        ?.toUtc(),
    releaseGroup: optionalText(record, 'releaseGroup'),
    sceneName: optionalText(record, 'sceneName'),
    qualityCutoffNotMet: record['qualityCutoffNotMet'] == true,
    customFormats: [
      for (final format in objectsIn(record, 'customFormats'))
        ?optionalText(format, 'name'),
    ],
    customFormatScore: switch (record['customFormatScore']) {
      final int score => score,
      _ => null,
    },
    video: _joined([
      optionalText(info, 'videoCodec'),
      optionalText(info, 'resolution'),
    ]),
    videoBitDepth: switch (info['videoBitDepth']) {
      final int depth when depth > 0 => depth,
      _ => null,
    },
    dynamicRange:
        optionalText(info, 'videoDynamicRangeType') ??
        optionalText(info, 'videoDynamicRange'),
    audio: _joined([
      optionalText(info, 'audioCodec'),
      switch (info['audioChannels']) {
        final num channels when channels > 0 => '$channels',
        _ => null,
      },
    ]),
    audioLanguages: optionalText(info, 'audioLanguages'),
    subtitles: optionalText(info, 'subtitles'),
    mediaRunTime: optionalText(info, 'runTime'),
  );
}

String? _joined(List<String?> parts) {
  final text = parts.nonNulls.join(' ');
  return text.isEmpty ? null : text;
}
