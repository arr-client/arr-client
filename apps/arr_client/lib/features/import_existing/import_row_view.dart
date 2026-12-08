library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../search/search_facts.dart';
import '../status/status_row.dart';
import 'import_match.dart';
import 'import_state.dart';
import 'import_text.dart';

typedef RowFacts = ({
  IconData icon,
  String word,
  ServiceStatusColor tone,
  String? detail,
});

String failureWords(
  BuildContext context,
  ServiceFailure failure,
  MediaKind kind,
) => switch (failure) {
  Conflict() => ImportText(AppLocalizations.of(context), kind).conflict,
  _ => failureMessage(context, failure),
};

RowFacts rowFacts(
  BuildContext context,
  ImportRow row,
  MediaKind kind, {
  required bool duplicate,
}) {
  final strings = AppLocalizations.of(context);
  final tones = ServiceStatusColors.of(context);
  final result = row.result;
  if (result is ResultAdding) {
    return (
      icon: Icons.sync,
      word: strings.seriesImportStateAdding,
      tone: tones.neutral,
      detail: null,
    );
  }
  if (result is ResultAdded) {
    return (
      icon: Icons.check_circle,
      word: strings.seriesImportStateAdded,
      tone: tones.connected,
      detail: null,
    );
  }
  if (result is ResultUnlisted) {
    return (
      icon: Icons.help_outline,
      word: strings.movieImportStateUnlisted,
      tone: tones.warning,
      detail: strings.movieImportUnlistedHint,
    );
  }
  if (result is ResultFailed) {
    return (
      icon: Icons.error_outline,
      word: strings.seriesImportStateFailed,
      tone: tones.problem,
      detail: failureWords(context, result.failure, kind),
    );
  }
  switch (row.lookup) {
    case LookupWaiting() || LookupRunning():
      return (
        icon: Icons.hourglass_empty,
        word: strings.seriesImportStateMatching,
        tone: tones.neutral,
        detail: null,
      );
    case LookupFailed(:final failure):
      return (
        icon: Icons.cloud_off_outlined,
        word: strings.seriesImportStateLookupFailed,
        tone: tones.problem,
        detail: failureWords(context, failure, kind),
      );
    case LookupStopped():
      return (
        icon: Icons.pause_circle_outline,
        word: strings.seriesImportStateStopped,
        tone: tones.neutral,
        detail: null,
      );
    case LookupDone():
      break;
  }
  if (row.chosen == null) {
    return (
      icon: Icons.search_off,
      word: strings.seriesImportStateNone,
      tone: tones.problem,
      detail: strings.seriesImportNoMatchHint,
    );
  }
  if (row.takenAlready) {
    return (
      icon: Icons.library_add_check_outlined,
      word: strings.seriesImportStateInLibrary,
      tone: tones.neutral,
      detail: null,
    );
  }
  if (duplicate) {
    return (
      icon: Icons.content_copy_outlined,
      word: ImportText(strings, kind).duplicate,
      tone: tones.warning,
      detail: null,
    );
  }
  if (row.chosenByUser) {
    return (
      icon: Icons.touch_app_outlined,
      word: strings.seriesImportStateChosen,
      tone: tones.connected,
      detail: null,
    );
  }
  return switch (row.kind) {
    MatchKind.exact => (
      icon: Icons.check_circle_outline,
      word: strings.seriesImportStateMatched,
      tone: tones.connected,
      detail: null,
    ),
    _ => (
      icon: Icons.help_outline,
      word: strings.seriesImportStateCheck,
      tone: tones.warning,
      detail: row.needsChoice ? ImportText(strings, kind).chooseHint : null,
    ),
  };
}

String titleLine(AddCandidate candidate) {
  final details = factDetails(candidate.facts, candidate.year);
  return details.isEmpty
      ? candidate.title
      : '${candidate.title} (${details.join(', ')})';
}

class StateLabel extends StatelessWidget {
  const StateLabel({required this.facts, super.key});

  final RowFacts facts;

  @override
  Widget build(BuildContext context) {
    final colors = serviceColors(facts.tone);
    final text = Theme.of(context).textTheme.labelLarge;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.container,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              facts.icon,
              size: MediaQuery.textScalerOf(context).scale(18),
              color: colors.accent,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                facts.word,
                style: text?.copyWith(
                  color: colors.onContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
