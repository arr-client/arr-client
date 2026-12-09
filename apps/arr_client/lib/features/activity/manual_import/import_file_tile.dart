import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import '../../artwork/row_thumbnail.dart';
import 'import_file.dart';
import 'import_labels.dart';
import 'import_pickers.dart';
import 'manual_import_controller.dart';

class ImportFileTile extends StatelessWidget {
  const ImportFileTile({
    required this.file,
    required this.state,
    required this.controller,
    super.key,
  });

  final ImportFile file;
  final ManualImportState state;
  final ManualImportController controller;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final candidate = file.candidate;
    final match = candidate.matchedRef;
    final kind = state.kind;
    final ready = state.isReady(candidate);
    final editable = state.canChange && !file.checking;
    final items = state.items;
    final children = match == null ? null : state.children[match.remoteId];
    final tracks = state.tracksOf(candidate);
    final choices = state.choices;
    final hasMatch = match != null && state.item(match) != null;

    final missing = ready
        ? null
        : match == null
        ? switch (kind) {
            ImportKind.movie => strings.manualImportNeedsMovie,
            ImportKind.series => strings.manualImportNeedsSeries,
            ImportKind.music => strings.manualImportNeedsArtist,
            ImportKind.book => strings.manualImportNeedsAuthor,
          }
        : !hasMatch
        ? strings.manualImportNeedsNames
        : switch (kind) {
            ImportKind.movie => strings.manualImportNeedsNames,
            ImportKind.series =>
              candidate.episodeIds.isEmpty
                  ? strings.manualImportNeedsEpisodes
                  : strings.manualImportNeedsNames,
            ImportKind.music =>
              candidate.albumId == null
                  ? strings.manualImportNeedsAlbum
                  : children == null
                  ? strings.manualImportNeedsNames
                  : candidate.albumReleaseId == null
                  ? strings.manualImportNeedsCheck
                  : candidate.trackIds.isEmpty
                  ? strings.manualImportNeedsTracks
                  : tracks == null
                  ? strings.manualImportNeedsNames
                  : strings.manualImportNeedsCheck,
            ImportKind.book =>
              candidate.bookId == null
                  ? strings.manualImportNeedsBook
                  : children == null ||
                        !state.bookFiles.containsKey(candidate.bookId)
                  ? strings.manualImportNeedsNames
                  : strings.manualImportNeedsCheck,
          };

