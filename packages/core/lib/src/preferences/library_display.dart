import 'package:flutter/foundation.dart';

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
    LibraryDetail.qualityProfile,
    LibraryDetail.tags,
    LibraryDetail.progress,
    LibraryDetail.searchAction,
  ];

  static const _listDetails = [
    LibraryDetail.monitored,
    LibraryDetail.qualityProfile,
    LibraryDetail.tags,
    LibraryDetail.progress,
    LibraryDetail.searchAction,
  ];

  static const _overviewDetails = [
    LibraryDetail.monitored,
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

  static List<LibraryDetail> offered(LibraryLayout layout) => switch (layout) {
    LibraryLayout.grid => _gridDetails,
    LibraryLayout.list => _listDetails,
    LibraryLayout.overview => _overviewDetails,
  };

  static bool offersPosterSize(LibraryLayout layout) =>
      layout != LibraryLayout.list;

  static LibraryDisplay defaultsFor(LibraryLayout layout) => switch (layout) {
    LibraryLayout.grid => const LibraryDisplay(
      shown: {LibraryDetail.title, LibraryDetail.progress},
    ),
    LibraryLayout.list => const LibraryDisplay(),
    LibraryLayout.overview => const LibraryDisplay(
      shown: {
        LibraryDetail.monitored,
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

  LibraryDisplay of(LibraryLayout layout) =>
      saved[layout] ?? LibraryDisplay.defaultsFor(layout);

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
