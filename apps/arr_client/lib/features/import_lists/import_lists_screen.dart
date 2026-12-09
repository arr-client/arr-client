library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../status/status_row.dart';
import '../status/status_section.dart';
import '../status/system_page.dart';
import 'import_lists_data.dart';

class ImportListsScreen extends ConsumerWidget {
  const ImportListsScreen({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final category = ref.watch(
      scopeProvider.select(
        (scope) => scope?.instance(instanceId)?.module.descriptor.category,
      ),
    );
    final movies = category == ModuleCategory.movies;
    final music = category == ModuleCategory.music;
    final books = category == ModuleCategory.books;
    return SystemPage(
      instanceId: instanceId,
      title: strings.importListsTitle,
      onRefresh: (ref) =>
          ref.read(importListsProvider(instanceId).notifier).reload(),
      slivers: (context, ref) {
        final margin = pageMargin(context);
        return [
          SliverPadding(
            padding: margin.add(const EdgeInsets.only(top: 8)),
            sliver: SliverToBoxAdapter(
              child: Text(
                books
                    ? strings.importListsNoteBooks
                    : music
                    ? strings.importListsNoteMusic
                    : movies
                    ? strings.importListsNoteMovies
                    : strings.importListsNote,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: StatusSection<ImportList>(
              title: strings.importListsHeading,
              answers: ref.watch(importListsProvider(instanceId)),
              onRetry: () => unawaited(
                ref.read(importListsProvider(instanceId).notifier).reload(),
              ),
              body: (context, lists) {
                if (lists.isEmpty) {
                  return Text(
                    books
                        ? strings.importListsNoneBooks
                        : music
                        ? strings.importListsNoneMusic
                        : movies
                        ? strings.importListsNoneMovies
                        : strings.importListsNone,
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final list in lists)
                      ImportListRow(
                        list,
                        movies: movies,
                        music: music,
                        books: books,
                      ),
                  ],
                );
              },
            ),
          ),
        ];
      },
    );
  }
}

class ImportListRow extends StatelessWidget {
  const ImportListRow(
    this.list, {
    this.movies = false,
    this.music = false,
    this.books = false,
    super.key,
  });

  final ImportList list;
  final bool movies;
  final bool music;
  final bool books;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final tones = ServiceStatusColors.of(context);
    final (tone, icon, word) = !list.enabled
        ? (
            tones.warning,
            Icons.pause_circle_outline,
            strings.importListDisabled,
          )
        : list.addsAutomatically
        ? (tones.connected, Icons.sync, strings.importListAuto)
        : (tones.neutral, Icons.sync_disabled, strings.importListManual);
    final lines = [
      strings.importListSource(
        list.implementation ?? _kindWord(strings, list.kind),
      ),
      if (list.monitor case final monitor?)
        books
            ? strings.importListMonitorBooks(monitor.label(context))
            : music
            ? strings.importListMonitorMusic(monitor.label(context))
            : movies
            ? strings.importListMonitorMovies(monitor.label(context))
            : strings.importListMonitor(monitor.label(context)),
      if (books)
        list.searchesForMissing
            ? strings.importListSearchesBooks
            : strings.importListNoSearchBooks
      else if (music)
        list.searchesForMissing
            ? strings.importListSearchesMusic
            : strings.importListNoSearchMusic
      else if (movies)
        list.searchesForMissing
            ? strings.importListSearchesMovies
            : strings.importListNoSearchMovies
      else
        list.searchesForMissing
            ? strings.importListSearches
            : strings.importListNoSearch,
      if (list.seriesType case final seriesType?)
        if (_typeWord(strings, seriesType) case final type?)
          strings.importListType(type),
      if (list.seasonFolders case final folders?)
        folders
            ? strings.importListSeasonFolders
            : strings.importListNoSeasonFolders,
      if (list.qualityProfile case final profile?)
        strings.importListProfile(profile),
      if (list.metadataProfile case final profile?)
        strings.importListMetadataProfile(profile),
      if (list.rootFolder case final root?) strings.importListRoot(root),
    ];
    return StatusRow(
      colors: serviceColors(tone),
      icon: icon,
      word: word,
      title: list.name,
      lines: lines,
      sentence: [word, list.name, ...lines].join('. '),
    );
  }
}

String _kindWord(AppLocalizations strings, ImportListKind kind) =>
    switch (kind) {
      ImportListKind.program => strings.importListKindProgram,
      ImportListKind.plex => strings.importListKindPlex,
      ImportListKind.trakt => strings.importListKindTrakt,
      ImportListKind.simkl => strings.importListKindSimkl,
      ImportListKind.tmdb => strings.importListKindTmdb,
      ImportListKind.lastFm => strings.importListKindLastFm,
      ImportListKind.spotify => strings.importListKindSpotify,
      ImportListKind.goodreads => strings.importListKindGoodreads,
      ImportListKind.hardcover => strings.importListKindHardcover,
      ImportListKind.other => strings.importListKindOther,
      ImportListKind.advanced => strings.importListKindAdvanced,
      ImportListKind.unknown => strings.importListKindUnknown,
    };

String? _typeWord(AppLocalizations strings, SeriesType type) => switch (type) {
  SeriesType.standard => strings.addSeriesTypeStandard,
  SeriesType.daily => strings.addSeriesTypeDaily,
  SeriesType.anime => strings.addSeriesTypeAnime,
  SeriesType.unknown => null,
};
