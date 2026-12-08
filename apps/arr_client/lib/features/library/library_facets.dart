library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

const numericFacets = {facetYear, facetSeasonCount};

const orderedFacets = {
  facetAdded: addedBuckets,
  facetNextAiring: nextAiringBuckets,
};

String facetTitle(AppLocalizations strings, String field) => switch (field) {
  facetNetwork => strings.libraryFilterNetwork,
  facetGenre => strings.libraryFilterGenre,
  facetSeriesType => strings.libraryFilterSeriesType,
  facetLanguage => strings.libraryFilterLanguage,
  facetMovieStatus => strings.libraryFilterMovieStatus,
  facetStudio => strings.libraryFilterStudio,
  facetCertification => strings.libraryFilterCertification,
  facetCollection => strings.libraryFilterCollection,
  facetStatus => strings.libraryFilterSeriesStatus,
  facetYear => strings.libraryFilterYear,
  facetRootFolder => strings.libraryFilterRootFolder,
  facetReleaseGroup => strings.libraryFilterReleaseGroup,
  facetSeasonCount => strings.libraryFilterSeasonCount,
  facetAdded => strings.libraryFilterAdded,
  facetNextAiring => strings.libraryFilterNextAiring,
  facetArtistType => strings.libraryFilterArtistType,
  facetMetadataProfile => strings.libraryFilterMetadataProfile,
  _ => field,
};

String facetValueLabel(
  AppLocalizations strings,
  String field,
  String value, {
  LibraryNames names = const LibraryNames(),
}) => switch ((field, value)) {
  (facetMetadataProfile, _) =>
    names.metadataProfiles[int.tryParse(value)] ??
        strings.libraryFilterUnknownMetadataProfile(value),
  (facetSeriesType, 'standard') => strings.statsTypeStandard,
  (facetSeriesType, 'daily') => strings.statsTypeDaily,
  (facetSeriesType, 'anime') => strings.statsTypeAnime,
  (facetStatus, 'continuing') => strings.statsStatusContinuing,
  (facetStatus, 'ended') => strings.statsStatusEnded,
  (facetStatus, 'upcoming') => strings.statsStatusUpcoming,
  (facetStatus, 'deleted') => strings.statsStatusDeleted,
  (facetAdded, 'last7') => strings.libraryAddedLast7,
  (facetAdded, 'last30') => strings.libraryAddedLast30,
  (facetAdded, 'last365') => strings.libraryAddedLast365,
  (facetAdded, 'older') => strings.libraryAddedOlder,
  (facetNextAiring, 'next7') => strings.libraryNextAiringNext7,
  (facetNextAiring, 'next30') => strings.libraryNextAiringNext30,
  (facetNextAiring, 'later') => strings.libraryNextAiringLater,
  (facetMovieStatus, _) => strings.libraryMovieStatus(value),
  _ => value,
};

IconData? facetValueIcon(String field, String value) =>
    switch ((field, value)) {
      (facetStatus, 'continuing') => Icons.autorenew,
      (facetStatus, 'ended') => Icons.stop_circle_outlined,
      (facetStatus, 'upcoming') => Icons.schedule,
      (facetStatus, 'deleted') => Icons.delete_outline,
      (facetMovieStatus, 'released') => Icons.check_circle_outline,
      (facetMovieStatus, 'inCinemas') => Icons.theaters,
      (facetMovieStatus, 'announced') => Icons.campaign_outlined,
      (facetMovieStatus, 'tba') => Icons.help_outline,
      (facetMovieStatus, 'deleted') => Icons.delete_outline,
      (facetSeriesType, 'standard') => Icons.tv,
      (facetSeriesType, 'daily') => Icons.today,
      (facetSeriesType, 'anime') => Icons.movie_filter_outlined,
      _ => null,
    };

List<String> sortedFacetValues(
  AppLocalizations strings,
  String field,
  Iterable<String> values, {
  LibraryNames names = const LibraryNames(),
}) {
  final list = values.toList();
  if (orderedFacets[field] case final order?) {
    list.sort((a, b) => order.indexOf(a).compareTo(order.indexOf(b)));
    return list;
  }
  if (numericFacets.contains(field)) {
    list.sort((a, b) => (int.tryParse(b) ?? 0).compareTo(int.tryParse(a) ?? 0));
    if (field == facetSeasonCount) return list.reversed.toList();
    return list;
  }
  list.sort(
    (a, b) => facetValueLabel(strings, field, a, names: names)
        .toLowerCase()
        .compareTo(
          facetValueLabel(strings, field, b, names: names).toLowerCase(),
        ),
  );
  return list;
}
