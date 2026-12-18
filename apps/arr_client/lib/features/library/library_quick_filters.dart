library;

import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'library_query.dart';
import 'state_appearance.dart';

class QuickFilters extends StatelessWidget {
  const QuickFilters({
    required this.choices,
    required this.selected,
    required this.onChoose,
    super.key,
  });

  final List<String> choices;

  final String selected;

  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    final height = math.max(
      48.0,
      MediaQuery.textScalerOf(context).scale(14) * 1.5 + 24,
    );
    return Semantics(
      container: true,
      label: strings.libraryQuickFilters,
      child: SizedBox(
        height: height,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: margin),
          child: Row(
            children: [
              for (final (index, choice) in choices.indexed) ...[
                if (index > 0) const SizedBox(width: 8),
                _QuickChip(
                  choice: choice,
                  selected: choice == selected,
                  onTap: () => onChoose(choice),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.choice,
    required this.selected,
    required this.onTap,
  });

  final String choice;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final (label, icon, state) = switch (choice) {
      quickAll => (strings.libraryQuickAll, Icons.apps, null),
      quickMonitored => (strings.libraryQuickMonitored, Icons.bookmark, null),
      quickUnmonitored => (
        strings.libraryQuickUnmonitored,
        ItemState.unmonitored.icon,
        ItemState.unmonitored,
      ),
      'continuing' => (strings.libraryQuickContinuing, Icons.autorenew, null),
      'ended' => (strings.libraryQuickEnded, Icons.stop_circle_outlined, null),
      'missing' => (
        strings.libraryQuickMissing,
        ItemState.missing.icon,
        ItemState.missing,
      ),
      'downloaded' => (
        strings.libraryQuickDownloaded,
        ItemState.downloaded.icon,
        ItemState.downloaded,
      ),
      'belowCutoff' => (
        strings.libraryQuickBelowCutoff,
        belowCutoffIcon,
        ItemState.needsAttention,
      ),
      'released' => (strings.libraryQuickReleased, Icons.event_available, null),
      'wanted' => (
        strings.libraryQuickWanted,
        Icons.bookmark_add_outlined,
        null,
      ),
      _ => (choice, Icons.filter_list, null),
    };
    final tone = state?.tone(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          child: ChoiceChip(
            avatar: Icon(icon, color: tone?.accent),
            label: Text(label),
            selected: selected,
            selectedColor: tone?.container,
            labelStyle: selected && tone != null
                ? TextStyle(color: tone.onContainer)
                : null,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (_) => onTap(),
          ),
        ),
      ),
    );
  }
}
