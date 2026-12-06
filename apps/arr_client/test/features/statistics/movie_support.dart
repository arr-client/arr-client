library;

import 'package:core/core.dart';

const gib = 1024 * 1024 * 1024;

Movie film(
  int id, {
  String title = 'Film',
  bool monitored = true,
  bool? available = true,
  int? year = 1999,
  List<String> genres = const ['Drama'],
  String? studio = 'A24',
  int? profile = 1,
  Set<int> tags = const {},
  String? quality,
  int size = 0,
  MovieStatus status = MovieStatus.released,
  bool? hasFile,
  QueueEffect queue = QueueEffect.none,
}) {
  final filed = hasFile ?? quality != null;
  return Movie(
    ref: ItemRef(instanceId: 'x', kind: MediaKind.movie, remoteId: id),
    title: '$title $id',
    sortTitle: '$title $id',
    monitored: monitored,
    state: ItemState.resolve(
      downloading: queue == QueueEffect.downloading,
      needsAttention: queue == QueueEffect.needsAttention,
      allWantedPresent: filed,
      anyPresent: filed,
      monitored: monitored,
      released: available != false,
    ),
    year: year,
    genres: genres,
    studio: studio,
    qualityProfileId: profile,
    tagIds: tags,
    sizeOnDisk: size,
    status: status,
    hasFile: filed,
    available: available,
    file: quality == null
        ? null
        : MediaFile(
            id: id,
            path: '/m/$id.mkv',
            size: size,
            quality: Quality(id: quality.length, name: quality),
          ),
  );
}

List<Movie> shelf() => [
  film(
    1,
    quality: 'Bluray-1080p',
    size: 8 * gib,
    year: 1994,
    genres: const ['Drama', 'Crime'],
    tags: {7},
  ),
  film(
    2,
    quality: 'Bluray-1080p',
    size: 4 * gib,
    year: 1999,
    genres: const ['Drama'],
    profile: 2,
  ),
  film(3, quality: 'WEBDL-720p', size: 2 * gib, year: 2003, studio: 'Pixar'),
  film(4, year: 2001),
  film(5, year: 2024, available: false, status: MovieStatus.announced),
  film(6, monitored: false, year: 2010, genres: const []),
  film(7, year: null, studio: null, profile: null),
];
