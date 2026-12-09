library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/unmapped.dart';
import '../l10n/generated/readarr_localizations.dart';
import '../models/unmapped_record.dart';
import 'match_file_screen.dart';
import 'tag_scrub_warning.dart';
import 'unconfirmed_imports.dart';

class UnmappedFilesScreen extends StatefulWidget {
  const UnmappedFilesScreen({
    required this.unmapped,
    required this.commands,
    required this.unconfirmed,
    super.key,
  });

  final ReadarrUnmapped unmapped;

  final CommandProvider commands;

  final UnconfirmedImports unconfirmed;

  @override
  State<UnmappedFilesScreen> createState() => _UnmappedFilesScreenState();
}

class _UnmappedFilesScreenState extends State<UnmappedFilesScreen> {
  ViewState<List<UnmappedFile>> _view = const ViewLoading();
  DateTime _readAt = DateTime.now();
  var _load = 0;
  var _busy = false;
  CommandProgress? _scan;
  CommandProgress? _import;
  Set<String> _scanned = const {};
  (UnmappedFile, FileMatch)? _importing;
  String? _note;
  late final CommandFollower _scanFollower;
  late final CommandFollower _importFollower;

  @override
  void initState() {
    super.initState();
    _scanFollower = CommandFollower(
      commandStatus: widget.commands.commandStatus,
      onChanged: (commands) {
        if (mounted) setState(() => _scan = commands[CommandAction.rescan]);
      },
      onEnded: () => unawaited(_scanEnded()),
    );
    _importFollower = CommandFollower(
      commandStatus: widget.commands.commandStatus,
      onChanged: (commands) {
        if (mounted) setState(() => _import = commands[CommandAction.rescan]);
      },
      onEnded: () => unawaited(_importEnded()),
    );
    widget.unconfirmed.addListener(_heldChanged);
    unawaited(_reload());
  }

