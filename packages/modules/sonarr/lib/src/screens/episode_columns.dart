library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import 'sonarr_sources.dart';

final episodeColumnsProvider = NotifierProvider.autoDispose
    .family<EpisodeColumnsController, Set<EpisodeColumn>, SonarrSources>(
      EpisodeColumnsController.new,
    );

class EpisodeColumnsController extends Notifier<Set<EpisodeColumn>> {
  EpisodeColumnsController(this.sources);

  final SonarrSources sources;

  var _chosen = false;

  @override
  Set<EpisodeColumn> build() {
    unawaited(_load());
    return EpisodeColumn.defaults;
  }

  Future<void> _load() async {
    final scope = sources.episodeColumns;
    if (scope == null) return;
    final saved = await scope.read();
    if (ref.mounted && !_chosen) state = saved;
  }

  Future<void> toggle(EpisodeColumn column, {required bool shown}) {
    _chosen = true;
    state = {
      for (final other in EpisodeColumn.values)
        if (other == column ? shown : state.contains(other)) other,
    };
    return sources.episodeColumns?.save(state) ?? Future<void>.value();
  }
}

String columnLabel(SonarrLocalizations strings, EpisodeColumn column) =>
    switch (column) {
      EpisodeColumn.runtime => strings.columnRuntime,
      EpisodeColumn.languages => strings.columnLanguages,
      EpisodeColumn.codecs => strings.columnCodecs,
      EpisodeColumn.releaseGroup => strings.columnReleaseGroup,
      EpisodeColumn.customFormats => strings.columnCustomFormats,
      EpisodeColumn.size => strings.columnSize,
      EpisodeColumn.path => strings.columnPath,
    };

Future<void> showEpisodeColumnsSheet(
  BuildContext context,
  SonarrSources sources,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => _ColumnsSheet(sources: sources),
);

class _ColumnsSheet extends ConsumerWidget {
  const _ColumnsSheet({required this.sources});

  final SonarrSources sources;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SonarrLocalizations.of(context);
    final shown = ref.watch(episodeColumnsProvider(sources));
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Semantics(
              header: true,
              child: Text(
                strings.rowOptionsTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(strings.rowOptionsHint),
          ),
          for (final column in EpisodeColumn.values)
            CheckboxListTile(
              value: shown.contains(column),
              title: Text(columnLabel(strings, column)),
              onChanged: (value) => unawaited(
                ref
                    .read(episodeColumnsProvider(sources).notifier)
                    .toggle(column, shown: value ?? false),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(strings.closeSheet),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
