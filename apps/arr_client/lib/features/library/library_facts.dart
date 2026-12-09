library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'library_details.dart' show progressPercent;
import 'library_query.dart';

extension LibrarySortLabel on LibrarySortField {
  String label(AppLocalizations strings) => switch (this) {
    LibrarySortField.title => strings.librarySortTitle,
    LibrarySortField.monitoredStatus => strings.librarySortMonitoredStatus,
    LibrarySortField.network => strings.librarySortNetwork,
    LibrarySortField.qualityProfile => strings.librarySortQualityProfile,
    LibrarySortField.nextAiring => strings.librarySortNextAiring,
    LibrarySortField.previousAiring => strings.librarySortPreviousAiring,
    LibrarySortField.added => strings.librarySortAdded,
    LibrarySortField.seasons => strings.librarySortSeasons,
    LibrarySortField.episodeProgress => strings.librarySortEpisodeProgress,
    LibrarySortField.episodeCount => strings.librarySortEpisodeCount,
    LibrarySortField.latestSeason => strings.librarySortLatestSeason,
    LibrarySortField.path => strings.librarySortPath,
    LibrarySortField.size => strings.librarySortSize,
    LibrarySortField.rating => strings.librarySortRating,
    LibrarySortField.tags => strings.librarySortTags,
    LibrarySortField.year => strings.librarySortYear,
    LibrarySortField.runtime => strings.librarySortRuntime,
    LibrarySortField.inCinemas => strings.librarySortInCinemas,
    LibrarySortField.digitalRelease => strings.librarySortDigitalRelease,
    LibrarySortField.physicalRelease => strings.librarySortPhysicalRelease,
    LibrarySortField.metadataProfile => strings.librarySortMetadataProfile,
    LibrarySortField.lastAlbum => strings.librarySortLastAlbum,
    LibrarySortField.nextAlbum => strings.librarySortNextAlbum,
    LibrarySortField.albums => strings.librarySortAlbums,
    LibrarySortField.tracks => strings.librarySortTracks,
    LibrarySortField.trackProgress => strings.librarySortTrackProgress,
    LibrarySortField.lastName => strings.librarySortLastName,
    LibrarySortField.nextBook => strings.librarySortNextBook,
    LibrarySortField.lastBook => strings.librarySortLastBook,
    LibrarySortField.books => strings.librarySortBooks,
    LibrarySortField.bookProgress => strings.librarySortBookProgress,
    LibrarySortField.author => strings.librarySortAuthor,
    LibrarySortField.releaseDate => strings.librarySortReleaseDate,
  };
}

