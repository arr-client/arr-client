library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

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
  _ => field,
};

String facetValueLabel(AppLocalizations strings, String field, String value) =>
    switch ((field, value)) {
      (facetSeriesType, 'standard') => strings.statsTypeStandard,
      (facetSeriesType, 'daily') => strings.statsTypeDaily,
      (facetSeriesType, 'anime') => strings.statsTypeAnime,
      (facetStatus, 'continuing') => strings.statsStatusContinuing,
      (facetStatus, 'ended') => strings.statsStatusEnded,
      (facetStatus, 'upcoming') => strings.statsStatusUpcoming,
      (facetStatus, 'deleted') => strings.statsStatusDeleted,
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
  Iterable<String> values,
) {
  final list = values.toList();
  list.sort(
    (a, b) => facetValueLabel(
      strings,
      field,
      a,
    ).toLowerCase().compareTo(facetValueLabel(strings, field, b).toLowerCase()),
  );
  return list;
}
