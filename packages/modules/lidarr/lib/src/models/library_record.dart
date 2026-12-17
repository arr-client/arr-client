library;

import 'package:core/core.dart';

import 'json_fields.dart';
import 'media_record.dart';

ItemState artistState(
  JsonObject record, {
  required QueueEffect queue,
  required DateTime now,
}) {
  final last = optionalTime(objectIn(record, 'lastAlbum'), 'releaseDate');
  final next = optionalTime(objectIn(record, 'nextAlbum'), 'releaseDate');
  final waiting = next != null && releaseComesLater(next, now);
  final released = switch (last) {
    _ when waiting && _wanted(record) == 0 => false,
    final DateTime last when !releaseComesLater(last, now) => true,
    _ when waiting => false,
    _ => _wanted(record) > 0,
  };
  return _containerState(record, queue: queue, released: released);
}

ItemState albumState(
  JsonObject record, {
  required QueueEffect queue,
  required DateTime now,
}) {
  final date = optionalTime(record, 'releaseDate');
  return _containerState(
    record,
    queue: queue,
    released: date == null
        ? _wanted(record) > 0
        : !releaseComesLater(date, now),
  );
}

ItemState _containerState(
  JsonObject record, {
  required QueueEffect queue,
  required bool released,
}) {
  final statistics = objectIn(record, 'statistics');
  final wanted = _wanted(record);
  final present = optionalNumber(statistics, 'trackFileCount') ?? 0;
  return ItemState.resolve(
    downloading: queue == QueueEffect.downloading,
    needsAttention: queue == QueueEffect.needsAttention,
    allWantedPresent: wanted > 0 && present >= wanted,
    anyPresent: present > 0,
    monitored: record['monitored'] == true,
    released: released,
  );
}

num _wanted(JsonObject record) =>
    optionalNumber(objectIn(record, 'statistics'), 'trackCount') ?? 0;

bool releaseComesLater(DateTime written, DateTime now) {
  final today = now.toLocal();
  return DateTime(
    written.year,
    written.month,
    written.day,
  ).isAfter(DateTime(today.year, today.month, today.day));
}

ItemState trackState(
  JsonObject record, {
  required JsonObject album,
  required QueueEffect queue,
  required DateTime now,
}) {
  final hasFile = record['hasFile'] == true;
  final released = optionalTime(album, 'releaseDate');
  return ItemState.resolve(
    downloading: queue == QueueEffect.downloading && !hasFile,
    needsAttention: queue == QueueEffect.needsAttention && !hasFile,
    allWantedPresent: hasFile,
    anyPresent: hasFile,
    monitored: album['monitored'] == true,
    released: released != null && !releaseComesLater(released, now),
  );
}

String? embeddedArtistName(JsonObject album) =>
    optionalText(objectIn(album, 'artist'), 'artistName');

Artist readArtist(JsonObject record, ItemRef ref, ItemState state) {
  final title = requireText(record, 'artistName');
  return Artist(
    ref: ref,
    title: title,
    sortTitle: optionalText(record, 'sortName') ?? title,
    monitored: record['monitored'] == true,
    state: state,
    overview: optionalText(record, 'overview'),
    images: readArtistImages(record['images'], ref.remoteId),
    qualityProfileId: optionalPositive(record, 'qualityProfileId'),
    metadataProfileId: optionalPositive(record, 'metadataProfileId'),
    monitorNewItems: MonitorNewItems.fromWire(record['monitorNewItems']),
    tagIds: {
      if (record['tags'] case final List<Object?> tags)
        ...tags.whereType<int>(),
    },
    path: optionalText(record, 'path'),
    sizeOnDisk: _sizeOnDisk(record),
    addedAt: optionalTime(record, 'added'),
    status: switch (optionalText(record, 'status')) {
      'continuing' => SeriesStatus.continuing,
      'ended' => SeriesStatus.ended,
      _ => SeriesStatus.unknown,
    },
    artistType: optionalText(record, 'artistType'),
    genres: _genres(record),
    albumCount: _statistic(record, 'albumCount'),
    trackFileCount: _statistic(record, 'trackFileCount'),
    trackCount: _statistic(record, 'trackCount'),
    totalTrackCount: _statistic(record, 'totalTrackCount'),
    nextAlbum: optionalTime(objectIn(record, 'nextAlbum'), 'releaseDate'),
    lastAlbum: optionalTime(objectIn(record, 'lastAlbum'), 'releaseDate'),
    nextAlbumTitle: optionalText(objectIn(record, 'nextAlbum'), 'title'),
    lastAlbumTitle: optionalText(objectIn(record, 'lastAlbum'), 'title'),
    links: _links(record),
    ratings: _ratings(record),
  );
}

List<ArtistLink> _links(JsonObject record) => [
  if (record['links'] case final List<Object?> links)
    for (final link in links)
      if (link is JsonObject)
        if (optionalText(link, 'name') case final name?)
          if (Uri.tryParse(optionalText(link, 'url') ?? '') case final url?
              when url.hasAuthority &&
                  (url.scheme == 'https' || url.scheme == 'http'))
            ArtistLink(name: name, url: url),
];

List<Rating> _ratings(JsonObject record) {
  final ratings = objectIn(record, 'ratings');
  final value = optionalNumber(ratings, 'value');
  if (value == null || value <= 0) return const [];
  return [
    Rating(
      source: '',
      value: value.toDouble(),
      votes: optionalPositive(ratings, 'votes'),
    ),
  ];
}

