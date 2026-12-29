library;

import 'package:core/core.dart';

import 'health_text.dart';
import 'poster_image.dart';

JsonObject _object(Object? json) =>
    json is JsonObject ? json : throw const FormatException('Not an object');

List<JsonObject> _objects(Object? json) => json is List<Object?>
    ? [for (final entry in json) _object(entry)]
    : throw const FormatException('Not a list');

List<JsonObject> dataRecords(Object? json) => _objects(_object(json)['data']);

ResultPage<T> pageOf<T>(
  Object? json,
  T Function(JsonObject record) read, {
  required int page,
  required int length,
}) {
  final total = _requireInt(_object(json), 'total');
  return ResultPage(
    items: dataRecords(json).map(read).toList(),
    page: page,
    hasMore: page * length < total,
    total: total,
  );
}

int wantedTotal(Object? json) {
  final total = _requireInt(_object(json), 'total');
  return total >= 0
      ? total
      : throw const FormatException('A count is negative');
}

HealthIssue healthIssue(JsonObject record) => HealthIssue(
  source: tidyHealthText(_requireString(record, 'object')) ?? '',
  level: HealthLevel.warning,
  message: tidyHealthText(_requireString(record, 'issue')) ?? '',
);

SubtitleCompanions companions(Object? json) {
  final status = _object(_object(json)['data']);
  String? version(String field) => switch (status[field]) {
    final String text
        when text.trim().isNotEmpty && text.trim().toLowerCase() != 'unknown' =>
      text,
    _ => null,
  };
  return SubtitleCompanions(
    seriesVersion: version('sonarr_version'),
    movieVersion: version('radarr_version'),
  );
}

int _requireInt(JsonObject record, String field) => switch (record[field]) {
  final int value => value,
  _ => throw const FormatException('A number is missing'),
};

String _requireString(JsonObject record, String field) =>
    switch (record[field]) {
      final String value => value,
      _ => throw const FormatException('A text is missing'),
    };

String? _text(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

List<String> _texts(Object? value) =>
    value is List<Object?> ? value.whereType<String>().toList() : const [];

SubtitleLanguage _language(JsonObject record) => SubtitleLanguage(
  code: _requireString(record, 'code2'),
  name: _text(record['name']),
  forced: record['forced'] == true,
  hi: record['hi'] == true,
);

List<SubtitleLanguage> _missing(JsonObject record) =>
    switch (record['missing_subtitles']) {
      final List<Object?> list => _objects(list).map(_language).toList(),
      _ => const [],
    };

List<SubtitleFile> _files(
  JsonObject record,
  SubtitleMediaType type,
  int mediaId, {
  int? seriesId,
}) => switch (record['subtitles']) {
  final List<Object?> list => [
    for (final file in _objects(list))
      if (_text(file['path']) case final path?)
        SubtitleFile(
          mediaType: type,
          mediaId: mediaId,
          seriesId: seriesId,
          path: path,
          language: _language(file),
        ),
  ],
  _ => const [],
};

bool? _hasProfile(JsonObject record) =>
    record.containsKey('profileId') ? record['profileId'] is int : null;

int? _profileId(JsonObject record) {
  final id = record['profileId'];
  return id is int && id >= 0 ? id : null;
}

bool? _flag(Object? value) => value is bool ? value : null;

int? _count(Object? value) => value is int && value >= 0 ? value : null;

int? _year(Object? value) => value is String ? int.tryParse(value) : null;

SubtitleTitle movieTitle(JsonObject record) {
  final id = _requireInt(record, 'radarrId');
  final missing = _missing(record);
  return SubtitleTitle(
    media: SubtitleMedia.movie(id),
    title: _requireString(record, 'title'),
    year: _year(record['year']),
    missing: missing,
    missingCount: missing.length,
    files: _files(record, SubtitleMediaType.movie, id),
    videoPath: _text(record['path']),
    hasProfile: _hasProfile(record),
    profileId: _profileId(record),
    monitored: _flag(record['monitored']),
    poster: recordedPoster(record['poster'], kind: SubtitleKind.movie, id: id),
  );
}

SubtitleTitle seriesTitle(JsonObject record) {
  final id = _requireInt(record, 'sonarrSeriesId');
  return SubtitleTitle(
    media: SubtitleMedia.series(id),
    title: _requireString(record, 'title'),
    year: _year(record['year']),
    missingCount: switch (record['episodeMissingCount']) {
      final int count => count,
      _ => 0,
    },
    episodeFileCount: _count(record['episodeFileCount']),
    hasProfile: _hasProfile(record),
    profileId: _profileId(record),
    monitored: _flag(record['monitored']),
    lastAired: _text(record['lastAired']),
    poster: recordedPoster(record['poster'], kind: SubtitleKind.series, id: id),
  );
}

SubtitleTitle episodeTitle(JsonObject record) {
  final seriesId = _requireInt(record, 'sonarrSeriesId');
  final episodeId = _requireInt(record, 'sonarrEpisodeId');
  final missing = _missing(record);
  return SubtitleTitle(
    media: SubtitleMedia.episode(seriesId: seriesId, episodeId: episodeId),
    title:
        '${switch (_count(record['season'])) {
          final season? => '${season}x',
          null => '',
        }}${_requireInt(record, 'episode')}'
        ' - ${_requireString(record, 'title')}',
    missing: missing,
    missingCount: missing.length,
    files: _files(
      record,
      SubtitleMediaType.episode,
      episodeId,
      seriesId: seriesId,
    ),
    season: _count(record['season']),
    monitored: _flag(record['monitored']),
    hasVideoFile: record.containsKey('path')
        ? _text(record['path']) != null
        : null,
    videoPath: _text(record['path']),
  );
}

