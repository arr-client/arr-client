library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'manual_import_controller.dart';

String importItemLabel(AppLocalizations strings, LibraryItem item) {
  final titled = switch (item.year) {
    final year? when year > 0 => strings.manualImportTitleYear(
      item.title,
      '$year',
    ),
    _ => item.title,
  };
  return switch (item) {
    Album(:final albumType?) => strings.manualImportAlbumType(
      titled,
      albumType,
    ),
    _ => titled,
  };
}

String importTrackLabel(
  AppLocalizations strings,
  ImportTrack track, {
  required bool discs,
}) {
  final named = strings.manualImportTrack(track.number, track.title);
  return discs ? strings.manualImportDiscTrack(track.discNumber, named) : named;
}

String importChildLabel(
  AppLocalizations strings,
  ManualImportState state,
  ManualImportCandidate candidate,
) {
  final parent = candidate.matchedRef;
  final id = state.kind == ImportKind.music
      ? candidate.albumId
      : candidate.bookId;
  if (parent == null || id == null) return strings.manualImportNoneChosen;
  return switch (state.child(parent, id)) {
    final child? => importItemLabel(strings, child),
    null => strings.manualImportNameMissing,
  };
}

String importTracksLabel(
  AppLocalizations strings,
  ManualImportState state,
  ManualImportCandidate candidate,
) {
  if (candidate.trackIds.isEmpty) return strings.manualImportNoneChosen;
  final discs = (state.tracksOf(candidate) ?? const [])
      .map((t) => t.discNumber)
      .toSet();
  return [
    for (final id in candidate.trackIds)
      if (state.track(candidate, id) case final track?)
        if (track.hasFile)
          strings.manualImportHasFile(
            importTrackLabel(strings, track, discs: discs.length > 1),
          )
        else
          importTrackLabel(strings, track, discs: discs.length > 1)
      else
        strings.manualImportNameMissing,
  ].join('\n');
}

String importReleaseLabel(
  AppLocalizations strings,
  ManualImportState state,
  ManualImportCandidate candidate,
) {
  if (candidate.albumReleaseId == null) return strings.manualImportNoneChosen;
  final release = state.releaseOf(candidate);
  if (release == null) return strings.manualImportNameMissing;
  return [
    if (release.title.isNotEmpty) release.title,
    if (release.format.isNotEmpty) release.format,
    if (release.trackCount > 0)
      strings.manualImportTrackCount(release.trackCount),
    if (release.disambiguation.isNotEmpty) release.disambiguation,
  ].join(' · ');
}

String? importReleaseNote(
  AppLocalizations strings,
  ManualImportState state,
  ManualImportCandidate candidate,
) => (state.releaseOf(candidate)?.monitored ?? true)
    ? null
    : strings.manualImportReleaseNotMonitored;

String importEditionName(AppLocalizations strings, Edition edition) =>
    edition.title.isEmpty ? strings.manualImportUntitledEdition : edition.title;

List<String> importEditionFacts(AppLocalizations strings, Edition edition) => [
  ?edition.format,
  ?edition.language,
  ?edition.publisher,
  ?edition.disambiguation,
  if (edition.isbn case final isbn?) strings.manualImportIsbn(isbn),
  if (edition.asin case final asin?) strings.manualImportAsin(asin),
  if (edition.pageCount case final count?) strings.manualImportPages(count),
];

String importEditionLabel(
  AppLocalizations strings,
  ManualImportState state,
  ManualImportCandidate candidate,
) {
  if (state.editionId(candidate) == null) return strings.manualImportNoneChosen;
  final edition = state.editionOf(candidate);
  if (edition == null) return strings.manualImportNameMissing;
  return [
    importEditionName(strings, edition),
    ...importEditionFacts(strings, edition),
  ].join(' · ');
}

String? importEditionNote(
  AppLocalizations strings,
  ManualImportState state,
  ManualImportCandidate candidate,
) => (state.editionOf(candidate)?.monitored ?? true)
    ? null
    : strings.manualImportEditionNotMonitored;

String? importBookFilesNote(
  AppLocalizations strings,
  ManualImportState state,
  ManualImportCandidate candidate,
) => switch (state.bookFiles[candidate.bookId]) {
  final count? when state.kind == ImportKind.book && count > 0 =>
    strings.manualImportBookFiles(count),
  _ => null,
};

String importEpisodeLabel(
  BuildContext context,
  AppLocalizations strings,
  Episode episode,
) => strings.manualImportEpisode(
  episodeNumbering(
    context,
    episode,
    strings.wantedEpisodeNumber(
      '${episode.seasonNumber}'.padLeft(2, '0'),
      '${episode.episodeNumber}'.padLeft(2, '0'),
    ),
  ),
  episode.title,
);

String importSeasonLabel(AppLocalizations strings, int number) => number == 0
    ? strings.manualImportSpecials
    : strings.manualImportSeason(number);

String importMatchLabel(
  AppLocalizations strings,
  ManualImportState state,
  ManualImportCandidate candidate,
) {
  final match = candidate.matchedRef;
  if (match == null) return strings.manualImportNotMatched;
  final item = state.item(match);
  return item == null
      ? strings.manualImportNameMissing
      : importItemLabel(strings, item);
}

String importEpisodesLabel(
  BuildContext context,
  AppLocalizations strings,
  ManualImportState state,
  ManualImportCandidate candidate,
) {
  final series = candidate.matchedRef;
  if (series == null || candidate.episodeIds.isEmpty) {
    return strings.manualImportNoEpisodes;
  }
  return [
    for (final id in candidate.episodeIds)
      if (state.episode(series, id) case final episode?)
        importEpisodeLabel(context, strings, episode)
      else
        strings.manualImportNameMissing,
  ].join('\n');
}

String importQualityLabel(
  AppLocalizations strings,
  ManualImportCandidate candidate,
) => candidate.quality?.name ?? strings.manualImportUnknownValue;

String importLanguagesLabel(
  AppLocalizations strings,
  ManualImportCandidate candidate,
) => candidate.languages.isEmpty
    ? strings.manualImportUnknownValue
    : candidate.languages.map((language) => language.name).join(', ');