List<String> _genres(JsonObject record) => _texts(record['genres']);

int _statistic(JsonObject record, String field) =>
    optionalNumber(objectIn(record, 'statistics'), field)?.toInt() ?? 0;

Album readAlbum(
  JsonObject record, {
  required ItemRef ref,
  required ItemRef artist,
  required String? artistName,
  required ItemState state,
}) {
  final title = requireText(record, 'title');
  final released = optionalTime(record, 'releaseDate');
  return Album(
    ref: ref,
    title: title,
    sortTitle: title.toLowerCase(),
    monitored: record['monitored'] == true,
    state: state,
    year: released?.year,
    overview: optionalText(record, 'overview'),
    images: readImages(record['images']),
    sizeOnDisk: _sizeOnDisk(record),
    addedAt: optionalTime(record, 'added'),
    parent: artist,
    parentTitle: artistName,
    albumType: optionalText(record, 'albumType'),
    releaseDate: released,
    lastSearchTime: optionalTime(record, 'lastSearchTime'),
    secondaryTypes: [
      if (record['secondaryTypes'] case final List<Object?> types)
        for (final type in types)
          if (type is String && type.trim().isNotEmpty) type.trim(),
    ],
    trackFileCount: _statistic(record, 'trackFileCount'),
    trackCount: _statistic(record, 'trackCount'),
    totalTrackCount: _statistic(record, 'totalTrackCount'),
    disambiguation: optionalText(record, 'disambiguation'),
    genres: _genres(record),
    ratings: _ratings(record),
    links: _links(record),
    duration: _duration(record),
    editions: readEditions(record),
    switchesEditions: record['anyReleaseOk'] == true,
  );
}

Duration? _duration(JsonObject record) =>
    switch (optionalPositive(record, 'duration')) {
      final milliseconds? => Duration(milliseconds: milliseconds),
      null => null,
    };

List<AlbumEdition> readEditions(JsonObject album) => [
  if (album['releases'] case final List<Object?> releases)
    for (final release in releases)
      if (release is JsonObject)
        if (optionalPositive(release, 'id') case final id?)
          AlbumEdition(
            id: id,
            title: optionalText(release, 'title') ?? '',
            monitored: release['monitored'] == true,
            disambiguation: optionalText(release, 'disambiguation'),
            format: optionalText(release, 'format'),
            status: optionalText(release, 'status'),
            countries: _texts(release['country']),
            labels: _texts(release['label']),
            trackCount: optionalPositive(release, 'trackCount') ?? 0,
            duration: _duration(release),
          ),
];

List<String> _texts(Object? json) => [
  if (json is List<Object?>)
    for (final value in json)
      if (value is String && value.trim().isNotEmpty) value.trim(),
];

Track readTrack(
  JsonObject record, {
  required ItemRef ref,
  required ItemRef album,
  required String? albumTitle,
  required bool monitored,
  required ItemState state,
}) {
  final disc = optionalPositive(record, 'mediumNumber') ?? 1;
  final position = optionalPositive(record, 'absoluteTrackNumber') ?? 0;
  String padded(int number) => '$number'.padLeft(6, '0');
  return Track(
    ref: ref,
    title: optionalText(record, 'title') ?? '',
    sortTitle: '${padded(disc)}x${padded(position)}',
    monitored: monitored,
    state: state,
    parent: album,
    parentTitle: albumTitle,
    trackNumber: optionalText(record, 'trackNumber') ?? '',
    discNumber: disc,
    duration: _duration(record),
    hasFile: record['hasFile'] == true,
    file: switch (record['trackFile']) {
      final JsonObject file => readFile(file),
      _ => null,
    },
  );
}

int _sizeOnDisk(JsonObject record) =>
    optionalNumber(objectIn(record, 'statistics'), 'sizeOnDisk')?.toInt() ?? 0;

ImportRelease readImportRelease(
  JsonObject album,
  int releaseId,
  List<ImportTrack> tracks,
) {
  final release = asObjects(album['releases']).firstWhere(
    (release) => release['id'] == releaseId,
    orElse: () => throw const FormatException('Not a release of the album'),
  );
  return ImportRelease(
    title: optionalText(release, 'title') ?? '',
    format: optionalText(release, 'format') ?? '',
    disambiguation: optionalText(release, 'disambiguation') ?? '',
    trackCount: optionalPositive(release, 'trackCount') ?? 0,
    monitored: release['monitored'] == true,
    tracks: tracks,
  );
}

List<ImportTrack> readImportTracks(
  List<JsonObject> records, {
  required int albumId,
}) {
  if (records.any((record) => record['albumId'] != albumId)) {
    throw const FormatException('A track of another album');
  }
  int disc(JsonObject record) => optionalPositive(record, 'mediumNumber') ?? 1;
  int position(JsonObject record) =>
      optionalPositive(record, 'absoluteTrackNumber') ?? 0;
  final ordered = [...records]
    ..sort((a, b) {
      final byDisc = disc(a).compareTo(disc(b));
      return byDisc != 0 ? byDisc : position(a).compareTo(position(b));
    });
  return [
    for (final record in ordered)
      ImportTrack(
        id: requireInt(record, 'id'),
        title: optionalText(record, 'title') ?? '',
        number: optionalText(record, 'trackNumber') ?? '',
        discNumber: disc(record),
        hasFile: record['hasFile'] == true,
        fileId: optionalPositive(record, 'trackFileId'),
      ),
  ];
}
