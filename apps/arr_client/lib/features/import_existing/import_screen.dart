library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../search/add/add_form.dart';
import 'import_controller.dart';
import 'import_pick_screen.dart';
import 'import_row_tile.dart';
import 'import_state.dart';
import 'import_text.dart';

class ImportExistingScreen extends ConsumerWidget {
  const ImportExistingScreen({required this.instanceId, super.key});

  final String instanceId;

  MediaKind _kind(WidgetRef ref) =>
      importKind(ref.read(scopeProvider), instanceId) ?? MediaKind.series;

  Future<void> _confirmAndAdd(
    BuildContext context,
    WidgetRef ref,
    String name,
    bool searches,
  ) async {
    final strings = AppLocalizations.of(context);
    final text = ImportText(strings, _kind(ref));
    final count = planned(ref.read(importProvider(instanceId)).rows).length;
    if (count == 0) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text.confirmTitle(count)),
        content: SingleChildScrollView(
          child: Text(
            [
              text.confirmBody(count, name),
              if (searches) text.confirmSearches,
            ].join('\n\n'),
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(UiLocalizations.of(context).cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(text.add(count)),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    await ref
        .read(importProvider(instanceId).notifier)
        .addSelected(confirmedCount: count);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final active = ref.watch(
      scopeProvider.select((scope) => scope?.instance(instanceId)),
    );
    final kind =
        ref.watch(
          scopeProvider.select((scope) => importKind(scope, instanceId)),
        ) ??
        MediaKind.series;
    final text = ImportText(strings, kind);
    final state = ref.watch(importProvider(instanceId));
    final controller = ref.read(importProvider(instanceId).notifier);
    final phase = state.phase;
    final count = planned(state.rows).length;
    final name = active?.instance.name ?? '';
    final searches = phase is ImportReady && phase.draft.searchNow;

    return Scaffold(
      appBar: AppBar(title: Text(text.title)),
      body: active == null
          ? Center(child: Text(strings.servicePageGone))
          : switch (phase) {
              ImportLoading() => Center(
                child: CircularProgressIndicator(
                  semanticsLabel: UiLocalizations.of(context).loading,
                ),
              ),
              ImportFailed(:final failure) => _Failed(
                message: failureMessage(context, failure),
                onRetry: () => unawaited(controller.load()),
              ),
              ImportReady() => _Body(
                instanceId: instanceId,
                text: text,
                kind: kind,
                state: state,
                ready: phase,
                artwork: active.context.artwork,
                onRetryFailed: () {
                  controller.selectFailed();
                  unawaited(_confirmAndAdd(context, ref, name, searches));
                },
              ),
            },
      bottomNavigationBar: phase is! ImportReady
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  icon: const Icon(Icons.playlist_add),
                  label: Text(text.add(count)),
                  onPressed: count == 0 || state.running
                      ? null
                      : () => unawaited(
                          _confirmAndAdd(context, ref, name, searches),
                        ),
                ),
              ),
            ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            AppLocalizations.of(context).seriesImportLoadFailed,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            icon: const Icon(Icons.refresh),
            label: Text(UiLocalizations.of(context).retry),
            onPressed: onRetry,
          ),
        ],
      ),
    ),
  );
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.instanceId,
    required this.text,
    required this.kind,
    required this.state,
    required this.ready,
    required this.artwork,
    required this.onRetryFailed,
  });

  final String instanceId;
  final ImportText text;
  final MediaKind kind;
  final ImportState state;
  final ImportReady ready;
  final ArtworkLoader? artwork;
  final VoidCallback onRetryFailed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final controller = ref.read(importProvider(instanceId).notifier);
    final root = ready.root;
    final duplicates = duplicatePaths(state.rows);
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(margin, 16, margin, 0),
              sliver: SliverList.list(
                children: [
                  Text(text.intro),
                  const SizedBox(height: 16),
                  Semantics(
                    header: true,
                    child: Text(
                      text.optionsHeading,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AddForm(
                    options: ready.options,
                    draft: ready.draft,
                    enabled: !state.running,
                    onChanged: controller.change,
                  ),
                  const SizedBox(height: 8),
                  if (state.selectionChanged)
                    _Changed(message: strings.seriesImportSelectionChanged),
                  if (state.running)
                    _Progress(sent: state.sent, total: state.total)
                  else if (state.added + state.failed + state.unlisted > 0)
                    _Summary(
                      added: state.added,
                      failed: state.failed,
                      unlisted: state.unlisted,
                      onRetry: onRetryFailed,
                    ),
                  if (root == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(text.noRoot),
                    )
                  else ...[
                    const SizedBox(height: 8),
                    Semantics(
                      header: true,
                      liveRegion: true,
                      child: Text(
                        strings.seriesImportFolders(
                          state.rows.length,
                          root.path,
                        ),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    if (state.matching > 0) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          strings.seriesImportMatching(state.matching),
                        ),
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          icon: const Icon(Icons.stop_circle_outlined),
                          label: Text(strings.seriesImportStopLookups),
                          onPressed: controller.stopLookups,
                        ),
                      ),
                    ],
                    if (state.rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(text.noFolders(root.path)),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: state.running
                                ? null
                                : controller.selectMatched,
                            child: Text(strings.seriesImportSelectMatched),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: state.running
                                ? null
                                : controller.clearSelection,
                            child: Text(strings.seriesImportClearSelection),
                          ),
                        ],
                      ),
                  ],
                ],
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(margin, 0, margin, 24),
              sliver: SliverList.builder(
                itemCount: state.rows.length,
                itemBuilder: (context, index) {
                  final row = state.rows[index];
                  return ImportRowTile(
                    key: ValueKey(row.folder.path),
                    row: row,
                    kind: kind,
                    duplicate: duplicates.contains(row.folder.path),
                    busy: state.running,
                    artwork: artwork,
                    onSelected: (selected) =>
                        controller.toggle(row.folder.path, selected: selected),
                    onRetryLookup: () =>
                        unawaited(controller.retryLookup(row.folder.path)),
                    onChange: () => unawaited(
                      Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => ChooseMatchScreen(
                            instanceId: instanceId,
                            folder: row.folder,
                            initial: row.candidates,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.sent, required this.total});

  final int sent;
  final int total;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)
        .seriesImportProgress(sent < total ? sent + 1 : total, total);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(liveRegion: true, child: Text(text)),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: total == 0 ? null : sent / total,
            semanticsLabel: text,
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.added,
    required this.failed,
    required this.unlisted,
    required this.onRetry,
  });

  final int added;
  final int failed;
  final int unlisted;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final tones = ServiceStatusColors.of(context);
    final tone = failed > 0
        ? tones.problem
        : unlisted > 0
        ? tones.warning
        : tones.connected;
    final colors = (
      container: tone.container,
      onContainer: tone.onContainer,
      accent: tone.accent,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        color: colors.container,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    failed > 0
                        ? Icons.error_outline
                        : unlisted > 0
                        ? Icons.help_outline
                        : Icons.check_circle,
                    color: colors.accent,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        [
                          strings.seriesImportSummary(added, failed),
                          if (unlisted > 0)
                            strings.importSummaryUnlisted(unlisted),
                        ].join('\n'),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: colors.onContainer),
                      ),
                    ),
                  ),
                ],
              ),
              if (failed > 0)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: colors.onContainer,
                    ),
                    icon: const Icon(Icons.refresh),
                    label: Text(strings.seriesImportRetryFailed(failed)),
                    onPressed: onRetry,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Changed extends StatelessWidget {
  const _Changed({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final tone = ServiceStatusColors.of(context).warning;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        color: tone.container,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_amber_outlined, color: tone.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(color: tone.onContainer),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
