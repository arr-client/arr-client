library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import 'bazarr_source.dart';
import 'labels.dart';
import 'requests.dart';
import 'wanted_view.dart';

Future<bool> searchSelected(
  BuildContext context,
  WidgetRef ref,
  BazarrSource source,
  String name,
  List<SubtitleWant> wants,
) async {
  final strings = BazarrLocalizations.of(context);
  final requests = ref.read(requestsProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  if (wants.isEmpty ||
      wants.length > searchTitleLimit ||
      requestCount(wants) > searchRequestLimit) {
    return false;
  }
  final confirming = (source.instanceId, #batch);
  if (!requests.beginConfirm(confirming)) return false;
  final confirmed = await showConfirmDialog(
    context,
    title: strings.wantedBatchTitle(wants.length),
    target: [
      for (final want in wants)
        strings.wantedBatchLine(
          serverText(want.title) ?? strings.untitled,
          languageList(strings, want.missing),
        ),
    ].join('\n'),
    consequence: strings.wantedBatchConsequence(requestCount(wants), name),
    confirmLabel: strings.wantedBatchConfirm(requestCount(wants)),
    destructive: false,
  );
  requests.endConfirm(confirming);
  if (!confirmed) return false;
  if (!context.mounted) {
    if (messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(strings.serviceChanged(name))),
      );
    }
    return false;
  }
  final held = {
    for (final key in ref.read(requestsProvider).keys)
      if (key.instanceId == source.instanceId) key.media,
  };
  final run = SearchRun(planSearch(wants, held: held.contains));
  unawaited(
    run.run(
      (step) => requests.send(
        source,
        step.want.media,
        () => source.provider.autoSearch(step.want.media, step.language),
        queued: true,
      ),
    ),
  );
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _RunDialog(run: run),
  );
  return true;
}

class _RunDialog extends StatelessWidget {
  const _RunDialog({required this.run});

  final SearchRun run;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: run,
    builder: (context, _) {
      final strings = BazarrLocalizations.of(context);
      final theme = Theme.of(context);
      final titles = <SubtitleWant>[];
      for (final step in run.steps) {
        if (!titles.contains(step.want)) titles.add(step.want);
      }
      String outcome(SearchStep step) => switch (step.outcome) {
        SearchOutcome.waiting => strings.wantedOutcomeWaiting,
        SearchOutcome.sending => strings.wantedOutcomeSending,
        SearchOutcome.requested => strings.wantedOutcomeRequested,
        SearchOutcome.refused => strings.wantedOutcomeRefused,
        SearchOutcome.noAnswer => strings.wantedOutcomeNoAnswer,
        SearchOutcome.notSent => switch (step.failure) {
          final failure? => strings.wantedOutcomeNotSentWhy(
            failureMessage(context, failure),
          ),
          null => strings.wantedOutcomeNotSent,
        },
        SearchOutcome.stopped => strings.wantedOutcomeStopped,
        SearchOutcome.leftOut => strings.wantedOutcomeLeftOut,
      };
      return PopScope(
        canPop: run.done,
        child: AlertDialog(
          scrollable: true,
          title: Semantics(
            liveRegion: true,
            child: Text(
              run.done ? strings.wantedRunDoneTitle : strings.wantedRunTitle,
            ),
          ),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  run.done
                      ? strings.wantedRunSummary(
                          run.count(SearchOutcome.requested),
                          run.count(SearchOutcome.refused),
                          run.count(SearchOutcome.noAnswer),
                          run.count(SearchOutcome.notSent) +
                              run.count(SearchOutcome.stopped),
                          run.count(SearchOutcome.leftOut),
                        )
                      : strings.wantedRunProgress(
                          run.answered,
                          run.steps.length,
                        ),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (!run.done) ...[
                const SizedBox(height: 8),
                Text(strings.wantedRunKeepOpen),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: run.steps.isEmpty
                      ? null
                      : run.answered / run.steps.length,
                  semanticsLabel: strings.wantedRunTitle,
                ),
              ],
              if (run.done) ...[
                const SizedBox(height: 8),
                Text(strings.wantedRunNote),
                if (run.leftUnsent && (run.stopped || run.userStopped))
                  Text(strings.wantedRunStopped),
              ],
              for (final want in titles) ...[
                const SizedBox(height: 12),
                MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        serverText(want.title) ?? strings.untitled,
                        style: theme.textTheme.titleSmall,
                      ),
                      for (final step in run.steps.where(
                        (step) => step.want == want,
                      ))
                        Text(
                          strings.wantedOutcomeLine(
                            languageLabel(strings, step.language),
                            outcome(step),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            if (run.done)
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(strings.wantedRunClose),
              )
            else
              TextButton(
                onPressed: run.userStopped ? null : run.stop,
                child: Text(
                  run.userStopped
                      ? strings.wantedRunStopping
                      : strings.wantedRunStop,
                  semanticsLabel: run.userStopped
                      ? strings.wantedRunStopping
                      : strings.wantedRunStopLabel,
                ),
              ),
          ],
        ),
      );
    },
  );
}
