import 'package:flutter/foundation.dart';

import '../models/media_kind.dart';
import 'library_layout.dart';

enum PosterSize { small, medium, large }

enum LibraryDetail {
  title,
  monitored,
  network,
  qualityProfile,
  previousAiring,
  added,
  seasons,
  path,
  size,
  tags,
  searchAction,
  progress,
  year,
  runtime,
  rating,
  certification,
  inCinemas,
  digitalRelease,
  physicalRelease,
  albums,
  books,
  lastBook,
  releaseDate,
  next,
}

@immutable
final class LibraryDisplay {
  const LibraryDisplay({
    this.posterSize = PosterSize.medium,
    this.shown = const {},
  });

  final PosterSize posterSize;

  final Set<LibraryDetail> shown;

  static const _gridDetails = [
    LibraryDetail.title,
    LibraryDetail.monitored,
    LibraryDetail.next,
    LibraryDetail.qualityProfile,
    LibraryDetail.tags,
    LibraryDetail.progress,
    LibraryDetail.searchAction,
  ];

  static const _listDetails = [
    LibraryDetail.monitored,
    LibraryDetail.next,
    LibraryDetail.qualityProfile,
    LibraryDetail.tags,
    LibraryDetail.progress,
    LibraryDetail.searchAction,
  ];

  static const _overviewDetails = [
    LibraryDetail.monitored,
    LibraryDetail.next,
    LibraryDetail.network,
    LibraryDetail.qualityProfile,
    LibraryDetail.previousAiring,
    LibraryDetail.added,
    LibraryDetail.seasons,
    LibraryDetail.path,
    LibraryDetail.size,
    LibraryDetail.tags,
    LibraryDetail.progress,
    LibraryDetail.searchAction,
  ];

  static const _artistOverviewDetails = [
    LibraryDetail.monitored,
    LibraryDetail.qualityProfile,
    LibraryDetail.albums,
    LibraryDetail.added,
    LibraryDetail.path,
    LibraryDetail.size,
    LibraryDetail.tags,
    LibraryDetail.progress,
    LibraryDetail.searchAction,
  ];

  static const _authorOverviewDetails = [
    LibraryDetail.monitored,
    LibraryDetail.qualityProfile,
    LibraryDetail.books,
    LibraryDetail.lastBook,
    LibraryDetail.added,
    LibraryDetail.path,
    LibraryDetail.size,
    LibraryDetail.tags,
    LibraryDetail.progress,
    LibraryDetail.searchAction,
  ];

  static const _bookGridDetails = [
    LibraryDetail.title,
    LibraryDetail.monitored,
    LibraryDetail.qualityProfile,
    LibraryDetail.releaseDate,
    LibraryDetail.rating,
    LibraryDetail.searchAction,
  ];

  static const _bookListDetails = [
    LibraryDetail.monitored,
    LibraryDetail.qualityProfile,
    LibraryDetail.releaseDate,
    LibraryDetail.rating,
    LibraryDetail.searchAction,
  ];

  static const _bookOverviewDetails = [
    LibraryDetail.monitored,
    LibraryDetail.qualityProfile,
    LibraryDetail.releaseDate,
    LibraryDetail.rating,
    LibraryDetail.added,
    LibraryDetail.size,
    LibraryDetail.searchAction,
  ];

  static const _movieFacts = [
    LibraryDetail.next,
    LibraryDetail.runtime,
    LibraryDetail.rating,
    LibraryDetail.certification,
    LibraryDetail.inCinemas,
    LibraryDetail.digitalRelease,
    LibraryDetail.physicalRelease,
    LibraryDetail.qualityProfile,
  ];

  static const _movieGridDetails = [
    LibraryDetail.title,
    LibraryDetail.year,
    LibraryDetail.monitored,
    ..._movieFacts,
    LibraryDetail.size,
    LibraryDetail.tags,
    LibraryDetail.searchAction,
  ];

  static const _movieListDetails = [
    LibraryDetail.monitored,
    ..._movieFacts,
    LibraryDetail.size,
    LibraryDetail.tags,
    LibraryDetail.searchAction,
  ];

  static const _movieOverviewDetails = [
    LibraryDetail.monitored,
    ..._movieFacts,
    LibraryDetail.path,
    LibraryDetail.size,
    LibraryDetail.tags,
    LibraryDetail.searchAction,
  ];

  static const _notCaptions = {
    LibraryDetail.title,
    LibraryDetail.searchAction,
    LibraryDetail.progress,
  };

  static List<LibraryDetail> offered(
    LibraryLayout layout, {
    MediaKind kind = MediaKind.series,
  }) => [
    for (final detail in _offered(layout, kind: kind))
      if (detail != LibraryDetail.next ||
          kind == MediaKind.series ||
          kind == MediaKind.movie)
        detail,
  ];

  static List<LibraryDetail> _offered(
    LibraryLayout layout, {
    MediaKind kind = MediaKind.series,
  }) => kind == MediaKind.movie
      ? switch (layout) {
          LibraryLayout.grid => _movieGridDetails,
          LibraryLayout.list => _movieListDetails,
          LibraryLayout.overview => _movieOverviewDetails,
        }
      : kind == MediaKind.book
      ? switch (layout) {
          LibraryLayout.grid => _bookGridDetails,
          LibraryLayout.list => _bookListDetails,
          LibraryLayout.overview => _bookOverviewDetails,
        }
      : kind == MediaKind.artist && layout == LibraryLayout.overview
      ? _artistOverviewDetails
      : kind == MediaKind.author && layout == LibraryLayout.overview
      ? _authorOverviewDetails
      : switch (layout) {
          LibraryLayout.grid => _gridDetails,
          LibraryLayout.list => _listDetails,
          LibraryLayout.overview => _overviewDetails,
        };