  void _heldChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.unconfirmed.removeListener(_heldChanged);
    _scanFollower.dispose();
    _importFollower.dispose();
    super.dispose();
  }

  bool get _locked => _busy || (_scan?.busy ?? false) || _importing != null;

  Future<List<UnmappedFile>?> _reload() async {
    final load = ++_load;
    final read = await widget.unmapped.files();
    if (!mounted || load != _load) return null;
    setState(() {
      switch (read) {
        case Ok(:final value):
          _readAt = DateTime.now();
          _view = ViewData(value);
        case Err(:final error):
          _view = switch (_view) {
            ViewData(:final value) => ViewData(
              value,
              staleness: Staleness(fetchedAt: _readAt, failure: error),
            ),
            ViewLoading() || ViewError() => ViewError(error),
          };
      }
    });
    return read is Ok<List<UnmappedFile>, ServiceFailure> ? read.value : null;
  }

  Future<void> _scanEnded() async {
    final succeeded = _scan?.command?.outcome == CommandOutcome.succeeded;
    final left = await _reload();
    if (!mounted || left == null || !succeeded) return;
    final strings = ReadarrLocalizations.of(context);
    final paths = {for (final file in left) file.path};
    final matched = _scanned.difference(paths).length;
    setState(() {
      _note = [
        strings.unmappedScanMatched(matched),
        if (left.isNotEmpty) strings.unmappedScanLeft,
      ].join(' ');
    });
  }

  Future<void> _importEnded() async {
    final importing = _importing;
    if (importing == null) return;
    final (file, match) = importing;
    final progress = _import;
    final ran =
        progress != null &&
        !progress.lost &&
        progress.command?.status == CommandStatus.completed;
    final matched = await widget.unmapped.isMatched(file, match);
    final linked = matched is Ok<bool, ServiceFailure> && matched.value;
    final known = linked || ran && matched is Ok<bool, ServiceFailure>;
    if (known) widget.unconfirmed.remove(file);
    await _reload();
    if (!mounted) return;
    final strings = ReadarrLocalizations.of(context);
    setState(() {
      _importing = null;
      _import = null;
      _note = linked
          ? strings.matchDone(file.name, match.book.title)
          : known
          ? strings.matchNotDone(file.name)
          : strings.matchNotConfirmed(file.name);
    });
  }

  Future<TagScrub?> _scanAllowed() async {
    final check = await widget.unmapped.checkScan();
    if (!mounted) return null;
    final strings = ReadarrLocalizations.of(context);
    switch (check) {
      case Ok(value: ScanCheck(refused: false, :final scrub)):
        return scrub;
      case Ok():
        setState(() => _note = strings.unmappedScanRefused);
      case Err(:final error):
        final reason = failureMessage(context, error);
        setState(() => _note = '${strings.unmappedScanUnchecked} $reason');
    }
    return null;
  }

  Future<bool> _confirmScan() async {
    var scrub = await _scanAllowed();
    while (scrub != null) {
      if (!mounted) return false;
      final strings = ReadarrLocalizations.of(context);
      final confirmed = await showConfirmDialog(
        context,
        title: strings.unmappedAddMissingTitle,
        target: strings.unmappedAddMissingTarget,
        consequence: [
          strings.unmappedAddMissingConsequence,
          ?scrubWarning(strings, scrub),
        ].join('\n\n'),
        confirmLabel: strings.unmappedAddMissing,
        destructive: false,
        readFirst: true,
      );
      if (!confirmed || !mounted) return false;
      final now = await _scanAllowed();
      if (now == null) return false;
      if (now == TagScrub.off || now == scrub) return mounted;
      scrub = now;
    }
    return false;
  }

  Future<void> _addMissing(List<UnmappedFile> files) async {
    if (_locked) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    final bool confirmed;
    try {
      confirmed = await _confirmScan();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!confirmed || !mounted || _locked) return;
    _scanned = {for (final file in files) file.path};
    final strings = ReadarrLocalizations.of(context);
    await runAction<Command>(
      context,
      action: () =>
          _scanFollower.start(CommandAction.rescan, widget.unmapped.addMissing),
      acceptedMessage: strings.unmappedAddMissingStarted,
      onRefresh: () => unawaited(_reload()),
    );
  }

  Future<void> _match(UnmappedFile file) async {
    if (_locked || widget.unconfirmed.holds(file)) return;
    final match = await Navigator.of(context).push<FileMatch>(
      MaterialPageRoute(
        builder: (context) =>
            MatchFileScreen(unmapped: widget.unmapped, file: file),
      ),
    );
    if (match == null || !mounted || _locked) return;
    if (widget.unconfirmed.holds(file)) return;
    final strings = ReadarrLocalizations.of(context);
    setState(() {
      _note = null;
      _importing = (file, match);
    });
    var sent = false;
    var nothingImported = true;
    widget.unconfirmed.add(file);
    final result = await runAction<Command>(
      context,
      action: () => _importFollower.start(CommandAction.rescan, () async {
        final started = await widget.unmapped.match(
          file,
          match,
          onSend: () => sent = true,
        );
        if (started case Err(:final error)) {
          nothingImported = !sent || _refused(error);
          if (nothingImported) widget.unconfirmed.remove(file);
        }
        return started;
      }),
      acceptedMessage: strings.matchStarted,
      onRefresh: () => unawaited(_reload()),
      onGone: () => unawaited(_reload()),
      describeFailure: (message) => nothingImported
          ? '${strings.unmappedNothingImported} $message'
          : message,
    );
    if (result is Err && mounted) {
      setState(() {
        _importing = null;
        if (!nothingImported) _note = strings.matchNotConfirmed(file.name);
      });
      await _reload();
    }
  }

  Future<void> _delete(UnmappedFile file) async {
    if (_locked || widget.unconfirmed.holds(file)) return;
    final strings = ReadarrLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: strings.deleteFileTitle,
      target: file.path,
      consequence: strings.unmappedDeleteConsequence,
      confirmLabel: strings.deleteFile,
    );
    if (!confirmed || !mounted || _locked) return;
    if (widget.unconfirmed.holds(file)) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      await runAction<void>(
        context,
        action: () => widget.unmapped.delete(file),
        acceptedMessage: strings.fileDeleted,
        onRefresh: () {},
      );
      await _reload();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.unmappedTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.refresh,
            onPressed: () => unawaited(_reload()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: StateScaffold<List<UnmappedFile>>(
          state: _view,
          onRetry: () => unawaited(_reload()),
          builder: (context, files, {required isStale}) => LayoutBuilder(
            builder: (context, constraints) {
              final margin = screenMargin(constraints.maxWidth);
              return RefreshIndicator(
                onRefresh: _reload,
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(margin, 8, margin, 32),
                  itemCount: files.length + 1,
                  itemBuilder: (context, index) => index == 0
                      ? _header(context, files, isStale: isStale)
                      : _FileCard(
                          key: ValueKey(files[index - 1].id),
                          file: files[index - 1],
                          locked: isStale || _locked,
                          unconfirmed:
                              _importing == null &&
                              widget.unconfirmed.holds(files[index - 1]),
                          onMatch: () => unawaited(_match(files[index - 1])),
                          onDelete: () => unawaited(_delete(files[index - 1])),
                        ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header(
    BuildContext context,
    List<UnmappedFile> files, {
    required bool isStale,
  }) {
    final strings = ReadarrLocalizations.of(context);
    final importing = _importing;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(
            files.isEmpty
                ? strings.unmappedNone
                : strings.unmappedCount(files.length),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.person_add_alt),
            label: Text(strings.unmappedAddMissing),
            onPressed: isStale || _locked
                ? null
                : () => unawaited(_addMissing(files)),
          ),
          if (_scan case final scan?)
            CommandProgressView(action: CommandAction.rescan, progress: scan),
          if (importing != null && (_import?.busy ?? true))
            Semantics(
              container: true,
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(strings.matchRunning(importing.$1.name)),
                  LinearProgressIndicator(
                    semanticsLabel: strings.matchRunning(importing.$1.name),
                  ),
                ],
              ),
            ),
          if (_note case final note?)
            Semantics(container: true, liveRegion: true, child: Text(note)),
        ],
      ),
    );
  }
}

