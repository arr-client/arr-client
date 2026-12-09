library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import '../models/rename_preview.dart';
import 'files_controller.dart';
import 'labels.dart';
import 'sonarr_actions.dart';
import 'sonarr_actions_controller.dart';
import 'sonarr_sources.dart';

typedef RenameKey = (SonarrSources, ItemRef, int?);

final renamePreviewProvider = FutureProvider.autoDispose
    .family<Result<List<RenameItem>, ServiceFailure>, RenameKey>(
      (ref, key) async => switch (await key.$1.files.renamingAllowed()) {
        Err(:final error) => Err(error),
        Ok() => await key.$1.files.renamePreview(key.$2, season: key.$3),
      },
    );

const _namedInDialog = 5;

const _tracked = CommandAction.refresh;

Future<void> openRenamePreview(
  BuildContext context,
  SonarrSources sources,
  ItemRef series, {
  int? season,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (context) =>
        RenamePage(sources: sources, series: series, season: season),
  ),
);

class RenamePage extends ConsumerStatefulWidget {
  const RenamePage({
    required this.sources,
    required this.series,
    this.season,
    super.key,
  });

  final SonarrSources sources;

  final ItemRef series;

  final int? season;

  @override
  ConsumerState<RenamePage> createState() => _RenamePageState();
}

class _RenamePageState extends ConsumerState<RenamePage> {
  final _unticked = <int>{};
  var _busy = false;
  var _outOfDate = false;
  CommandProgress? _progress;
  late final CommandFollower _follower;

  RenameKey get _key => (widget.sources, widget.series, widget.season);

  @override
  void initState() {
    super.initState();
    _follower = CommandFollower(
      commandStatus: widget.sources.commands.commandStatus,
      onChanged: (commands) {
        if (mounted) setState(() => _progress = commands[_tracked]);
      },
      onEnded: () => unawaited(_ended()),
    );
  }

  @override
  void dispose() {
    _follower.dispose();
    super.dispose();
  }

  Future<void> _ended() async {
    if (!mounted) return;
    _reread();
    await ref
        .read(
          sonarrActionsProvider((widget.sources, MediaTarget(widget.series)))
              .notifier,
        )
        .reload();
    if (!mounted) return;
    ref.invalidate(seriesFilesProvider((widget.sources, widget.series)));
  }

  void _reread() {
    ref.invalidate(renamePreviewProvider(_key));
  }

  void _checkAgain() {
    setState(() => _outOfDate = false);
    _reread();
  }

  List<RenameItem> _chosen(List<RenameItem> items) => [
    for (final item in items)
      if (!_unticked.contains(item.fileId)) item,
  ];

  void _toggle(int id) => setState(() {
    if (!_unticked.remove(id)) _unticked.add(id);
  });

  String _names(SonarrLocalizations strings, List<RenameItem> items) => [
    for (final item in items.take(_namedInDialog)) item.existingPath,
    if (items.length > _namedInDialog)
      strings.moreFiles(items.length - _namedInDialog),
  ].join('\n');

  Future<void> _rename(List<RenameItem> items) async {
    if (_busy) return;
    final chosen = _chosen(items);
    if (chosen.isEmpty) return;
    setState(() {
      _busy = true;
      _outOfDate = false;
    });
    final strings = SonarrLocalizations.of(context);
    try {
      final confirmed = await showConfirmDialog(
        context,
        title: strings.renameConfirmTitle(chosen.length),
        target: _names(strings, chosen),
        consequence: strings.renameConfirmConsequence(chosen.length),
        confirmLabel: strings.renameConfirm,
        destructive: false,
      );
      if (!confirmed || !mounted) return;
      final fresh = await widget.sources.files.renamePreview(
        widget.series,
        season: widget.season,
      );
      if (!mounted) return;
      final current = switch (fresh) {
        Ok(:final value) => {for (final item in value) item.fileId: item},
        Err() => const <int, RenameItem>{},
      };
      if (!chosen.every(
        (item) => current[item.fileId]?.sameAs(item) ?? false,
      )) {
        setState(() => _outOfDate = true);
        _reread();
        return;
      }
      final ids = [for (final item in chosen) item.fileId];
      final sent = await runAction<Command>(
        context,
        action: () => _follower.start(
          _tracked,
          () => widget.sources.files.renameFiles(widget.series, ids),
        ),
        acceptedMessage: strings.renameStarted,
        onRefresh: _reread,
        onGone: _reread,
      );
      if (sent case Err(error: RenamingRefused()) when mounted) _reread();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final view = viewOf(ref.watch(renamePreviewProvider(_key)));
    final items = switch (view) {
      ViewData(:final value) => value,
      _ => const <RenameItem>[],
    };
    final chosen = _chosen(items);
    final working = _busy || (_progress?.busy ?? false);
    return SonarrActionsScope(
      sources: widget.sources,
      target: MediaTarget(widget.series),
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.season == null
                ? strings.previewRename
                : '${strings.previewRename}${strings.separator}'
                      '${seasonName(strings, widget.season!)}',
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: strings.renameCheckAgain,
              onPressed: working ? null : _checkAgain,
            ),
          ],
        ),
        bottomNavigationBar: items.isEmpty
            ? null
            : _RenameBar(
                count: chosen.length,
                busy: working,
                onRename: () => unawaited(_rename(items)),
              ),
        body: StateScaffold<List<RenameItem>>(
          state: view,
          itemId: widget.series,
          onRetry: _checkAgain,
          isEmpty: (items) => items.isEmpty && _progress == null,
          emptyMessage: strings.renameNothing,
          builder: (context, items, {required isStale}) => ListView(
            children: [
              if (_progress case final progress?)
                _RenameProgress(progress: progress),
              if (_outOfDate) _OutOfDate(onCheck: _checkAgain),
              if (items.isNotEmpty) ...[
                _Header(
                  count: chosen.length,
                  all: chosen.length == items.length,
                  busy: working,
                  onAll: () => setState(_unticked.clear),
                  onNone: () => setState(
                    () => _unticked.addAll(items.map((item) => item.fileId)),
                  ),
                ),
                for (final item in items)
                  _RenameRow(
                    item: item,
                    selected: !_unticked.contains(item.fileId),
                    busy: working,
                    onToggle: () => _toggle(item.fileId),
                  ),
              ] else
                _Nothing(text: strings.renameNothing),
            ],
          ),
        ),
      ),
    );
  }
}

