library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../home/open_link.dart';
import '../add_request.dart';
import 'add_controller.dart';
import 'add_draft.dart';
import 'add_form.dart';
import 'add_sends.dart';
import 'add_state.dart';
import 'open_item.dart';

Future<void> showAddSheet(BuildContext context, AddRequest request) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => AddSheet(request: request),
    );

class AddSheet extends ConsumerStatefulWidget {
  const AddSheet({required this.request, super.key});

  final AddRequest request;

  @override
  ConsumerState<AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends ConsumerState<AddSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(addProvider(widget.request).notifier).open();
    });
  }

  Future<void> _submit(String instanceId, String name) async {
    final strings = AppLocalizations.of(context);
    final title = widget.request.candidate.title;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);

    final result = await ref
        .read(addProvider(widget.request).notifier)
        .submit(instanceId);
    if (result == null || !messenger.mounted) return;
    final open = mounted && (route?.isCurrent ?? false);
    switch (result) {
      case Ok(:final value):
        if (open) navigator.pop();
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
        if (open) return;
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

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final candidate = widget.request.candidate;
    final provider = addProvider(widget.request);
    final state = ref.watch(provider);
    final targets = addTargets(ref.watch(scopeProvider), candidate.kind);
    final selected = targets
        .where((target) => target.$1.instance.id == state.selected)
        .firstOrNull
        ?.$1;
    final id = selected?.instance.id;
    final name = selected?.instance.name ?? '';
    final target = id == null ? null : state.targets[id];
    final help = switch (targets
        .where((target) => target.$1.instance.id == id)
        .firstOrNull
        ?.$2) {
      final ExplainedLookup explained => explained.helpPage,
      _ => null,
    };
    final sending =
        id != null &&
        ref.watch(
          addSendsProvider.select(
            (sends) => sends.sending.contains(addKey(id, candidate)),
          ),
        );

    final body = switch (target) {
      _ when targets.isEmpty => Text(strings.addNoService),
      null => const _Waiting(),
      TargetLoading(:final checking) => _Waiting(
        message: checking ? strings.addChecking(name) : null,
      ),
      TargetFailed(:final failure, :final after) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (after != null) ...[
            _Problem(
              withSearchNote(context, after, failureMessage(context, after)),
            ),
            const SizedBox(height: 8),
          ],
          _Problem(
            failure is NotFound
                ? _notFound(context, name, failure)
                : failureMessage(context, failure),
          ),
          if (_hinted(failure) || _hinted(after)) _HelpLink(help),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => ref.read(provider.notifier).retry(id!),
            child: Text(UiLocalizations.of(context).retry),
          ),
        ],
      ),
      TargetHeld(
        ref: final item,
        :final added,
        :final after,
        :final searchFailure,
      ) =>
        _Held(
          message: added
              ? addedMessage(context, candidate.title, name, searchFailure)
              : switch (after) {
                  OutcomeUnknown() => withSearchNote(
                    context,
                    after,
                    strings.addThereNow(name, candidate.title),
                  ),
                  _ => strings.addAlreadyHas(name, candidate.title),
                },
          name: name,
          location: itemLocation(selected, item, candidate.title),
        ),
      TargetReady(:final options, :final draft, :final problem) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (problem != null &&
              !(draft.gone.isNotEmpty && _isUnexplained(problem))) ...[
            _Problem(switch (problem) {
              NotFound() => _notFound(context, name, problem),
              OutcomeUnknown() => withSearchNote(
                context,
                problem,
                '${failureMessage(context, problem)}\n'
                '${strings.addNotListedYet(name)}',
              ),
              _ => addFailureMessage(context, problem),
            }),
            if (_hinted(problem)) _HelpLink(help),
            const SizedBox(height: 16),
          ],
          if (optionsOf(options, ServerOptionKind.rootFolder).isEmpty ||
              optionsOf(options, ServerOptionKind.qualityProfile).isEmpty ||
              (options.monitorOptions.isEmpty &&
                  options.monitorNewItemsOptions.isEmpty)) ...[
            _Problem(strings.addNothingToChoose(name)),
            const SizedBox(height: 16),
          ],
          for (final kind in draft.gone)
            if (optionsOf(options, kind).isNotEmpty) ...[
              _Problem(switch (kind) {
                ServerOptionKind.rootFolder => strings.addRootFolderGone(name),
                ServerOptionKind.metadataProfile =>
                  strings.addMetadataProfileGone(name),
                ServerOptionKind.qualityProfile ||
                ServerOptionKind.tag => strings.addQualityProfileGone(name),
              }),
              const SizedBox(height: 16),
            ],
          AddForm(
            options: options,
            draft: draft,
            enabled: !sending,
            onChanged: (draft) =>
                ref.read(provider.notifier).change(id!, draft),
          ),
        ],
      ),
    };

    final ready = target is TargetReady ? target : null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      strings.addSheetTitle(candidate.title),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (targets.isNotEmpty) ...[
                    AddChoice<String>(
                      label: strings.addTarget,
                      value: id,
                      items: {
                        for (final (active, _) in targets)
                          active.instance.id: switch (state.targets[active
                              .instance
                              .id]) {
                            TargetHeld() => strings.addServiceHasIt(
                              active.instance.name,
                            ),
                            null
                                when heldRef(candidate, active.instance.id) !=
                                    null =>
                              strings.addServiceHasIt(active.instance.name),
                            _ => active.instance.name,
                          },
                      },
                      onChanged: sending
                          ? null
                          : ref.read(provider.notifier).select,
                    ),
                    const SizedBox(height: 16),
                  ],
                  body,
                ],
              ),
            ),
          ),
          if (ready != null && id != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (sending) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: 8),
                  ],
                  Semantics(
                    liveRegion: sending,
                    child: FilledButton(
                      onPressed: sending || ready.draft.choices == null
                          ? null
                          : () => unawaited(_submit(id, name)),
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
        ],
      ),
    );
  }
}

