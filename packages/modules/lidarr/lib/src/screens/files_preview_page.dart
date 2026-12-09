library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/files.dart';
import '../l10n/generated/lidarr_localizations.dart';
import '../models/file_previews.dart';
import 'labels.dart';
import 'lidarr_actions_controller.dart';
import 'lidarr_controllers.dart';
import 'lidarr_sources.dart';

typedef FilesKey = (LidarrSources, FileJob, ItemRef, ItemRef?);

final filesPreviewProvider = FutureProvider.autoDispose
    .family<Result<List<FilePreview>, ServiceFailure>, FilesKey>((
      ref,
      key,
    ) async {
      final (sources, job, artist, album) = key;
      return switch (await sources.files.allowed(job)) {
        Err(:final error) => Err(error),
        Ok() => await sources.files.preview(job, artist, album: album),
      };
    });

ViewState<List<FilePreview>> _viewOf(
  AsyncValue<Result<List<FilePreview>, ServiceFailure>> read,
) => switch (read.value) {
  Ok(:final value) => ViewData(value),
  Err(:final error) => ViewError(error),
  null => const ViewLoading(),
};

const _namedInDialog = 5;

const _tracked = CommandAction.refresh;

Future<void> openFilesPreview(
  BuildContext context, {
  required LidarrSources sources,
  required FileJob job,
  required ItemRef artist,
  ItemRef? album,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (context) => FilesPreviewPage(
      sources: sources,
      job: job,
      artist: artist,
      album: album,
    ),
  ),
);

class FilesPreviewPage extends ConsumerStatefulWidget {
  const FilesPreviewPage({
    required this.sources,
    required this.job,
    required this.artist,
    this.album,
    super.key,
  });

  final LidarrSources sources;

  final FileJob job;

  final ItemRef artist;

  final ItemRef? album;

  @override
  ConsumerState<FilesPreviewPage> createState() => _FilesPreviewPageState();
}

class _FilesPreviewPageState extends ConsumerState<FilesPreviewPage> {
  final _unticked = <int>{};
  var _busy = false;
  var _outOfDate = false;
  CommandProgress? _progress;
  late final CommandFollower _follower;

  FilesKey get _key =>
      (widget.sources, widget.job, widget.artist, widget.album);