SubtitleMedia _media(JsonObject record, SubtitleMediaType type) =>
    switch (type) {
      SubtitleMediaType.movie => SubtitleMedia.movie(
        _requireInt(record, 'radarrId'),
      ),
      SubtitleMediaType.episode => SubtitleMedia.episode(
        seriesId: _requireInt(record, 'sonarrSeriesId'),
        episodeId: _requireInt(record, 'sonarrEpisodeId'),
      ),
    };

String _listedTitle(JsonObject record, SubtitleMediaType type) =>
    switch (type) {
      SubtitleMediaType.movie => _requireString(record, 'title'),
      SubtitleMediaType.episode => [
        _requireString(record, 'seriesTitle'),
        ?_text(record['episode_number']),
        ?_text(record['episodeTitle']),
      ].join(' - '),
    };

SubtitleWant wantRecord(JsonObject record, SubtitleMediaType type) =>
    SubtitleWant(
      media: _media(record, type),
      title: _listedTitle(record, type),
      missing: _missing(record),
      seriesTitle: switch (type) {
        SubtitleMediaType.episode => _text(record['seriesTitle']),
        SubtitleMediaType.movie => null,
      },
    );

SubtitleHistoryEvent historyRecord(
  JsonObject record,
  SubtitleMediaType type, {
  DateTime? now,
}) => SubtitleHistoryEvent(
  whenText: [
    ?_text(record['timestamp']),
    ?_text(record['parsed_timestamp']),
  ].join(', '),
  mediaRef: _media(record, type),
  title: _listedTitle(record, type),
  language: switch (record['language']) {
    final JsonObject language when language['code2'] is String => _language(
      language,
    ),
    _ => const SubtitleLanguage(code: ''),
  },
  provider: _text(record['provider']),
  score: _text(record['score']),
  action: _text(record['description']) ?? '',
  kind: SubtitleAction.fromWire(record['action']),
  blacklisted: record['blacklisted'] == true,
  upgradable: record['upgradable'] == true,
  blacklistSource: _blacklistSource(record),
  when: parseServerClock(_text(record['parsed_timestamp']), now: now),
);

SubtitleBlacklistSource? _blacklistSource(JsonObject record) =>
    switch (_text(record['subtitles_path'])) {
      final path? => SubtitleBlacklistSource(
        path: path,
        subsId: _text(record['subs_id']),
      ),
      null => null,
    };

SubtitleBlacklistEntry blacklistRecord(
  JsonObject record,
  SubtitleMediaType type,
) => SubtitleBlacklistEntry(
  whenText: [
    ?_text(record['timestamp']),
    ?_text(record['parsed_timestamp']),
  ].join(', '),
  mediaRef: switch (type) {
    SubtitleMediaType.movie => SubtitleMedia.movie(
      _requireInt(record, 'radarrId'),
    ),
    SubtitleMediaType.episode => SubtitleMedia.series(
      _requireInt(record, 'sonarrSeriesId'),
    ),
  },
  title: _listedTitle(record, type),
  language: switch (record['language']) {
    final JsonObject language when language['code2'] is String => _language(
      language,
    ),
    _ => const SubtitleLanguage(code: ''),
  },
  provider: _text(record['provider']),
  subsId: _text(record['subs_id']),
);

ResultPage<SubtitleBlacklistEntry> blacklistPage(
  Object? json,
  SubtitleMediaType type, {
  required int page,
  int? length,
}) {
  final entries = dataRecords(json)
      .map((record) => blacklistRecord(record, type))
      .toList();
  return ResultPage(
    items: entries,
    page: page,
    hasMore: length != null && entries.length >= length,
  );
}

SubtitleCandidate candidateRecord(JsonObject record) => SubtitleCandidate(
  provider: _requireString(record, 'provider'),
  language: SubtitleLanguage(
    code: _requireString(record, 'language').split(':').first,
    forced: record['forced'] == 'True',
    hi: record['hearing_impaired'] == 'True',
  ),
  score: switch (record['score']) {
    final num score => score.toDouble(),
    _ => throw const FormatException('A score is missing'),
  },
  matches: _texts(record['matches']),
  dontMatches: _texts(record['dont_matches']),
  releases: _texts(record['release_info']),
  uploader: _text(record['uploader']),
  originalFormat: switch (record['original_format']) {
    null => 'False',
    _ => _requireString(record, 'original_format'),
  },
  token: _requireString(record, 'subtitle'),
);

final _serverClock = RegExp(
  r'^(\d{1,2})/(\d{1,2})/(\d{2}) (\d{1,2}):(\d{2}):(\d{2})$',
);

DateTime? parseServerClock(String? text, {DateTime? now}) {
  final match = text == null ? null : _serverClock.firstMatch(text.trim());
  if (match == null) return null;
  final [month, day, year, hour, minute, second] = [
    for (var group = 1; group <= 6; group++) int.parse(match.group(group)!),
  ];
  final fullYear = 2000 + year;
  final check = DateTime.utc(fullYear, month, day, hour, minute, second);
  final valid =
      check.year == fullYear &&
      check.month == month &&
      check.day == day &&
      check.hour == hour &&
      minute < 60 &&
      second < 60;
  if (!valid) return null;
  final moment = DateTime(fullYear, month, day, hour, minute, second);
  final limit = (now ?? DateTime.now()).add(const Duration(days: 1));
  return moment.isAfter(limit) ? null : moment;
}