bool _hinted(ServiceFailure? failure) =>
    failure is! AuthFailed && failure?.hint != null;

String _notFound(BuildContext context, String name, ServiceFailure failure) => [
  AppLocalizations.of(context).addNotFound(name),
  ?failure.hint?.call(context),
].join('\n');

bool _isUnexplained(ServiceFailure failure) =>
    failure is Validation && failure.messages.isEmpty;

String addFailureMessage(BuildContext context, ServiceFailure failure) =>
    _isUnexplained(failure)
    ? AppLocalizations.of(context).addNotAdded
    : failureMessage(context, failure);

String addedMessage(
  BuildContext context,
  String title,
  String name,
  ServiceFailure? searchFailure,
) {
  final strings = AppLocalizations.of(context);
  return switch (searchFailure) {
    null => strings.addAdded(title, name),
    OutcomeUnknown() => strings.addAddedSearchUnknown(title, name),
    final failure => strings.addAddedWithoutSearch(
      title,
      name,
      failureMessage(context, failure),
    ),
  };
}

String withSearchNote(
  BuildContext context,
  ServiceFailure failure,
  String message,
) => failure is OutcomeUnknown && failure.searchNotSent
    ? '$message\n${AppLocalizations.of(context).addSearchNotSent}'
    : message;

class _Waiting extends StatelessWidget {
  const _Waiting({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      children: [
        CircularProgressIndicator(
          semanticsLabel: UiLocalizations.of(context).loading,
        ),
        if (message case final message?) ...[
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: Text(message, textAlign: TextAlign.center),
          ),
        ],
      ],
    ),
  );
}

class _Problem extends StatelessWidget {
  const _Problem(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error),
      const SizedBox(width: 8),
      Expanded(child: Semantics(liveRegion: true, child: Text(message))),
    ],
  );
}

class _HelpLink extends StatelessWidget {
  const _HelpLink(this.page);

  final Uri? page;

  @override
  Widget build(BuildContext context) => switch (page) {
    final page? => Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        icon: const Icon(Icons.open_in_new),
        label: Text(AppLocalizations.of(context).lookupHelp),
        onPressed: () => unawaited(openWebPage(context, page)),
      ),
    ),
    null => const SizedBox.shrink(),
  };
}

class _Held extends StatelessWidget {
  const _Held({
    required this.message,
    required this.name,
    required this.location,
  });

  final String message;
  final String name;
  final String? location;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(liveRegion: true, child: Text(message)),
      if (location case final location?) ...[
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {
            final router = GoRouter.of(context);
            Navigator.pop(context);
            unawaited(router.push<void>(location));
          },
          child: Text(AppLocalizations.of(context).addOpenIn(name)),
        ),
      ],
    ],
  );
}
