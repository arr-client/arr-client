library;

import 'package:core/core.dart';

import 'json_fields.dart';
import 'media_record.dart';

ItemState containerState(JsonObject record, {required bool downloading}) {
  final statistics = objectIn(record, 'statistics');
  final wanted = optionalNumber(statistics, 'trackCount') ?? 0;
  final present = optionalNumber(statistics, 'trackFileCount') ?? 0;
  return ItemState.resolve(
    downloading: downloading,
    allWantedPresent: wanted > 0 && present >= wanted,
    anyPresent: present > 0,
    monitored: record['monitored'] == true,
    released: wanted > 0,
  );
}

ItemState trackState(
  JsonObject record, {
  required JsonObject album,
  required bool albumQueued,
  required DateTime now,
}) {
  final hasFile = record['hasFile'] == true;
  final released = optionalTime(album, 'releaseDate');
  return ItemState.resolve(
    downloading: albumQueued && !hasFile,
    allWantedPresent: hasFile,
    anyPresent: hasFile,
    monitored: album['monitored'] == true,
    released: released != null && !released.isAfter(now),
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
    images: readImages(record['images']),
    qualityProfileId: optionalPositive(record, 'qualityProfileId'),
    metadataProfileId: optionalPositive(record, 'metadataProfileId'),
    tagIds: {
      if (record['tags'] case final List<Object?> tags)
        ...tags.whereType<int>(),
    },
    path: optionalText(record, 'path'),
    sizeOnDisk: _sizeOnDisk(record),
    addedAt: optionalTime(record, 'added'),
  );
}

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
  );
}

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
    duration: switch (optionalPositive(record, 'duration')) {
      final milliseconds? => Duration(milliseconds: milliseconds),
      null => null,
    },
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
      ),
  ];
}
