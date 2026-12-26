library;

import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'discover_search_row.dart';

const discoverInvitationButtonHeight = 48.0;

const _perks = [
  (Icons.trending_up, Color(0xFFE0A100)),
  (Icons.local_fire_department_outlined, Color(0xFFD9534F)),
  (Icons.upcoming_outlined, Color(0xFF4F8FD9)),
  (Icons.add_circle_outline, Color(0xFF3FA34D)),
];

class DiscoverInvitation extends StatelessWidget {
  const DiscoverInvitation({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final cinema = CinemaColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PosterRail.margin,
        16,
        PosterRail.margin,
        0,
      ),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        child: Material(
          color: cinema.raised,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final (icon, tone) in _perks)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: tone.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: SizedBox.square(
                            dimension: 48,
                            child: Icon(icon, color: tone, size: 28),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Semantics(
                  header: true,
                  child: Text(
                    strings.discoverInviteTitle,
                    style: CinemaText.railHeading(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.discoverInviteBody,
                  style: CinemaText.reason(context),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, discoverInvitationButtonHeight),
                  ),
                  onPressed: () =>
                      unawaited(context.push<void>(addInstanceLocation)),
                  icon: const Icon(Icons.add),
                  label: Text(strings.discoverInviteAdd),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DiscoverInvitationOnly extends StatelessWidget {
  const DiscoverInvitationOnly({required this.search, super.key});

  final bool search;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: ListView(
      children: [
        if (search) const DiscoverSearchRow(),
        const DiscoverInvitation(),
      ],
    ),
  );
}