  static List<LibraryDetail> captionDetails(
    LibraryLayout layout, {
    MediaKind kind = MediaKind.series,
  }) => [
    for (final detail in offered(layout, kind: kind))
      if (!_notCaptions.contains(detail)) detail,
  ];

  static bool offersPosterSize(LibraryLayout layout) =>
      layout != LibraryLayout.list;

  static LibraryDisplay defaultsFor(
    LibraryLayout layout, {
    MediaKind kind = MediaKind.series,
  }) => kind == MediaKind.movie
      ? switch (layout) {
          LibraryLayout.grid => const LibraryDisplay(
            shown: {LibraryDetail.title, LibraryDetail.next},
          ),
          LibraryLayout.list => const LibraryDisplay(
            shown: {LibraryDetail.next},
          ),
          LibraryLayout.overview => const LibraryDisplay(
            shown: {
              LibraryDetail.monitored,
              LibraryDetail.next,
              LibraryDetail.runtime,
              LibraryDetail.qualityProfile,
            },
          ),
        }
      : kind == MediaKind.book
      ? switch (layout) {
          LibraryLayout.grid => const LibraryDisplay(
            shown: {LibraryDetail.title},
          ),
          LibraryLayout.list => const LibraryDisplay(),
          LibraryLayout.overview => const LibraryDisplay(
            shown: {
              LibraryDetail.monitored,
              LibraryDetail.releaseDate,
              LibraryDetail.rating,
            },
          ),
        }
      : switch (layout) {
          LibraryLayout.grid when kind == MediaKind.series =>
            const LibraryDisplay(
              shown: {
                LibraryDetail.title,
                LibraryDetail.next,
                LibraryDetail.progress,
              },
            ),
          LibraryLayout.grid => const LibraryDisplay(
            shown: {LibraryDetail.title, LibraryDetail.progress},
          ),
          LibraryLayout.list when kind == MediaKind.author =>
            const LibraryDisplay(shown: {LibraryDetail.progress}),
          LibraryLayout.list when kind == MediaKind.series =>
            const LibraryDisplay(shown: {LibraryDetail.next}),
          LibraryLayout.list => const LibraryDisplay(),
          LibraryLayout.overview when kind == MediaKind.artist =>
            const LibraryDisplay(
              shown: {
                LibraryDetail.monitored,
                LibraryDetail.qualityProfile,
                LibraryDetail.albums,
                LibraryDetail.progress,
              },
            ),
          LibraryLayout.overview when kind == MediaKind.author =>
            const LibraryDisplay(
              shown: {
                LibraryDetail.monitored,
                LibraryDetail.qualityProfile,
                LibraryDetail.books,
                LibraryDetail.progress,
              },
            ),
          LibraryLayout.overview => const LibraryDisplay(
            shown: {
              LibraryDetail.monitored,
              LibraryDetail.next,
              LibraryDetail.network,
              LibraryDetail.qualityProfile,
              LibraryDetail.seasons,
              LibraryDetail.progress,
            },
          ),
        };

  bool shows(LibraryDetail detail) => shown.contains(detail);

  LibraryDisplay withPosterSize(PosterSize size) =>
      LibraryDisplay(posterSize: size, shown: shown);

  LibraryDisplay withDetail(LibraryDetail detail, {required bool on}) =>
      LibraryDisplay(
        posterSize: posterSize,
        shown: on ? {...shown, detail} : shown.difference({detail}),
      );

  Map<String, Object?> toJson() => {
    'posterSize': posterSize.name,
    'shown': [
      for (final detail in LibraryDetail.values)
        if (shown.contains(detail)) detail.name,
    ],
  };

  static LibraryDisplay? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final size = switch (json['posterSize']) {
      final String name => PosterSize.values.asNameMap()[name],
      _ => null,
    };
    final names = json['shown'];
    if (names is! List<Object?>) return null;
    final byName = LibraryDetail.values.asNameMap();
    return LibraryDisplay(
      posterSize: size ?? PosterSize.medium,
      shown: {
        for (final name in names)
          if (name is String && byName[name] != null) byName[name]!,
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LibraryDisplay &&
      other.posterSize == posterSize &&
      setEquals(other.shown, shown);

  @override
  int get hashCode => Object.hash(posterSize, Object.hashAllUnordered(shown));
}

@immutable
final class LibraryDisplays {
  const LibraryDisplays([this.saved = const {}]);

  final Map<LibraryLayout, LibraryDisplay> saved;

  LibraryDisplay of(
    LibraryLayout layout, {
    MediaKind kind = MediaKind.series,
  }) => saved[layout] ?? LibraryDisplay.defaultsFor(layout, kind: kind);

  LibraryDisplays replacing(LibraryLayout layout, LibraryDisplay display) =>
      LibraryDisplays({...saved, layout: display});

  LibraryDisplays without(LibraryLayout layout) => LibraryDisplays({
    for (final entry in saved.entries)
      if (entry.key != layout) entry.key: entry.value,
  });

  Map<String, Object?> toJson() => {
    for (final layout in LibraryLayout.values)
      if (saved[layout] case final display?) layout.name: display.toJson(),
  };

  static LibraryDisplays fromJson(Map<String, Object?> json) {
    final saved = <LibraryLayout, LibraryDisplay>{};
    for (final layout in LibraryLayout.values) {
      if (LibraryDisplay.fromJson(json[layout.name]) case final display?) {
        saved[layout] = display;
      }
    }
    return LibraryDisplays(saved);
  }

  @override
  bool operator ==(Object other) =>
      other is LibraryDisplays && mapEquals(other.saved, saved);

  @override
  int get hashCode => Object.hashAllUnordered([
    for (final entry in saved.entries) Object.hash(entry.key, entry.value),
  ]);
}
