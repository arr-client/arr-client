library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/destinations.dart';
import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../activity/queue/queue_labels.dart';
import '../calendar/calendar_tiles.dart';
import '../library/library_tiles.dart' show libraryHeroTag;
import 'coming_data.dart';

class ComingRing extends StatelessWidget {
  const ComingRing({required this.progress, super.key});

  final double progress;

  static const size = 32.0;

  @override
  Widget build(BuildContext context) {
    const cinema = CinemaColors.dark;
    final accent = ItemStateColors.dark.downloading.accent;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: cinema.scrim,
            shape: BoxShape.circle,
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CircularProgressIndicator(
                    value: ringValue(progress),
                    strokeWidth: 3,
                    color: accent,
                    backgroundColor: cinema.text.withValues(alpha: 0.25),
                  ),
                ),
                Icon(Icons.download, size: 14, color: accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ComingRail extends ConsumerWidget {
  const ComingRail({this.clientId, super.key});

  final String? clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = clientId;
    final titles = ref
        .watch(id == null ? comingProvider : clientComingProvider(id))
        .titles;
    final strings = AppLocalizations.of(context);
    if (titles.isEmpty) return const SizedBox.shrink();
    final scope = ref.watch(scopeProvider);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: PosterRail(
        title: strings.homeRailComingToLibrary,
        itemCount: titles.length,
        withReason: true,
        extraReasonLines: 1,
        onSeeAll: () =>
            context.go(destinationLocation(AppDestination.activity)),
        itemBuilder: (context, index, width) {
          final coming = titles[index];
          final line = queueGlanceLine(context, coming.item);
          return PosterCard(
            key: ValueKey((coming.instanceId, coming.target)),
            kind: coming.target.kind,
            images: coming.images,
            artwork: scope?.instance(coming.instanceId)?.context.artwork,
            title: coming.title,
            width: width,
            reason: line,
            extraReasonLines: 1,
            spokenReason: coming.waiting
                ? line
                : strings.homeComingSpoken((coming.ring * 100).floor(), line),
            corner: ComingRing(progress: coming.item.progress),
            index: index,
            count: titles.length,
            onTap: () => _open(context, ref, coming),
            heroTag: libraryHeroTag(coming.target),
          );
        },
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref, ComingTitle coming) {
    final library = ref
        .read(scopeProvider)
        ?.instance(coming.instanceId)
        ?.capability(CapabilityKind.library);
    if (library == null) {
      unawaited(
        context.push<void>(
          queueEntryLocation(coming.instanceId, coming.item.id),
        ),
      );
      return;
    }
    openItem(context, ref, coming.target, coming.title);
  }
}
