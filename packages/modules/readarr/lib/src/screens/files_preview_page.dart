library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/files.dart';
import '../l10n/generated/readarr_localizations.dart';
import '../models/file_previews.dart';
import 'labels.dart';
import 'readarr_actions_controller.dart';
import 'readarr_controllers.dart';
import 'readarr_sources.dart';

typedef FilesKey = (ReadarrSources, FileJob, ItemRef, ItemRef?);

final filesPreviewProvider = FutureProvider.autoDispose
    .family<Result<List<FilePreview>, ServiceFailure>, FilesKey>((ref, key) {
      final (sources, job, author, book) = key;
      return sources.files.preview(job, author, book: book);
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
  required ReadarrSources sources,
  required FileJob job,
  required ItemRef author,
  ItemRef? book,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (context) => FilesPreviewPage(
      sources: sources,
      job: job,
      author: author,
      book: book,
    ),
  ),
);

class FilesPreviewPage extends ConsumerStatefulWidget {
  const FilesPreviewPage({
    required this.sources,
    required this.job,
    required this.author,
    this.book,
    super.key,
  });

  final ReadarrSources sources;

  final FileJob job;

  final ItemRef author;

  final ItemRef? book;

  @override
  ConsumerState<FilesPreviewPage> createState() => _FilesPreviewPageState();
}

class _FilesPreviewPageState extends ConsumerState<FilesPreviewPage> {
  final _unticked = <int>{};
  var _busy = false;
  var _outOfDate = false;
  CommandProgress? _progress;
  late final CommandFollower _follower;

  FilesKey get _key => (widget.sources, widget.job, widget.author, widget.book);

