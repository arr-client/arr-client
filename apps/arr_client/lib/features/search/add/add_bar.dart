library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../add_request.dart';
import 'add_controller.dart';
import 'add_draft.dart';
import 'add_sends.dart';
import 'add_sheet.dart';
import 'add_state.dart';

const _target = 48.0;

bool isTitlePage(MediaKind kind) =>
    kind == MediaKind.movie || kind == MediaKind.series;

String? addPlanOf(BuildContext context, AddOptions options, AddDraft draft) {
  final strings = AppLocalizations.of(context);
  final folder = optionsOf(
    options,
    ServerOptionKind.rootFolder,
  ).where((option) => option.id == draft.rootFolderId).firstOrNull;
  final quality = optionsOf(
    options,
    ServerOptionKind.qualityProfile,
  ).where((option) => option.id == draft.qualityProfileId).firstOrNull;
  final monitor = options.monitorOptions
      .where((option) => option.id == draft.monitorOptionId)
      .firstOrNull;
  if (folder == null || quality == null || monitor == null) return null;
  return strings.addPlan(
    folder.label,
    quality.label,
    monitor.label(context),
    draft.searchNow ? strings.addPlanSearchNow : strings.addPlanSearchLater,
  );
}

class AddBar extends ConsumerWidget {
  const AddBar({required this.request, super.key});

  final AddRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final candidate = request.candidate;
    final targets = addTargets(ref.watch(scopeProvider), candidate.kind);
    final state = ref.watch(addProvider(request));
    final only = targets.length == 1 && isTitlePage(candidate.kind)
        ? targets.single.$1
        : null;
    final ready = only == null ? null : state.targets[only.instance.id];
    final plan = switch (ready) {
      TargetReady(:final remembered, :final draft, :final options)
          when remembered =>
        addPlanOf(context, options, draft),
      _ => null,
    };
    final margin = pageMargin(context);
    final height = MediaQuery.sizeOf(context).height;
    if (only == null || plan == null) {
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(margin, 8, margin, 16),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(_target, _target),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            icon: const Icon(Icons.add),
            label: Text(strings.addItem),
            onPressed: () => unawaited(showAddSheet(context, request)),
          ),
        ),
      );
    }
    final id = only.instance.id;
    final name = only.instance.name;
    final sending = ref.watch(
      addSendsProvider.select(
        (sends) => sends.sending.contains(addKey(id, candidate)),
      ),
    );
    final VoidCallback? change = sending
        ? null
        : () => unawaited(showAddSheet(context, request));
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: height * 0.5),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(margin, 8, margin, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                plan,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Semantics(
                  button: true,
                  label: strings.addChangeSpoken(candidate.title),
                  excludeSemantics: true,
                  onTap: change,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(_target, _target),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    onPressed: change,
                    child: Text(strings.addChange),
                  ),
                ),
              ),
              if (sending) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 8),
              ],
              Semantics(
                liveRegion: sending,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(_target, _target),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  onPressed: sending
                      ? null
                      : () => unawaited(_add(context, ref, request, id, name)),
                  child: Text(
                    sending
                        ? strings.addAdding(name)
                        : strings.addToService(name),
                    textAlign: TextAlign.center,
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

Future<void> _add(
  BuildContext context,
  WidgetRef ref,
  AddRequest request,
  String instanceId,
  String name,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final title = request.candidate.title;
  final result = await ref
      .read(addProvider(request).notifier)
      .submit(instanceId);
  if (result == null || !messenger.mounted) return;
  final strings = AppLocalizations.of(messenger.context);
  switch (result) {
    case Ok(:final value):
      final failure = value.searchFailure;
      final message = addedMessage(messenger.context, title, name, failure);
      messenger.showSnackBar(
        failure == null
            ? SnackBar(content: Text(message))
            : SnackBar(
                content: Text(message),
                persist: true,
                showCloseIcon: true,
              ),
      );
    case Err(:final error):
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            strings.addFailedOn(
              title,
              name,
              withSearchNote(
                messenger.context,
                error,
                addFailureMessage(messenger.context, error),
              ),
            ),
          ),
          persist: true,
          showCloseIcon: true,
        ),
      );
  }
}
