library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import 'episode_steps.dart';
import 'sonarr_controllers.dart';

typedef SeriesNeighbours = ({Series? previous, Series? next});

const _noNeighbours = (previous: null, next: null);

SeriesNeighbours seriesNeighbours(List<LibraryItem> library, ItemRef current) {
  final ordered = [...library.whereType<Series>()]
    ..sort((a, b) {
      final byTitle = a.sortTitle.toLowerCase().compareTo(
        b.sortTitle.toLowerCase(),
      );
      return byTitle != 0 ? byTitle : a.ref.remoteId.compareTo(b.ref.remoteId);
    });
  final index = ordered.indexWhere((series) => series.ref == current);
  if (index < 0) return _noNeighbours;
  return (
    previous: index > 0 ? ordered[index - 1] : null,
    next: index < ordered.length - 1 ? ordered[index + 1] : null,
  );
}

final seriesNeighboursProvider = FutureProvider.autoDispose
    .family<SeriesNeighbours, ItemKey>((ref, key) async {
      final cached = await key.$1.library.cachedList();
      return switch (cached) {
        Ok(value: Cached(:final value)) => seriesNeighbours(value, key.$2),
        _ => _noNeighbours,
      };
    });

class SeriesSteps extends ConsumerWidget {
  const SeriesSteps({required this.sourcesKey, super.key});

  final ItemKey sourcesKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final neighbours =
        ref.watch(seriesNeighboursProvider(sourcesKey)).value ?? _noNeighbours;
    final previous = neighbours.previous;
    final next = neighbours.next;
    if (previous == null && next == null) return const SizedBox.shrink();
    final strings = SonarrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (previous != null)
            StepButton(
              icon: Icons.chevron_left,
              text: strings.previousSeries,
              spoken: strings.previousSeriesTo(previous.title),
              target: previous.ref,
            ),
          if (next != null)
            StepButton(
              icon: Icons.chevron_right,
              text: strings.nextSeries,
              spoken: strings.nextSeriesTo(next.title),
              target: next.ref,
              trailing: true,
            ),
        ],
      ),
    );
  }
}