  ItemRef get _shown => widget.album ?? widget.artist;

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
    final albums = {
      for (final item in _items) item.albumId,
      ?widget.album?.remoteId,
    };
    _reread();
    for (final id in albums) {
      ref.invalidate(
        tracksProvider((widget.sources, widget.sources.album(id))),
      );
    }
    await ref
        .read(
          lidarrActionsProvider((widget.sources, MediaTarget(_shown))).notifier,
        )
        .reload();
  }

  List<FilePreview> get _items =>
      switch (ref.read(filesPreviewProvider(_key))) {
        AsyncData(value: Ok(:final value)) => value,
        _ => const [],
      };

  void _reread() => ref.invalidate(filesPreviewProvider(_key));

  void _checkAgain() {
    setState(() => _outOfDate = false);
    _reread();
  }

  List<FilePreview> _chosen(List<FilePreview> items) => [
    for (final item in items)
      if (!_unticked.contains(item.fileId)) item,
  ];

  void _toggle(int id) => setState(() {
    if (!_unticked.remove(id)) _unticked.add(id);
  });

  String _name(FilePreview item) => switch (item) {
    RenameItem(:final existingPath) => existingPath,
    RetagItem(:final path) => path,
  };

  String _names(LidarrLocalizations strings, List<FilePreview> items) => [
    for (final item in items.take(_namedInDialog)) _name(item),
    if (items.length > _namedInDialog)
      strings.filesMore(items.length - _namedInDialog),
  ].join('\n');

  Future<List<FilePreview>?> _fresh() async {
    final read = await widget.sources.files.preview(
      widget.job,
      widget.artist,
      album: widget.album,
    );
    return switch (read) {
      Ok(:final value) => value,
      Err() => null,
    };
  }

  Future<bool> _confirm(List<FilePreview> chosen) async {
    final strings = LidarrLocalizations.of(context);
    final rename = widget.job == FileJob.rename;
    var scrub = rename ? TagScrub.off : await widget.sources.files.tagScrub();
    while (true) {
      if (!mounted) return false;
      final confirmed = await showConfirmDialog(
        context,
        title: rename
            ? strings.renameConfirmTitle(chosen.length)
            : strings.retagConfirmTitle(chosen.length),
        target: _names(strings, chosen),
        consequence: [
          rename
              ? strings.renameConfirmConsequence(chosen.length)
              : strings.retagConfirmConsequence(chosen.length),
          if (scrub == TagScrub.on) strings.retagScrubs,
          if (scrub == TagScrub.unknown) strings.retagScrubUnknown,
        ].join('\n\n'),
        confirmLabel: rename ? strings.renameConfirm : strings.retagConfirm,
        destructive: false,
      );
      if (!confirmed || !mounted) return false;
      if (rename) return true;
      final now = await widget.sources.files.tagScrub();
      if (now == TagScrub.off || now == scrub) return mounted;
      scrub = now;
    }
  }

  Future<void> _run(List<FilePreview> items) async {
    if (_busy) return;
    final chosen = _chosen(items);
    if (chosen.isEmpty) return;
    setState(() {
      _busy = true;
      _outOfDate = false;
    });
    final strings = LidarrLocalizations.of(context);
    try {
      if (!await _confirm(chosen) || !mounted) return;
      final fresh = await _fresh();
      if (!mounted) return;
      final current = <int, FilePreview>{
        for (final item in fresh ?? const <FilePreview>[]) item.fileId: item,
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
          () => widget.sources.files.run(widget.job, widget.artist, ids),
        ),
        acceptedMessage: strings.filesStarted(widget.job.name),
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
    final strings = LidarrLocalizations.of(context);
    final rename = widget.job == FileJob.rename;
    final view = _viewOf(ref.watch(filesPreviewProvider(_key)));
    final items = switch (view) {
      ViewData(:final value) => value,
      _ => const <FilePreview>[],
    };
    final tracks = _tracksOf(items);
    final chosen = _chosen(items);
    final working = _busy || (_progress?.busy ?? false);
    final nothing = rename ? strings.renameNothing : strings.retagNothing;
    return Scaffold(
      appBar: AppBar(
        title: Text(rename ? strings.previewRename : strings.previewRetag),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.filesCheckAgain,
            onPressed: working ? null : _checkAgain,
          ),
        ],
      ),
      bottomNavigationBar: items.isEmpty
          ? null
          : _RunBar(
              rename: rename,
              count: chosen.length,
              busy: working,
              onRun: () => unawaited(_run(items)),
            ),
      body: StateScaffold<List<FilePreview>>(
        state: view,
        itemId: _shown,
        onRetry: _checkAgain,
        isEmpty: (items) => items.isEmpty && _progress == null,
        emptyMessage: nothing,
        builder: (context, items, {required isStale}) => ListView(
          children: [
            if (_progress case final progress?)
              _Progress(job: widget.job, progress: progress),
            if (_outOfDate) _OutOfDate(job: widget.job, onCheck: _checkAgain),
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
                _FileRow(
                  item: item,
                  heading: _heading(strings, item, tracks),
                  selected: !_unticked.contains(item.fileId),
                  busy: working,
                  onToggle: () => _toggle(item.fileId),
                ),
            ] else
              _Nothing(text: nothing),
          ],
        ),
      ),
    );
  }

  Map<int, Track> _tracksOf(List<FilePreview> items) {
    final found = <int, Track>{};
    for (final album in {for (final item in items) item.albumId}) {
      final read = ref.watch(
        tracksProvider((widget.sources, widget.sources.album(album))),
      );
      if (read case ViewData(:final value)) {
        for (final track in value) {
          if (track.file case final file?) found[file.id] = track;
        }
      }
    }
    return found;
  }

  String _heading(
    LidarrLocalizations strings,
    FilePreview item,
    Map<int, Track> tracks,
  ) {
    final track = tracks[item.fileId];
    if (track == null) {
      return strings.filesTracks(
        item.trackNumbers.length,
        item.trackNumbers.join(', '),
      );
    }
    final named = numberedTrack(strings, track);
    final album = track.parentTitle;
    return album == null || album.isEmpty
        ? named
        : strings.filesTrackOnAlbum(named, album);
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
    final strings = LidarrLocalizations.of(context);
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
                  child: Text(strings.filesSelectAll),
                ),
              if (count > 0)
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: busy ? null : onNone,
                  child: Text(strings.filesClearSelection),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OutOfDate extends StatelessWidget {
  const _OutOfDate({required this.job, required this.onCheck});

  final FileJob job;

  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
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
                  Expanded(child: Text(strings.filesOutOfDate(job.name))),
                ],
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: onCheck,
                  child: Text(strings.filesCheckAgain),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.job, required this.progress});

  final FileJob job;

  final CommandProgress progress;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    final colors = ItemStateColors.ofContext(context);
    final command = progress.command;
    final name = job.name;
    final (state, text) = progress.lost
        ? (ItemState.needsAttention, strings.filesLost(name))
        : switch (command?.outcome) {
            null => (ItemState.downloading, strings.filesSending(name)),
            CommandOutcome.pending
                when command?.status == CommandStatus.queued =>
              (ItemState.downloading, strings.filesQueued(name)),
            CommandOutcome.pending => (
              ItemState.downloading,
              strings.filesRunning(name),
            ),
            CommandOutcome.succeeded => (
              ItemState.downloaded,
              strings.filesDone(name),
            ),
            CommandOutcome.failed => (
              ItemState.needsAttention,
              strings.filesFailed(name),
            ),
            CommandOutcome.unknown => (
              ItemState.needsAttention,
              strings.filesUnknown(name),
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

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.item,
    required this.heading,
    required this.selected,
    required this.busy,
    required this.onToggle,
  });

  final FilePreview item;
  final String heading;
  final bool selected;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    final (label, body) = switch (item) {
      final RenameItem rename => (
        strings.filesRenameRowLabel(
          heading,
          rename.diff.before,
          rename.diff.after,
        ),
        _renameBody(context, strings, rename),
      ),
      final RetagItem retag => (
        strings.filesRetagRowLabel(
          heading,
          retag.path,
          retag.changes.map((change) => _spoken(strings, change)).join('; '),
        ),
        _retagBody(context, strings, retag),
      ),
    };
    return Semantics(
      container: true,
      checked: selected,
      enabled: !busy,
      label: label,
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
                          heading,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      ...body,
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

  String _spoken(LidarrLocalizations strings, TagEdit change) =>
      strings.filesTagChange(
        change.field,
        change.oldValue ?? strings.filesTagEmpty,
        change.newValue ?? strings.filesTagEmpty,
      );

  List<Widget> _renameBody(
    BuildContext context,
    LidarrLocalizations strings,
    RenameItem rename,
  ) {
    final colors = ItemStateColors.ofContext(context);
    final diff = rename.diff;
    final base = Theme.of(context).textTheme.bodyMedium!;
    final removed = colors.of(ItemState.missing);
    final added = colors.of(ItemState.downloaded);
    return [
      _line(
        context,
        strings.filesCurrentPath,
        TextSpan(
          style: base,
          children: [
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
          ],
        ),
      ),
      _line(
        context,
        strings.filesNewPath,
        TextSpan(
          style: base,
          children: [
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
          ],
        ),
      ),
    ];
  }

  List<Widget> _retagBody(
    BuildContext context,
    LidarrLocalizations strings,
    RetagItem retag,
  ) {
    final colors = ItemStateColors.ofContext(context);
    final base = Theme.of(context).textTheme.bodyMedium!;
    final removed = colors.of(ItemState.missing);
    final added = colors.of(ItemState.downloaded);
    return [
      _line(
        context,
        strings.filesFile,
        TextSpan(text: retag.path, style: base),
      ),
      for (final change in retag.changes)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(change.field, style: Theme.of(context).textTheme.labelLarge),
              Text.rich(
                TextSpan(
                  style: base,
                  children: [
                    TextSpan(text: '${strings.filesCurrentValue}: '),
                    TextSpan(
                      text: change.oldValue ?? strings.filesTagEmpty,
                      style: TextStyle(
                        backgroundColor: removed.container,
                        color: removed.onContainer,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  ],
                ),
              ),
              Text.rich(
                TextSpan(
                  style: base,
                  children: [
                    TextSpan(text: '${strings.filesNewValue}: '),
                    TextSpan(
                      text: change.newValue ?? strings.filesTagEmpty,
                      style: TextStyle(
                        backgroundColor: added.container,
                        color: added.onContainer,
                        fontWeight: FontWeight.bold,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
    ];
  }

  Widget _line(BuildContext context, String label, InlineSpan text) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        Text.rich(text),
      ],
    ),
  );
}

class _RunBar extends StatelessWidget {
  const _RunBar({
    required this.rename,
    required this.count,
    required this.busy,
    required this.onRun,
  });

  final bool rename;
  final int count;
  final bool busy;
  final VoidCallback onRun;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    return Material(
      elevation: 3,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            children: [
              FilledButton.icon(
                icon: Icon(
                  rename
                      ? Icons.drive_file_rename_outline
                      : Icons.label_outline,
                ),
                label: Text(
                  rename
                      ? strings.renameButton(count)
                      : strings.retagButton(count),
                ),
                onPressed: busy || count == 0 ? null : onRun,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
