library;

import 'dart:convert';

import 'package:core/core.dart';

import '../api/refusals.dart';
import '../api/seerr_api.dart';
import 'server.dart';

const _posterSize = 'w500';

const backdropSize = 'w780';

final _posterPath = RegExp(r'^(/[A-Za-z0-9_-][A-Za-z0-9._-]*)+$');

JsonObject asObject(Object? value) =>
    value is JsonObject ? value : throw const FormatException('Not an object');

List<JsonObject> asObjects(Object? value) => value is List<Object?>
    ? [for (final entry in value) asObject(entry)]
    : throw const FormatException('Not a list');

int requireInt(JsonObject object, String field) => switch (object[field]) {
  final int value => value,
  _ => throw const FormatException('A number is missing'),
};

String requireString(JsonObject object, String field) =>
    switch (object[field]) {
      final String value => value,
      _ => throw const FormatException('A text is missing'),
    };

int? _problemNumber(Object? value) => switch (value) {
  final int number when number > 0 => number,
  _ => null,
};

DateTime _requireTime(JsonObject object, String field) =>
    DateTime.parse(requireString(object, field));

Result<T, ServiceFailure> reading<T>(T Function() read) {
  try {
    return Ok(read());
  } on FormatException {
    return const Err(MalformedResponse());
  }
}

Result<T, ServiceFailure> decode<T>(
  ServiceResponse response,
  T Function(JsonObject object) read,
) => reading(() => read(asObject(jsonObjectOf(response))));

ServiceResult<T> readRecord<T>(
  SeerrApi api,
  String path,
  T Function(JsonObject object) read, {
  Map<String, List<String>> query = const {},
  Duration? timeout,
}) async => switch (await api.read(path, query: query, timeout: timeout)) {
  Err(:final error) => Err(error.failure),
  Ok(:final value) => decode(value, read),
};

ServiceResult<List<T>> readRecords<T>(
  SeerrApi api,
  String path,
  T Function(JsonObject object) read,
) async => switch (await api.read(path)) {
  Err(:final error) => Err(error.failure),
  Ok(:final value) => reading(() {
    final Object? list;
    try {
      list = jsonDecode(value.text);
    } on FormatException {
      throw const FormatException('Not JSON');
    }
    return [for (final entry in asObjects(list)) read(entry)];
  }),
};

DiscoveryMediaType? mediaTypeOf(Object? name) => switch (name) {
  'movie' => DiscoveryMediaType.movie,
  'tv' => DiscoveryMediaType.series,
  _ => null,
};

String wireName(DiscoveryMediaType type) => switch (type) {
  DiscoveryMediaType.movie => 'movie',
  DiscoveryMediaType.series => 'tv',
};

final _dayPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})');

DateTime? _day(Object? value) {
  if (value is! String) return null;
  final match = _dayPattern.firstMatch(value);
  if (match == null) return null;
  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  final date = DateTime(year, month, day);
  return date.year == year && date.month == month && date.day == day
      ? date
      : null;
}

