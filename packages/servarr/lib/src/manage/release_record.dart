import 'package:core/core.dart';

import '../json_reading.dart';
import '../records/protocol_record.dart';
import '../records/quality_record.dart';

Release releaseRecord(
  JsonObject record,
  Map<String, int> target, {
  bool flags = false,
}) => Release(
  guid: requireString(record, 'guid'),
  indexerId: requireInt(record, 'indexerId'),
  indexer: optionalString(record, 'indexer') ?? '',
  title: optionalString(record, 'title') ?? '',
  protocol: recordProtocol(record['protocol']),
  size: optionalNumber(record, 'size')?.toInt() ?? 0,
  ageHours: optionalNumber(record, 'ageHours')?.toDouble() ?? 0,
  quality: recordQuality(record['quality']),
  languages: [
    if (record['languages'] case final List<Object?> languages)
      for (final language in languages)
        if (language case {'id': final int id, 'name': final String name})
          Language(id: id, name: name),
  ],
  score: optionalNumber(record, 'customFormatScore')?.toInt() ?? 0,
  seeders: optionalNumber(record, 'seeders')?.toInt(),
  leechers: optionalNumber(record, 'leechers')?.toInt(),
  rejections: [
    if (record['rejections'] case final List<Object?> rejections)
      ...rejections.whereType<String>(),
  ],
  rawJson: record,
  searchTarget: target,
  downloadAllowed: record['downloadAllowed'] != false,
  numbering: _numbering(record),
  flags: flags ? _flags(record['indexerFlags']) : const {},
  fullSeason: record['fullSeason'] == true,
  qualityWeight: optionalNumber(record, 'qualityWeight')?.toInt(),
);

Set<ReleaseFlag> _flags(Object? value) => switch (value) {
  final int bits when bits > 0 => ReleaseFlag.fromBits(bits),
  _ => const {},
};

ReleaseNumbering? _numbering(JsonObject record) {
  List<int> numbers(String field) => [
    if (record[field] case final List<Object?> values)
      ...values.whereType<int>(),
  ];
  final absolute = numbers('absoluteEpisodeNumbers');
  if (absolute.isEmpty) return null;
  final episodes = numbers('episodeNumbers');
  final fullSeason = record['fullSeason'] == true;
  final named = episodes.isNotEmpty || fullSeason || record['special'] == true;
  return ReleaseNumbering(
    absoluteEpisodeNumbers: absolute,
    seasonNumber: switch (record['seasonNumber']) {
      0 when !named => null,
      final int number when number >= 0 => number,
      _ => null,
    },
    episodeNumbers: episodes,
    fullSeason: fullSeason,
  );
}