bool _refused(ServiceFailure failure) => switch (failure) {
  OutcomeUnknown() ||
  ServerError() ||
  MalformedResponse() ||
  ProxyInterception() ||
  Redirected() ||
  WrongService() => false,
  _ => true,
};

class _FileCard extends StatelessWidget {
  const _FileCard({
    required this.file,
    required this.locked,
    required this.unconfirmed,
    required this.onMatch,
    required this.onDelete,
    super.key,
  });

  final UnmappedFile file;

  final bool locked;

  final bool unconfirmed;

  final VoidCallback onMatch;

  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final block = switch (file.block) {
      UnmappedBlock.calibre => strings.unmappedCalibre,
      UnmappedBlock.outsideRootFolders => strings.unmappedOutside,
      null => null,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(file.name, style: theme.textTheme.titleSmall),
                  Text(file.folder, style: quiet),
                  Text(
                    [
                      formatBytes(context, file.size),
                      ?file.quality,
                    ].join(strings.separator),
                    style: quiet,
                  ),
                ],
              ),
            ),
            if (unconfirmed) Text(strings.unmappedUnconfirmed),
            if (block != null)
              Text(block)
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.link),
                    label: Text(
                      strings.unmappedMatch,
                      semanticsLabel: strings.unmappedMatchOf(file.name),
                    ),
                    onPressed: locked || unconfirmed ? null : onMatch,
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: theme.colorScheme.error,
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(
                      strings.deleteFile,
                      semanticsLabel: strings.deleteFileOf(file.name),
                    ),
                    onPressed: locked || unconfirmed ? null : onDelete,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
