library;

import 'package:core/core.dart';

import 'image_record.dart';
import 'json_fields.dart';

final class CollectionMovie {
  const CollectionMovie({
    required this.tmdbId,
    required this.title,
    required this.status,
    required this.inLibrary,
    required this.excluded,
    this.year,
    this.runtimeMinutes,
    this.images = const [],
  });

  final int tmdbId;

  final String title;

  final int? year;

  final int? runtimeMinutes;

  final MovieStatus status;

  final List<MediaImage> images;

  final bool inLibrary;

  final bool excluded;

  bool get missing => !inLibrary && !excluded;
}

final class MovieCollection {
  const MovieCollection({
    required this.id,
    required this.tmdbId,
    required this.title,
    required this.monitored,
    required this.searchOnAdd,
    required this.movies,
    required this.images,
    this.overview,
  });

  final int id;

  final int tmdbId;

  final String title;

  final String? overview;

  final bool monitored;

  final bool searchOnAdd;

  final List<CollectionMovie> movies;

  final List<MediaImage> images;

  int get inLibrary => movies.where((movie) => movie.inLibrary).length;

  List<CollectionMovie> get missing => [
    for (final movie in movies)
      if (movie.missing) movie,
  ];
}

final class ExtraFile {
  const ExtraFile({
    required this.id,
    required this.name,
    required this.extension,
    required this.languages,
  });

  final int id;

  final String name;

  final String extension;

  final List<String> languages;
}

List<MovieCollection> readCollections(List<JsonObject> records) => [
  for (final record in records) _collection(record),
];

MovieCollection _collection(JsonObject record) => MovieCollection(
  id: requireInt(record, 'id'),
  tmdbId: requireInt(record, 'tmdbId'),
  title: requireText(record, 'title'),
  overview: optionalText(record, 'overview'),
  monitored: record['monitored'] == true,
  searchOnAdd: record['searchOnAdd'] == true,
  images: readImages(record),
  movies: [for (final movie in objectsIn(record, 'movies')) _movie(movie)],
);

CollectionMovie _movie(JsonObject record) => CollectionMovie(
  tmdbId: requireInt(record, 'tmdbId'),
  title: requireText(record, 'title'),
  year: _positive(record['year']),
  runtimeMinutes: _positive(record['runtime']),
  status:
      MovieStatus.values.asNameMap()[record['status']] ?? MovieStatus.unknown,
  inLibrary: record['isExisting'] == true,
  excluded: record['isExcluded'] == true,
  images: readImages(record),
);

List<ExtraFile> readExtraFiles(List<JsonObject> records) => [
  for (final record in records)
    ExtraFile(
      id: requireInt(record, 'id'),
      name: requireText(record, 'relativePath'),
      extension: optionalText(record, 'extension') ?? '',
      languages: switch (record['languageTags']) {
        final List<Object?> tags => [
          for (final tag in tags)
            if (tag is String && tag.trim().isNotEmpty) tag,
        ],
        _ => const [],
      },
    ),
];

int? _positive(Object? value) => value is int && value > 0 ? value : null;