String? factText(
  BuildContext context,
  LibrarySortField field,
  LibraryFact? fact, {
  bool spoken = false,
}) {
  final strings = AppLocalizations.of(context);
  String short(DateTime at) => formatShortDay(context, at);
  if (fact == null) {
    return switch (field) {
      LibrarySortField.nextAiring => strings.libraryFactNoNextAiring,
      LibrarySortField.previousAiring => strings.libraryFactNoPreviousAiring,
      LibrarySortField.network => strings.libraryFactNoNetwork,
      LibrarySortField.qualityProfile => strings.libraryFactNoProfile,
      LibrarySortField.seasons => strings.libraryFactNoSeasons,
      LibrarySortField.latestSeason => strings.libraryFactNoLatestSeason,
      LibrarySortField.path => strings.libraryFactNoPath,
      LibrarySortField.rating => strings.libraryFactNoRating,
      LibrarySortField.tags => strings.libraryFactNoTags,
      LibrarySortField.runtime => strings.libraryFactNoRuntime,
      LibrarySortField.inCinemas => strings.libraryFactNoInCinemas,
      LibrarySortField.digitalRelease => strings.libraryFactNoDigitalRelease,
      LibrarySortField.physicalRelease => strings.libraryFactNoPhysicalRelease,
      LibrarySortField.metadataProfile => strings.libraryFactNoMetadataProfile,
      LibrarySortField.lastAlbum => strings.libraryFactNoLastAlbum,
      LibrarySortField.nextAlbum => strings.libraryFactNoNextAlbum,
      LibrarySortField.nextBook => strings.libraryFactNoNextBook,
      LibrarySortField.lastBook => strings.libraryFactNoLastBook,
      LibrarySortField.releaseDate => strings.libraryFactNoReleaseDate,
      _ => null,
    };
  }
  return switch ((field, fact)) {
    (LibrarySortField.title || LibrarySortField.year, _) => null,
    (LibrarySortField.nextAiring, DateFact(:final date)) =>
      spoken ? strings.libraryFactNextAiring(short(date)) : short(date),
    (LibrarySortField.previousAiring, DateFact(:final date)) =>
      spoken ? strings.libraryFactPreviousAiring(short(date)) : short(date),
    (LibrarySortField.added, DateFact(:final date)) =>
      spoken ? strings.libraryFactAdded(short(date)) : short(date),
    (LibrarySortField.lastAlbum, DateFact(:final date)) =>
      spoken ? strings.libraryFactLastAlbum(short(date)) : short(date),
    (LibrarySortField.nextAlbum, DateFact(:final date)) =>
      spoken ? strings.libraryFactNextAlbum(short(date)) : short(date),
    (LibrarySortField.nextBook, DateFact(:final date)) =>
      spoken ? strings.libraryFactNextBook(short(date)) : short(date),
    (LibrarySortField.lastBook, DateFact(:final date)) =>
      spoken ? strings.libraryFactLastBook(short(date)) : short(date),
    (LibrarySortField.releaseDate, DateFact(:final date)) =>
      spoken ? strings.libraryFactReleaseDate(short(date)) : short(date),
    (LibrarySortField.inCinemas, DateFact(:final date)) =>
      spoken ? strings.libraryFactInCinemas(short(date)) : short(date),
    (LibrarySortField.digitalRelease, DateFact(:final date)) =>
      spoken ? strings.libraryFactDigitalRelease(short(date)) : short(date),
    (LibrarySortField.physicalRelease, DateFact(:final date)) =>
      spoken ? strings.libraryFactPhysicalRelease(short(date)) : short(date),
    (LibrarySortField.runtime, CountFact(:final count)) =>
      spoken
          ? strings.libraryFactRuntime(
              formatDuration(context, Duration(minutes: count)),
            )
          : formatDuration(context, Duration(minutes: count)),
    (_, TextFact(:final text)) => text,
    (LibrarySortField.seasons, CountFact(:final count)) =>
      strings.libraryFactSeasons(count),
    (LibrarySortField.episodeCount, CountFact(:final count)) =>
      strings.libraryFactEpisodes(count),
    (LibrarySortField.latestSeason, CountFact(:final count)) =>
      spoken
          ? strings.libraryFactLatestSeason(count)
          : strings.libraryFactSeasonShort(count),
    (LibrarySortField.albums, CountFact(:final count)) =>
      strings.libraryFactAlbums(count),
    (LibrarySortField.tracks, CountFact(:final count)) =>
      strings.libraryFactTracks(count),
    (LibrarySortField.books, CountFact(:final count)) =>
      strings.libraryFactBooks(count),
    (
      LibrarySortField.bookProgress,
      ProgressFact(:final files, :final episodes),
    ) =>
      spoken
          ? strings.libraryFactBookProgress(
              progressPercent(files, episodes),
              files,
              episodes,
            )
          : strings.libraryFactBookProgressShort(
              progressPercent(files, episodes),
              files,
              episodes,
            ),
    (
      LibrarySortField.trackProgress,
      ProgressFact(:final files, :final episodes),
    ) =>
      spoken
          ? strings.libraryFactTrackProgress(
              progressPercent(files, episodes),
              files,
              episodes,
            )
          : strings.libraryFactTrackProgressShort(
              progressPercent(files, episodes),
              files,
              episodes,
            ),
    (_, ProgressFact(:final files, :final episodes)) =>
      spoken
          ? strings.libraryFactProgress(
              progressPercent(files, episodes),
              files,
              episodes,
            )
          : strings.libraryFactProgressShort(
              progressPercent(files, episodes),
              files,
              episodes,
            ),
    (_, BytesFact(:final bytes)) =>
      bytes > 0 ? formatBytes(context, bytes) : null,
    (_, RatingFact(:final value)) =>
      spoken
          ? strings.libraryFactRating(value.toStringAsFixed(1))
          : value.toStringAsFixed(1),
    (_, StatusFact(:final monitored, :final continuing)) => [
      monitored ? strings.libraryFactMonitored : strings.libraryFactUnmonitored,
      if (continuing) strings.libraryFactContinuing,
    ].join(', '),
    (_, MovieStatusFact(:final monitored, :final status)) => [
      monitored ? strings.libraryFactMonitored : strings.libraryFactUnmonitored,
      if (status != MovieStatus.unknown)
        strings.libraryMovieStatus(status.name),
    ].join(', '),
    _ => null,
  };
}
