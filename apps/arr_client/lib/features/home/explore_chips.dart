library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'explore_data.dart';
import 'library_suggestions.dart';

String exploreLengthLabel(AppLocalizations strings, ExploreLength length) =>
    switch (length) {
      ExploreLength.short => strings.exploreLengthShort,
      ExploreLength.medium => strings.exploreLengthMedium,
      ExploreLength.long => strings.exploreLengthLong,
    };

class HomeExplore extends ConsumerWidget {
  const HomeExplore({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choices = exploreChoices(ref.watch(libraryHeldProvider));
    if (choices.isEmpty) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    final readAt = choices.readAt;
    return Padding(
      padding: const EdgeInsets.only(top: SectionSpacing.betweenSections),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.symmetric(
                horizontal: pageMargin(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      strings.exploreHeading,
                      style: CinemaText.railHeading(context),
                    ),
                  ),
                  Text(strings.exploreNote, style: CinemaText.reason(context)),
                  if (readAt != null) ReadStamp(readAt: readAt),
                ],
              ),
            ),
            const SizedBox(height: SectionSpacing.headingToContent),
            Padding(
              padding: EdgeInsetsDirectional.symmetric(
                horizontal: pageMargin(context),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final genre in choices.genres)
                    ExploreChip(
                      key: ValueKey(('genre', genreKey(genre.name))),
                      icon: Icons.local_movies_outlined,
                      label: strings.exploreChoice(
                        genre.name,
                        strings.exploreTitleCount(genre.count),
                      ),
                      onTap: () => unawaited(
                        context.push<void>(exploreGenreLocation(genre.name)),
                      ),
                    ),
                  for (final length in choices.lengths)
                    ExploreChip(
                      key: ValueKey(('length', length.length)),
                      icon: Icons.schedule,
                      label: strings.exploreChoice(
                        exploreLengthLabel(strings, length.length),
                        strings.exploreMovieCount(length.count),
                      ),
                      onTap: () => unawaited(
                        context.push<void>(
                          exploreLengthLocation(length.length.name),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ExploreChip extends StatelessWidget {
  const ExploreChip({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final IconData icon;

  final String label;

  final VoidCallback onTap;

  static const target = 48.0;

  @override
  Widget build(BuildContext context) {
    final cinema = CinemaColors.of(context);
    final iconSize = MediaQuery.textScalerOf(context).scale(18);
    return Semantics(
      button: true,
      container: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: target, minHeight: target),
        child: Material(
          color: cinema.raised,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(target / 2),
            side: BorderSide(color: cinema.textDim),
          ),
          child: InkWell(
            customBorder: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(target / 2),
            ),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: iconSize, color: cinema.textMuted),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: cinema.text),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
