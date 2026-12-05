import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import '../models/series_file.dart';
import 'file_details.dart';
import 'file_edit_page.dart';
import 'files_controller.dart';
import 'labels.dart';
import 'sonarr_actions.dart';
import 'sonarr_actions_controller.dart';
import 'sonarr_controllers.dart';
import 'sonarr_sources.dart';

const _namedInDialog = 5;

class FilesScreen extends ConsumerStatefulWidget {
  const FilesScreen({
    required this.sources,
    required this.seriesId,
    this.season,
    super.key,
  });

  final SonarrSources sources;

  final int seriesId;

  final int? season;

  @override
  ConsumerState<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends ConsumerState<FilesScreen> {
  final _selected = <int>{};
  var _failed = <int>{};
  var _busy = false;

  SonarrSources get _sources => widget.sources;
  ItemRef get _series => _sources.series(widget.seriesId);
  ItemKey get _key => (_sources, _series);

  List<SeriesFile> _shown(List<SeriesFile> all) => [
    for (final file in all)
      if (widget.season == null || file.seasonNumber == widget.season) file,
  ];

  Future<void> _refresh() async {
    ref.invalidate(seriesFilesProvider(_key));
    await ref.read(seriesFilesProvider(_key).future);
  }

  Future<void> _reload() async {
    ref.invalidate(seriesFilesProvider(_key));
    await ref
        .read(sonarrActionsProvider((_sources, MediaTarget(_series))).notifier)
        .reload();
  }

  void _toggle(int id) => setState(() {
    if (!_selected.remove(id)) _selected.add(id);
  });

  List<SeriesFile> _chosen(List<SeriesFile> shown) => [
    for (final file in shown)
      if (_selected.contains(file.id)) file,
  ];

  String _names(SonarrLocalizations strings, List<SeriesFile> files) => [
    for (final file in files.take(_namedInDialog)) file.relativePath,
    if (files.length > _namedInDialog)
      strings.moreFiles(files.length - _namedInDialog),
  ].join('\n');

  Future<void> _run(
    List<SeriesFile> files, {
    required ServiceResult<void> Function() action,
    required String accepted,
  }) async {
    setState(() {
      _busy = true;
      _failed = {};
    });
    final result = await runAction<void>(
      context,
      action: action,
      acceptedMessage: accepted,
      onRefresh: () {},
      onGone: () {},
    );
    if (!mounted) return;
    setState(() {
      switch (result) {
        case Ok():
          _selected.removeAll(files.map((file) => file.id));
        case Err(error: OutcomeUnknown()):
          break;
        case Err():
          _failed = {for (final file in files) file.id};
      }
    });
    await _reload();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _edit(List<SeriesFile> shown) async {
    final strings = SonarrLocalizations.of(context);
    final files = _chosen(shown);
    if (files.isEmpty || _busy) return;
    final change = await Navigator.of(context).push<FileChange>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) =>
            FileEditPage(sources: _sources, count: files.length),
      ),
    );
    if (change == null || !mounted) return;
    final confirmed = await showConfirmDialog(
      context,
      title: strings.changeFilesConfirmTitle,
      target: _names(strings, files),
      consequence: strings.changeFilesConsequence(
        files.length,
        changeSummary(strings, change),
      ),
      confirmLabel: strings.changeFilesConfirm,
      destructive: false,
    );
    if (!confirmed || !mounted) return;
    await _run(
      files,
      action: () => _sources.files.edit(files, change),
      accepted: strings.filesChanged(files.length),
    );
  }

  Future<void> _delete(List<SeriesFile> shown) async {
    final strings = SonarrLocalizations.of(context);
    final files = _chosen(shown);
    if (files.isEmpty || _busy) return;
    final confirmed = await showConfirmDialog(
      context,
      title: strings.deleteFilesTitle(files.length),
      target: _names(strings, files),
      consequence: strings.deleteFilesConsequence(files.length),
      confirmLabel: strings.deleteSelectedFiles,
    );
    if (!confirmed || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      final fresh = await _sources.files.read(_series);
      if (!mounted) return;
      final listed = switch (fresh) {
        Ok(:final value) => {for (final file in value) file.id: file.path},
        Err() => const <int, String>{},
      };
      if (!files.every((file) => listed[file.id] == file.path)) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.fileChanged)));
        ref.invalidate(seriesFilesProvider(_key));
        return;
      }
      await _run(
        files,
        action: () => _sources.files.delete(files),
        accepted: strings.filesDeleted(files.length),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final read = ref.watch(seriesFilesProvider(_key));
    final episodes = switch (ref.watch(episodesProvider(_key))) {
      ViewData(:final value) => value,
      _ => const <Episode>[],
    };
    final view = viewOf(read);
    final shown = switch (view) {
      ViewData(:final value) => _shown(value),
      _ => <SeriesFile>[],
    };
    final codes = _codes(strings, episodes);
    shown.sort((a, b) {
      final bySeason = a.seasonNumber.compareTo(b.seasonNumber);
      return bySeason != 0
          ? bySeason
          : a.relativePath.compareTo(b.relativePath);
    });
    final chosen = _chosen(shown);
    return SonarrActionsScope(
      sources: _sources,
      target: MediaTarget(_series),
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.season == null
                ? strings.filesTitle
                : '${strings.filesTitle}${strings.separator}'
                      '${seasonName(strings, widget.season!)}',
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: strings.refresh,
              onPressed: _busy ? null : () => unawaited(_refresh()),
            ),
          ],
        ),
        bottomNavigationBar: chosen.isEmpty
            ? null
            : _ActionBar(
                busy: _busy,
                onEdit: () => unawaited(_edit(shown)),
                onDelete: () => unawaited(_delete(shown)),
              ),
        body: RefreshIndicator(
          onRefresh: _refresh,
          child: StateScaffold<List<SeriesFile>>(
            state: switch (view) {
              ViewData() => ViewData(shown),
              final other => other,
            },
            itemId: _series,
            onRetry: () => unawaited(_refresh()),
            isEmpty: (files) => files.isEmpty,
            emptyMessage: strings.noFiles,
            builder: (context, files, {required isStale}) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                _SelectionHeader(
                  count: chosen.length,
                  allSelected: chosen.length == files.length,
                  busy: _busy,
                  onAll: () => setState(
                    () => _selected.addAll(files.map((file) => file.id)),
                  ),
                  onNone: () => setState(_selected.clear),
                ),
                if (_failed.isNotEmpty)
                  _FailedNotice(
                    files: [
                      for (final file in files)
                        if (_failed.contains(file.id)) file,
                    ],
                  ),
                for (final file in files)
                  _FileRow(
                    file: file,
                    episodes: codes[file.id] ?? const [],
                    selected: _selected.contains(file.id),
                    failed: _failed.contains(file.id),
                    busy: _busy,
                    onToggle: () => _toggle(file.id),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Map<int, List<String>> _codes(
    SonarrLocalizations strings,
    List<Episode> episodes,
  ) {
    final ordered = [...episodes]
      ..sort((a, b) {
        final bySeason = a.seasonNumber.compareTo(b.seasonNumber);
        return bySeason != 0
            ? bySeason
            : a.episodeNumber.compareTo(b.episodeNumber);
      });
    final codes = <int, List<String>>{};
    for (final episode in ordered) {
      if (episode.file case final file?) {
        (codes[file.id] ??= []).add(episodeCode(strings, episode));
      }
    }
    return codes;
  }
}

String changeSummary(SonarrLocalizations strings, FileChange change) => [
  if (change.quality case final quality?)
    strings.changeQualityTo(quality.quality.name),
  if (change.languages case final languages?)
    strings.changeLanguagesTo(
      languages.map((language) => language.name).join(strings.listSeparator),
    ),
  if (change.releaseGroup case final group?)
    strings.changeReleaseGroupTo(group),
].join(strings.separator);

class _SelectionHeader extends StatelessWidget {
  const _SelectionHeader({
    required this.count,
    required this.allSelected,
    required this.busy,
    required this.onAll,
    required this.onNone,
  });

  final int count;
  final bool allSelected;
  final bool busy;
  final VoidCallback onAll;
  final VoidCallback onNone;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(strings.filesSelected(count)),
          ),
          Wrap(
            spacing: 8,
            children: [
              if (!allSelected)
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: busy ? null : onAll,
                  child: Text(strings.selectAllFiles),
                ),
              if (count > 0)
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: busy ? null : onNone,
                  child: Text(strings.clearSelection),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FailedNotice extends StatelessWidget {
  const _FailedNotice({required this.files});

  final List<SeriesFile> files;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final tone = ItemStateColors.ofContext(context)
        .of(ItemState.needsAttention);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: tone.container,
          borderRadius: BorderRadius.circular(8),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: tone.onContainer),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(ItemState.needsAttention.stateIcon, color: tone.accent),
                  const SizedBox(width: 8),
                  Expanded(child: Text(strings.failedFilesTitle(files.length))),
                ],
              ),
              for (final file in files) Text(file.relativePath),
            ],
          ),
        ),
      ),
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.file,
    required this.episodes,
    required this.selected,
    required this.failed,
    required this.busy,
    required this.onToggle,
  });

  final SeriesFile file;
  final List<String> episodes;
  final bool selected;
  final bool failed;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final facts = [
      ?file.quality?.name,
      if (file.languages.isNotEmpty)
        file.languages
            .map((language) => language.name)
            .join(strings.listSeparator),
      ?file.releaseGroup,
      if (file.size > 0) formatBytes(context, file.size),
    ].join(strings.separator);
    return ListTile(
      selected: selected,
      contentPadding: const EdgeInsetsDirectional.only(start: 4, end: 8),
      leading: Checkbox(
        value: selected,
        semanticLabel: strings.selectFile(file.relativePath),
        onChanged: busy ? null : (_) => onToggle(),
      ),
      title: Text(file.relativePath),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (episodes.isNotEmpty) Text(episodes.join(strings.separator)),
          if (facts.isNotEmpty) Text(facts),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (file.cutoffNotMet case final notMet?)
                StateChip(
                  tone: colors.of(
                    notMet ? ItemState.partial : ItemState.downloaded,
                  ),
                  icon: (notMet ? ItemState.partial : ItemState.downloaded)
                      .stateIcon,
                  text: notMet ? strings.cutoffNotMet : strings.cutoffMet,
                ),
              if (failed)
                StateChip(
                  tone: colors.of(ItemState.needsAttention),
                  icon: ItemState.needsAttention.stateIcon,
                  text: strings.fileFailed,
                ),
            ],
          ),
        ],
      ),
      trailing: IconButton(
        icon: const Icon(Icons.info_outline),
        tooltip: strings.fileDetailsOf(file.relativePath),
        onPressed: () => unawaited(showFileDetails(context, file, episodes)),
      ),
      onTap: busy ? null : onToggle,
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.busy,
    required this.onEdit,
    required this.onDelete,
  });

  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final theme = Theme.of(context);
    return Material(
      elevation: 3,
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height / 2,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(strings.changeFiles),
                  onPressed: busy ? null : onEdit,
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  icon: const Icon(Icons.delete_outline),
                  label: Text(strings.deleteSelectedFiles),
                  onPressed: busy ? null : onDelete,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