  ItemRef get _shown => widget.book ?? widget.author;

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
    if (widget.book case final book?) {
      ref.invalidate(filesProvider((widget.sources, book)));
    }
    await ref
        .read(
          readarrActionsProvider((widget.sources, MediaTarget(_shown)))
              .notifier,
        )
        .reload();
  }

  void _reread() => ref.invalidate(filesPreviewProvider(_key));

  void _checkAgain() {
    setState(() => _outOfDate = false);
    _reread();
  }

  List<FilePreview> _open(List<FilePreview> items) => [
    for (final item in items)
      if (_blockOf(item) == null) item,
  ];

  List<FilePreview> _chosen(List<FilePreview> items) => [
    for (final item in _open(items))
      if (!_unticked.contains(item.fileId)) item,
  ];

  RetagBlock? _blockOf(FilePreview item) => switch (item) {
    RenameItem() => null,
    RetagItem(:final block) => block,
  };

  String _consequence(ReadarrLocalizations strings, int count, TagScrub scrub) {
    if (widget.job == FileJob.rename) {
      return strings.renameConfirmConsequence(count);
    }
    return [
      if (scrub == TagScrub.on) strings.retagScrubs,
      if (scrub == TagScrub.unknown) strings.retagScrubUnknown,
      strings.retagConfirmConsequence(count),
    ].join('\n\n');
  }

  Future<TagScrub> _scrub() async => widget.job == FileJob.retag
      ? widget.sources.files.tagScrub()
      : TagScrub.off;

  void _toggle(int id) => setState(() {
    if (!_unticked.remove(id)) _unticked.add(id);
  });

  String _name(FilePreview item) => switch (item) {
    RenameItem(:final existingPath) => existingPath,
    RetagItem(:final path) => path,
  };

  String _names(ReadarrLocalizations strings, List<FilePreview> items) => [
    for (final item in items.take(_namedInDialog)) _name(item),
    if (items.length > _namedInDialog)
      strings.filesMore(items.length - _namedInDialog),
  ].join('\n');

  Future<List<FilePreview>?> _fresh() async {
    final read = await widget.sources.files.preview(
      widget.job,
      widget.author,
      book: widget.book,
    );
    return switch (read) {
      Ok(:final value) => value,
      Err() => null,
    };
  }

  Future<void> _run(List<FilePreview> items) async {
    if (_busy) return;
    final chosen = _chosen(items);
    if (chosen.isEmpty) return;
    setState(() {
      _busy = true;
      _outOfDate = false;
    });
    final strings = ReadarrLocalizations.of(context);
    final rename = widget.job == FileJob.rename;
    try {
      final scrub = await _scrub();
      if (!mounted) return;
      final confirmed = await showConfirmDialog(
        context,
        title: rename
            ? strings.renameConfirmTitle(chosen.length)
            : strings.retagConfirmTitle(chosen.length),
        target: _names(strings, chosen),
        consequence: _consequence(strings, chosen.length, scrub),
        confirmLabel: rename ? strings.renameConfirm : strings.retagConfirm,
        destructive: false,
      );
      if (!confirmed || !mounted) return;
      final fresh = await _fresh();
      final scrubNow = await _scrub();
      if (!mounted) return;
      final current = <int, FilePreview>{
        for (final item in fresh ?? const <FilePreview>[]) item.fileId: item,
      };
      if (scrubNow != scrub ||
          !chosen.every(
            (item) => current[item.fileId]?.sameAs(item) ?? false,
          )) {
        setState(() => _outOfDate = true);
        _reread();
        return;
      }
      final ids = [for (final item in chosen) item.fileId];
      await runAction<Command>(
        context,
        action: () => _follower.start(
          _tracked,
          () => widget.sources.files.run(widget.job, widget.author, ids),
        ),
        acceptedMessage: strings.filesStarted(widget.job.name),
        onRefresh: _reread,
        onGone: _reread,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final rename = widget.job == FileJob.rename;
    final view = _viewOf(ref.watch(filesPreviewProvider(_key)));
    final items = switch (view) {
      ViewData(:final value) => value,
      _ => const <FilePreview>[],
    };
    final chosen = _chosen(items);
    final open = _open(items);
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
      bottomNavigationBar: open.isEmpty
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
              if (_open(items).isNotEmpty)
                _Header(
                  count: chosen.length,
                  all: chosen.length == _open(items).length,
                  busy: working,
                  onAll: () => setState(_unticked.clear),
                  onNone: () => setState(
                    () => _unticked.addAll(items.map((item) => item.fileId)),
                  ),
                ),
              for (final item in items)
                _FileRow(
                  item: item,
                  heading: item.bookTitle ?? fileName(_name(item)),
                  selected: !_unticked.contains(item.fileId),
                  blocked: switch (_blockOf(item)) {
                    null => null,
                    RetagBlock.calibre => strings.retagRowCalibre,
                    RetagBlock.libraryUnknown => strings.retagRowUnchecked,
                  },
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
    final strings = ReadarrLocalizations.of(context);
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
    final strings = ReadarrLocalizations.of(context);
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
    final strings = ReadarrLocalizations.of(context);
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
    required this.blocked,
    required this.busy,
    required this.onToggle,
  });

  final FilePreview item;
  final String heading;
  final bool selected;
  final String? blocked;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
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
    final reason = blocked;
    final tap = busy || reason != null ? null : onToggle;
    return Semantics(
      container: true,
      checked: reason == null ? selected : null,
      enabled: reason == null ? !busy : null,
      label: reason == null ? label : '$reason $label',
      onTap: tap,
      excludeSemantics: true,
      child: InkWell(
        onTap: tap,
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
                if (reason == null)
                  ExcludeSemantics(
                    child: Checkbox(
                      value: selected,
                      onChanged: busy ? null : (_) => onToggle(),
                    ),
                  )
                else
                  const SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(Icons.lock_outline),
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
                      if (reason != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(reason),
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

  String _spoken(ReadarrLocalizations strings, TagEdit change) =>
      strings.filesTagChange(
        change.field,
        change.oldValue ?? strings.filesTagEmpty,
        change.newValue ?? strings.filesTagEmpty,
      );

  List<Widget> _renameBody(
    BuildContext context,
    ReadarrLocalizations strings,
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
    ReadarrLocalizations strings,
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
    final strings = ReadarrLocalizations.of(context);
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