class _Nothing extends StatelessWidget {
  const _Nothing({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        const Icon(Icons.inbox_outlined),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.count,
    required this.all,
    required this.busy,
    required this.onAll,
    required this.onNone,
  });

  final int count;
  final bool all;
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
              if (!all)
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

class _OutOfDate extends StatelessWidget {
  const _OutOfDate({required this.onCheck});

  final VoidCallback onCheck;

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
                  Expanded(child: Text(strings.renameOutOfDate)),
                ],
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: onCheck,
                  child: Text(strings.renameCheckAgain),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RenameProgress extends StatelessWidget {
  const _RenameProgress({required this.progress});

  final CommandProgress progress;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final command = progress.command;
    final (state, text) = progress.lost
        ? (ItemState.needsAttention, strings.renameLost)
        : switch (command?.outcome) {
            null => (ItemState.downloading, strings.renameSending),
            CommandOutcome.pending
                when command?.status == CommandStatus.queued =>
              (ItemState.downloading, strings.renameQueued),
            CommandOutcome.pending => (
              ItemState.downloading,
              strings.renameRunning,
            ),
            CommandOutcome.succeeded => (
              ItemState.downloaded,
              strings.renameDone,
            ),
            CommandOutcome.failed => (
              ItemState.needsAttention,
              strings.renameFailedResult,
            ),
            CommandOutcome.unknown => (
              ItemState.needsAttention,
              strings.renameUnknownResult,
            ),
          };
    final detail = progress.failure != null
        ? failureMessage(context, progress.failure!)
        : command?.message;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StateChip(
              tone: colors.of(state),
              icon: state.stateIcon,
              text: text,
            ),
            if (detail != null) Text(detail),
            if (progress.busy) ...[
              const SizedBox(height: 4),
              LinearProgressIndicator(semanticsLabel: text),
            ],
          ],
        ),
      ),
    );
  }
}

class _RenameRow extends StatelessWidget {
  const _RenameRow({
    required this.item,
    required this.selected,
    required this.busy,
    required this.onToggle,
  });

  final RenameItem item;
  final bool selected;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final diff = item.diff;
    final where = strings.renameWhere(
      seasonName(strings, item.seasonNumber),
      item.episodeNumbers.length,
      item.episodeNumbers.join(strings.listSeparator),
    );
    final base = Theme.of(context).textTheme.bodyMedium!;
    final removed = colors.of(ItemState.missing);
    final added = colors.of(ItemState.downloaded);

    Widget line(String label, List<InlineSpan> spans) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          Text.rich(TextSpan(style: base, children: spans)),
        ],
      ),
    );

    return Semantics(
      container: true,
      checked: selected,
      enabled: !busy,
      label: strings.renameRowLabel(where, diff.before, diff.after),
      onTap: busy ? null : onToggle,
      excludeSemantics: true,
      child: InkWell(
        onTap: busy ? null : onToggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              end: 16,
              top: 4,
              bottom: 8,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Checkbox(
                    value: selected,
                    onChanged: busy ? null : (_) => onToggle(),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          where,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      line(strings.renameCurrentName, [
                        TextSpan(text: diff.prefix),
                        if (diff.removed.isNotEmpty)
                          TextSpan(
                            text: diff.removed,
                            style: TextStyle(
                              backgroundColor: removed.container,
                              color: removed.onContainer,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        TextSpan(text: diff.suffix),
                      ]),
                      line(strings.renameNewName, [
                        TextSpan(text: diff.prefix),
                        if (diff.added.isNotEmpty)
                          TextSpan(
                            text: diff.added,
                            style: TextStyle(
                              backgroundColor: added.container,
                              color: added.onContainer,
                              fontWeight: FontWeight.bold,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        TextSpan(text: diff.suffix),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RenameBar extends StatelessWidget {
  const _RenameBar({
    required this.count,
    required this.busy,
    required this.onRename,
  });

  final int count;
  final bool busy;
  final VoidCallback onRename;

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    return Material(
      elevation: 3,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.drive_file_rename_outline),
                label: Text(strings.renameButton(count)),
                onPressed: busy || count == 0 ? null : onRename,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
