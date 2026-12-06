library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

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
                strings.importListsNote,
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
                if (lists.isEmpty) return Text(strings.importListsNone);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (final list in lists) ImportListRow(list)],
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
  const ImportListRow(this.list, {super.key});

  final ImportList list;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final tones = ServiceStatusColors.of(context);
    final (tone, icon, word) = list.addsAutomatically
        ? (tones.connected, Icons.sync, strings.importListAuto)
        : (tones.neutral, Icons.sync_disabled, strings.importListManual);
    final lines = [
      strings.importListSource(
        list.implementation ?? _kindWord(strings, list.kind),
      ),
      if (list.monitor case final monitor?)
        strings.importListMonitor(monitor.label(context)),
      list.searchesForMissing
          ? strings.importListSearches
          : strings.importListNoSearch,
      if (_typeWord(strings, list.seriesType) case final type?)
        strings.importListType(type),
      list.seasonFolders
          ? strings.importListSeasonFolders
          : strings.importListNoSeasonFolders,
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