String? _text(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

String titleName(JsonObject object, DiscoveryMediaType type) =>
    requireString(object, type == DiscoveryMediaType.movie ? 'title' : 'name');

double? voteRating(JsonObject object) {
  final average = object['voteAverage'];
  final count = object['voteCount'];
  if (average is! num || count is! int || count <= 0) return null;
  final value = average.toDouble();
  if (!value.isFinite || value <= 0 || value > 10) return null;
  return value;
}

DiscoveryTitle discoveryTitle(
  JsonObject object,
  DiscoveryMediaType type, {
  required SeerrServer server,
  required bool? cacheImages,
}) {
  final media = switch (object['mediaInfo']) {
    null => null,
    final info => asObject(info),
  };
  final requests = switch (media?['requests']) {
    null => const <JsonObject>[],
    final list => asObjects(list),
  };
  final date =
      object[type == DiscoveryMediaType.movie ? 'releaseDate' : 'firstAirDate'];
  final externalIds = object['externalIds'];
  final tvdbId =
      (externalIds is JsonObject ? externalIds['tvdbId'] : null) ??
      media?['tvdbId'];
  return DiscoveryTitle(
    tmdbId: requireInt(object, 'id'),
    mediaId: media == null ? null : requireInt(media, 'id'),
    mediaType: type,
    title: titleName(object, type),
    tvdbId: tvdbId is int ? tvdbId : null,
    year: date is String && date.length >= 4
        ? int.tryParse(date.substring(0, 4))
        : null,
    releaseDate: _day(date),
    rating: voteRating(object),
    overview: _text(object['overview']),
    genreIds: [
      if (object['genreIds'] case final List<Object?> ids)
        for (final id in ids)
          if (id is int) id,
    ],
    poster: _poster(object['posterPath'], server, cacheImages),
    backdrop: tmdbPicture(
      MediaImageType.fanart,
      object['backdropPath'],
      backdropSize,
      server,
      cacheImages,
    ),
    availability: server.availability(media?['status']),
    availability4k: server.availability(media?['status4k']),
    requestStatus: _newestStatus(requests, is4k: false),
    requestStatus4k: _newestStatus(requests, is4k: true),
    hasActiveRequest: media?['hasActiveRequest'] == true,
    requests: [
      for (final request in requests)
        if (request['id'] case final int id)
          ExistingRequest(
            id: id,
            status: requestStatusOf(request['status']),
            is4k: request['is4k'] == true,
            requestedById: switch (request['requestedBy']) {
              {'id': final int user} => user,
              _ => null,
            },
          ),
    ],
  );
}

MediaImage? _poster(Object? path, SeerrServer server, bool? cacheImages) =>
    tmdbPicture(MediaImageType.poster, path, _posterSize, server, cacheImages);

MediaImage? tmdbPicture(
  MediaImageType type,
  Object? path,
  String size,
  SeerrServer server,
  bool? cacheImages,
) {
  if (cacheImages == null || path is! String || !_posterPath.hasMatch(path)) {
    return null;
  }
  return cacheImages
      ? MediaImage(type: type, instancePath: server.proxiedPoster(size, path))
      : MediaImage(
          type: type,
          remoteUrl: Uri.https('image.tmdb.org', 't/p/$size$path'),
        );
}

RequestStatus? _newestStatus(List<JsonObject> requests, {required bool is4k}) {
  JsonObject? newest;
  for (final request in requests) {
    if ((request['is4k'] == true) == is4k &&
        (newest == null ||
            requireInt(request, 'id') > requireInt(newest, 'id'))) {
      newest = request;
    }
  }
  return newest == null ? null : requestStatusOf(newest['status']);
}

RequestStatus requestStatusOf(Object? number) => switch (number) {
  1 => RequestStatus.pending,
  2 => RequestStatus.approved,
  3 => RequestStatus.declined,
  4 => RequestStatus.failed,
  5 => RequestStatus.completed,
  _ => RequestStatus.unknown,
};

ServiceUser serviceUser(Object? value) {
  final user = asObject(value);
  final name = user['displayName'];
  return ServiceUser(
    id: requireInt(user, 'id'),
    name: name is String && !_looksLikeEmail(name) ? name : '',
  );
}

final _email = RegExp(r'@.*\.');

bool _looksLikeEmail(String text) => _email.hasMatch(text);

DiscoveryRef _mediaRef(JsonObject media) => DiscoveryRef(
  mediaType:
      mediaTypeOf(media['mediaType']) ??
      (throw const FormatException('Not a movie or series')),
  tmdbId: requireInt(media, 'tmdbId'),
);

DateTime? _optionalTime(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

final _timeLeft = RegExp(r'^(?:(\d{1,3})\.)?(\d{1,3}):(\d{2}):(\d{2})$');

final _fetchStatus = RegExp(r'^[A-Za-z][A-Za-z ]{0,39}$');

Duration? _timeLeftOf(Object? value) {
  if (value is! String) return null;
  final match = _timeLeft.firstMatch(value.trim());
  if (match == null) return null;
  return Duration(
    days: int.parse(match[1] ?? '0'),
    hours: int.parse(match[2]!),
    minutes: int.parse(match[3]!),
    seconds: int.parse(match[4]!),
  );
}

double? _fractionOf(Object? size, Object? left) {
  if (size is! num || left is! num || size <= 0 || left < 0) return null;
  return ((size - left) / size).clamp(0.0, 1.0).toDouble();
}

List<RequestFetch> _fetchesOf(Object? value) {
  if (value is! List<Object?>) return const [];
  return [
    for (final entry in value)
      if (entry is JsonObject)
        RequestFetch(
          fraction: _fractionOf(entry['size'], entry['sizeLeft']),
          timeLeft: _timeLeftOf(entry['timeLeft']),
          status: switch (entry['status']) {
            final String text when _fetchStatus.hasMatch(text.trim()) =>
              text
                  .trim()
                  .replaceAllMapped(RegExp('(?<=[a-z])(?=[A-Z])'), (_) => ' ')
                  .toLowerCase(),
            _ => null,
          },
        ),
  ];
}

String? _profileName(Object? value) => switch (value) {
  final String name when name.trim().isNotEmpty && name.length <= 200 =>
    name.trim(),
  _ => null,
};

MediaRequest mediaRequest(JsonObject object, SeerrServer server) {
  final media = asObject(object['media']);
  final is4k = object['is4k'] == true;
  return MediaRequest(
    createdAt: _optionalTime(object['createdAt']),
    fetches: _fetchesOf(media[is4k ? 'downloadStatus4k' : 'downloadStatus']),
    id: requireInt(object, 'id'),
    titleRef: _mediaRef(media),
    requestedBy: serviceUser(object['requestedBy']),
    status: requestStatusOf(object['status']),
    availability: server.availability(media[is4k ? 'status4k' : 'status']),
    is4k: is4k,
    profileName: _profileName(object['profileName']),
    updatedAt: switch (object['updatedAt']) {
      final String time => DateTime.tryParse(time),
      _ => null,
    },
    seasons: switch (object['seasons']) {
      null => const [],
      final seasons => [
        for (final season in asObjects(seasons))
          requireInt(season, 'seasonNumber'),
      ],
    },
  );
}

DiscoveryRef issueRef(JsonObject issue) => _mediaRef(asObject(issue['media']));

Issue issueRecord(
  JsonObject object, {
  required String title,
  bool withComments = false,
}) => Issue(
  id: requireInt(object, 'id'),
  type: switch (object['issueType']) {
    1 => IssueType.video,
    2 => IssueType.audio,
    3 => IssueType.subtitles,
    _ => IssueType.other,
  },
  status: switch (object['status']) {
    1 => IssueStatus.open,
    2 => IssueStatus.resolved,
    _ => IssueStatus.unknown,
  },
  mediaRef: issueRef(object),
  title: title,
  createdBy: serviceUser(object['createdBy']),
  createdAt: _requireTime(object, 'createdAt'),
  problemSeason: _problemNumber(object['problemSeason']),
  problemEpisode: _problemNumber(object['problemEpisode']),
  comments: [
    if (withComments)
      for (final comment in asObjects(object['comments']))
        IssueComment(
          id: requireInt(comment, 'id'),
          author: serviceUser(comment['user']),
          message: requireString(comment, 'message'),
          createdAt: _requireTime(comment, 'createdAt'),
        ),
  ],
);
