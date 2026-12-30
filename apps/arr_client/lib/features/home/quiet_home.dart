library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/destinations.dart';
import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/calendar_screen.dart';
import '../calendar/calendar_tiles.dart';
import '../calendar/today.dart';
import '../library/library_tiles.dart' show libraryHeroTag;
import 'library_suggestions.dart';
import 'refresh_home.dart';

class QuietHome extends ConsumerWidget {
  const QuietHome({
    required this.instances,
    required this.failure,
    required this.suggestions,
    required this.artworkOf,
    required this.discoverOffered,
    super.key,
  });

  final List<Instance> instances;

  final ServiceFailure? failure;

  final LibrarySuggestions suggestions;

  final ArtworkLoader? Function(String instanceId) artworkOf;

  final bool discoverOffered;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final enabled = instances.any((instance) => instance.enabled);
    final entries = suggestions.entries;
    final unread = failure;
    final bare = entries.isEmpty && unread == null;
    final now = ref.read(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (unread != null)
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              pageMargin(context),
              16,
              pageMargin(context),
              0,
            ),
            child: QuietReadFailure(
              failure: unread,
              heading: strings.homeFeedReadLine,
              onRetry: () => unawaited(refreshHome(ref)),
            ),
          ),
        if (entries.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: PosterRail(
              title: strings.homeFeedLibraryRail,
              itemCount: entries.length,
              readAt: unread != null || suggestions.staleAt(now)
                  ? suggestions.readAt
                  : null,
              square: suggestions.square,
              itemBuilder: (context, index, width) {
                final entry = entries[index];
                final item = entry.value;
                return PosterCard(
                  key: ValueKey(('suggest', entry.instanceId, item.ref)),
                  kind: item.ref.kind,
                  images: item.images,
                  artwork: artworkOf(entry.instanceId),
                  title: item.title,
                  width: width,
                  square: suggestions.square,
                  index: index,
                  count: entries.length,
                  onTap: () => openItem(context, ref, item.ref, item.title),
                  heroTag: libraryHeroTag(item.ref),
                );
              },
            ),
          ),
        if (bare)
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              pageMargin(context),
              SectionSpacing.betweenSections,
              pageMargin(context),
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    strings.homeFeedEmptyTitle,
                    style: CinemaText.railHeading(context),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  discoverOffered
                      ? strings.homeFeedEmptyDiscoverBody
                      : strings.homeFeedEmptyBody,
                  style: CinemaText.reason(context),
                ),
              ],
            ),
          ),
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            pageMargin(context) - 8,
            8,
            pageMargin(context),
            0,
          ),
          child: Wrap(
            spacing: 8,
            children: [
              if (discoverOffered)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () =>
                      context.go(destinationLocation(AppDestination.discover)),
                  child: Text(strings.tonightOpenDiscover),
                ),
              if (enabled)
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => unawaited(
                    context.push<void>(
                      calendarLocation(CalendarTab.agenda.name),
                    ),
                  ),
                  child: Text(strings.homeOpenCalendar),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
