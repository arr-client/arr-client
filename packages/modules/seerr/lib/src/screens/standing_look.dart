library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/standing.dart';
import '../l10n/generated/seerr_localizations.dart';

typedef StandingLook = ({ItemState tone, IconData icon, String word});

StandingLook seasonLook(SeerrLocalizations strings, SeasonState state) =>
    switch (state) {
      SeasonState.available => (
        tone: ItemState.downloaded,
        icon: Icons.check_circle_outline,
        word: strings.availabilityAvailable,
      ),
      SeasonState.partial => (
        tone: ItemState.partial,
        icon: Icons.timelapse,
        word: strings.availabilityPartial,
      ),
      SeasonState.processing => (
        tone: ItemState.downloading,
        icon: Icons.downloading,
        word: strings.availabilityProcessing,
      ),
      SeasonState.waiting => (
        tone: ItemState.needsAttention,
        icon: Icons.schedule,
        word: strings.availabilityPending,
      ),
      SeasonState.failed => (
        tone: ItemState.missing,
        icon: Icons.error_outline,
        word: strings.requestFailedStatus,
      ),
      SeasonState.blocklisted => (
        tone: ItemState.missing,
        icon: Icons.block,
        word: strings.availabilityBlocklisted,
      ),
      SeasonState.removed => (
        tone: ItemState.unmonitored,
        icon: Icons.delete_outline,
        word: strings.availabilityDeleted,
      ),
      SeasonState.notRequested => (
        tone: ItemState.unmonitored,
        icon: Icons.remove_circle_outline,
        word: strings.seasonNotRequested,
      ),
    };

class StandingChip extends StatelessWidget {
  const StandingChip(this.look, {this.text, super.key});

  final StandingLook look;

  final String? text;

  @override
  Widget build(BuildContext context) => StateChip(
    tone: look.tone.tone(context),
    icon: look.icon,
    text: text ?? look.word,
  );
}

String seasonName(SeerrLocalizations strings, int number) =>
    number == 0 ? strings.specials : strings.seasonNumber(number);

String? seasonsLabel(SeerrLocalizations strings, List<int> seasons) {
  if (seasons.isEmpty) return null;
  final sorted = [...seasons]..sort();
  return strings.seasonList(
    sorted.length,
    [for (final number in sorted) number == 0 ? strings.specials : '$number']
        .join(', '),
  );
}
