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
  };
}

String? factText(
  BuildContext context,
  LibrarySortField field,
  LibraryFact? fact, {
  bool spoken = false,
}) {
  final strings = AppLocalizations.of(context);
  String short(DateTime at) =>
      MaterialLocalizations.of(context).formatShortDate(at.toLocal());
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
    (_, TextFact(:final text)) => text,
    (LibrarySortField.seasons, CountFact(:final count)) =>
      strings.libraryFactSeasons(count),
    (LibrarySortField.episodeCount, CountFact(:final count)) =>
      strings.libraryFactEpisodes(count),
    (LibrarySortField.latestSeason, CountFact(:final count)) =>
      spoken
          ? strings.libraryFactLatestSeason(count)
          : strings.libraryFactSeasonShort(count),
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
    _ => null,
  };
}
