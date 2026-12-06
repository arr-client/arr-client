library;

import 'package:core/core.dart';

import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'statistics_logic.dart';

final class MovieStats {
  const MovieStats._({
    required this.movieCount,
    required this.monitoredMovies,
    required this.onDisk,
    required this.missing,
    required this.downloading,
    required this.needsAttention,
    required this.notReleased,
    required this.unmonitored,
    required this.sizeOnDisk,
    required this.byStatus,
    required this.byProfile,
    required this.byTag,
    required this.byQuality,
    required this.byGenre,
    required this.byStudio,
    required this.byDecade,
  });

  factory MovieStats.of(Iterable<Movie> library) {
    var count = 0;
    var monitored = 0;
    var onDisk = 0;
    var missing = 0;
    var downloading = 0;
    var needsAttention = 0;
    var notReleased = 0;
    var unmonitored = 0;
    var size = 0;
    final status = <MovieStatus, int>{};
    for (final movie in library) {
      count++;
      size += movie.sizeOnDisk;
      if (movie.monitored) monitored++;
      status.update(movie.status, (n) => n + 1, ifAbsent: () => 1);
      switch (movie.state) {
        case ItemState.downloaded || ItemState.partial:
          onDisk++;
        case ItemState.downloading:
          downloading++;
        case ItemState.needsAttention:
          needsAttention++;
        case ItemState.unmonitored:
          unmonitored++;
        case ItemState.unreleased:
          notReleased++;
        case ItemState.missing:
          missing++;
      }
    }
    int files(Movie movie) => movie.hasFile ? 1 : 0;
    int sizeOf(Movie movie) => movie.sizeOnDisk;
    List<StatGroup> groups<K extends Object>(
      int? limit,
      Iterable<K> Function(Movie movie) keys,
    ) => statGroups<K, Movie>(limit, library, keys, files: files, size: sizeOf);
    final decades = groups<int>(null, (movie) {
      final year = movie.year;
      return year == null ? const [] : [year ~/ 10 * 10];
    })..sort((a, b) => (a.key as int).compareTo(b.key as int));
    return MovieStats._(
      movieCount: count,
      monitoredMovies: monitored,
      onDisk: onDisk,
      missing: missing,
      downloading: downloading,
      needsAttention: needsAttention,
      notReleased: notReleased,
      unmonitored: unmonitored,
      sizeOnDisk: size,
      byStatus: status,
      byProfile: groups<int>(null, (movie) {
        final id = movie.qualityProfileId;
        return id == null ? const [] : [id];
      }),
      byTag: groups<int>(null, (movie) => movie.tagIds),
      byQuality: groups<String>(null, (movie) {
        final name = movie.file?.quality?.name.trim();
        return name == null || name.isEmpty ? const [] : [name];
      }),
      byGenre: groups<String>(topGroupLimit, (movie) => movie.genres.toSet()),
      byStudio: groups<String>(topGroupLimit, (movie) {
        final studio = movie.studio?.trim();
        return studio == null || studio.isEmpty ? const [] : [studio];
      }),
      byDecade: decades,
    );
  }

  final int movieCount;
  final int monitoredMovies;
  final int onDisk;
  final int missing;
  final int downloading;
  final int needsAttention;
  final int notReleased;
  final int unmonitored;
  final int sizeOnDisk;
  final Map<MovieStatus, int> byStatus;
  final List<StatGroup> byProfile;
  final List<StatGroup> byTag;
  final List<StatGroup> byQuality;
  final List<StatGroup> byGenre;
  final List<StatGroup> byStudio;
  final List<StatGroup> byDecade;

  int get percentOnDisk => percentOf(onDisk, movieCount);

  int get percentComplete =>
      percentOf(onDisk, onDisk + missing + downloading + needsAttention);

  int get averageFileSize => onDisk == 0 ? 0 : (sizeOnDisk / onDisk).round();
}