    Widget fact(
      String label,
      String value,
      Future<void> Function()? correct, {
      String? note,
      Widget? leading,
    }) => ListTile(
      leading: leading,
      title: Text(label, style: theme.textTheme.labelMedium),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: theme.textTheme.bodyLarge),
          ?(note == null ? null : Text(note)),
        ],
      ),
      trailing: correct == null ? null : const Icon(Icons.edit_outlined),
      onTap: correct == null ? null : () => unawaited(correct()),
    );

    Widget note(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Semantics(liveRegion: true, child: Text(text)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxListTile(
          controlAffinity: ListTileControlAffinity.leading,
          value: file.selected,
          onChanged: ready && editable
              ? (value) => controller.select(file.path, value ?? false)
              : null,
          title: Text(file.name),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (candidate.size > 0)
                Text(formatBytes(context, candidate.size)),
              Text(file.path, style: theme.textTheme.bodySmall),
              ?(missing == null ? null : Text(missing)),
            ],
          ),
        ),
        fact(
          switch (kind) {
            ImportKind.movie => strings.manualImportMovie,
            ImportKind.series => strings.manualImportSeries,
            ImportKind.music => strings.manualImportArtist,
            ImportKind.book => strings.manualImportAuthor,
          },
          importMatchLabel(strings, state, candidate),
          !editable || items == null ? null : () => _chooseItem(context, items),
          leading: kind == ImportKind.series && match != null
              ? EpisodeThumbnail(
                  instanceId: match.instanceId,
                  images: state.item(match)?.images ?? candidate.images,
                  title: importMatchLabel(strings, state, candidate),
                )
              : null,
        ),
        if (kind == ImportKind.series)
          fact(
            strings.manualImportEpisodes,
            importEpisodesLabel(context, strings, state, candidate),
            !editable || children == null
                ? null
                : () => _chooseEpisodes(
                    context,
                    children.whereType<Episode>().toList(),
                  ),
          ),
        if (kind == ImportKind.music || kind == ImportKind.book)
          fact(
            kind == ImportKind.music
                ? strings.manualImportAlbum
                : strings.manualImportBook,
            importChildLabel(strings, state, candidate),
            !editable || children == null
                ? null
                : () => _chooseChild(context, children),
            note: importBookFilesNote(strings, state, candidate),
          ),
        if (kind == ImportKind.book && state.choosesEditions)
          fact(
            strings.manualImportEdition,
            importEditionLabel(strings, state, candidate),
            switch (state.editions[candidate.bookId]) {
              final editions? when editable && hasMatch => () => _chooseEdition(
                context,
                editions,
              ),
              _ => null,
            },
            note: importEditionNote(strings, state, candidate),
          ),
        if (kind == ImportKind.music)
          fact(
            strings.manualImportRelease,
            importReleaseLabel(strings, state, candidate),
            null,
            note: importReleaseNote(strings, state, candidate),
          ),
        if (kind == ImportKind.music)
          fact(
            strings.manualImportTracks,
            importTracksLabel(strings, state, candidate),
            !editable || tracks == null
                ? null
                : () => _chooseTracks(context, tracks),
          ),
        fact(
          strings.manualImportQuality,
          importQualityLabel(strings, candidate),
          !editable || choices == null || choices.qualities.isEmpty
              ? null
              : () async {
                  final chosen = await pickImportQuality(
                    context,
                    qualities: choices.qualities,
                    current: candidate.quality,
                  );
                  if (chosen == null ||
                      chosen.id == candidate.quality?.id ||
                      !context.mounted) {
                    return;
                  }
                  await controller.correct(file.path, quality: chosen);
                },
        ),
        if (candidate.languages.isNotEmpty ||
            (choices?.languages.isNotEmpty ?? false))
          fact(
            strings.manualImportLanguages,
            importLanguagesLabel(strings, candidate),
            !editable || choices == null || choices.languages.isEmpty
                ? null
                : () async {
                    final chosen = await pickImportLanguages(
                      context,
                      languages: choices.languages,
                      current: candidate.languages,
                    );
                    if (chosen == null ||
                        _same(chosen, candidate.languages) ||
                        !context.mounted) {
                      return;
                    }
                    await controller.correct(file.path, languages: chosen);
                  },
          ),
        if (candidate.rejections.isNotEmpty ||
            (!file.checking && file.earlierRejections.isNotEmpty))
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_outlined,
                  color: theme.colorScheme.tertiary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        candidate.rejections.isNotEmpty
                            ? strings.manualImportRejected
                            : strings.manualImportRejectedBefore,
                      ),
                      for (final rejection
                          in candidate.rejections.isNotEmpty
                              ? candidate.rejections
                              : file.earlierRejections)
                        Text(rejection),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (file.checking)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: LinearProgressIndicator(
              semanticsLabel: strings.manualImportChecking,
            ),
          )
        else if (file.checkFailure case final failure?)
          note(
            '${strings.manualImportCheckFailed}\n'
            '${failureMessage(context, failure)}',
          )
        else if (file.unchecked)
          note(strings.manualImportUnchecked),
        if (file.episodesDropped) note(strings.manualImportEpisodesDropped),
        if (file.matchChanged) note(strings.manualImportMatchChanged),
        const Divider(),
      ],
    );
  }

  Future<void> _chooseItem(
    BuildContext context,
    List<LibraryItem> items,
  ) async {
    final strings = AppLocalizations.of(context);
    final current = file.candidate.matchedRef;
    final chosen = await pickImportItem(
      context,
      title: switch (state.kind) {
        ImportKind.movie => strings.manualImportChooseMovie,
        ImportKind.series => strings.manualImportChooseSeries,
        ImportKind.music => strings.manualImportChooseArtist,
        ImportKind.book => strings.manualImportChooseAuthor,
      },
      items: items,
      current: current,
    );
    if (chosen == null || chosen == current || !context.mounted) return;
    await controller.correct(file.path, matchedRef: chosen);
  }

  Future<void> _chooseEpisodes(
    BuildContext context,
    List<Episode> episodes,
  ) async {
    final chosen = await pickImportEpisodes(
      context,
      episodes: episodes,
      current: file.candidate.episodeIds,
    );
    if (chosen == null || !context.mounted) return;
    await controller.correct(file.path, episodeIds: chosen);
  }

  Future<void> _chooseChild(
    BuildContext context,
    List<LibraryItem> children,
  ) async {
    final strings = AppLocalizations.of(context);
    final music = state.kind == ImportKind.music;
    final candidate = file.candidate;
    final current = music ? candidate.albumId : candidate.bookId;
    final chosen = await pickImportItem(
      context,
      title: music
          ? strings.manualImportChooseAlbum
          : strings.manualImportChooseBook,
      items: children,
      current: children
          .where((child) => child.ref.remoteId == current)
          .firstOrNull
          ?.ref,
      empty: music ? strings.manualImportNoAlbums : strings.manualImportNoBooks,
    );
    if (chosen == null || !context.mounted) return;
    final id = chosen.remoteId;
    final checked = music
        ? candidate.albumReleaseId != null
        : state.canImport([candidate]);
    if (id == current && checked) return;
    await controller.correct(
      file.path,
      albumId: music ? id : null,
      bookId: music ? null : id,
    );
  }

  Future<void> _chooseEdition(
    BuildContext context,
    List<Edition> editions,
  ) async {
    final chosen = await pickImportEdition(
      context,
      editions: editions,
      current: state.editionId(file.candidate),
    );
    if (chosen == null || !context.mounted) return;
    await controller.chooseEdition(file.path, chosen);
  }

  Future<void> _chooseTracks(
    BuildContext context,
    List<ImportTrack> tracks,
  ) async {
    final current = file.candidate.trackIds;
    final chosen = await pickImportTracks(
      context,
      tracks: tracks,
      current: current,
    );
    if (chosen == null ||
        !context.mounted ||
        (chosen.length == current.length &&
            current.toSet().containsAll(chosen))) {
      return;
    }
    await controller.correct(file.path, trackIds: chosen);
  }

  static bool _same(List<Language> a, List<Language> b) =>
      a.length == b.length &&
      a.every((language) => b.any((other) => other.id == language.id));
}
