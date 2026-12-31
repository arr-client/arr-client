library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../discover/hidden_titles_data.dart';

const hiddenPosterWidth = 56.0;

class SuggestionsSettingsScreen extends ConsumerWidget {
  const SuggestionsSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final titles = ref.watch(hiddenTitlesProvider).titles;
    final scope = ref.watch(scopeProvider);
    return Scaffold(
      appBar: AppBar(title: Text(strings.suggestionsSettingsTitle)),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final margin = screenMargin(constraints.maxWidth);
          return ListView(
            padding: EdgeInsets.fromLTRB(margin, 8, margin, 24),
            children: [
              Text(
                strings.suggestionsSettingsIntro,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: titles.isEmpty
                    ? Text(
                        strings.suggestionsNoneHidden,
                        style: theme.textTheme.bodyLarge,
                      )
                    : SectionHeading(
                        strings.suggestionsHiddenCount(titles.length),
                        maxLines: 6,
                      ),
              ),
              const SizedBox(height: 8),
              for (final hidden in titles)
                HiddenTitleRow(
                  key: ValueKey(('hidden', hidden.mediaType, hidden.tmdbId)),
                  hidden: hidden,
                  artwork: scope?.instance(hidden.serviceId)?.context.artwork,
                ),
            ],
          );
        },
      ),
    );
  }
}

class HiddenTitleRow extends ConsumerWidget {
  const HiddenTitleRow({
    required this.hidden,
    required this.artwork,
    super.key,
  });

  final HiddenTitle hidden;

  final ArtworkLoader? artwork;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final movie = hidden.mediaType == DiscoveryMediaType.movie;
    final year = hidden.year;
    void show() => unawaited(
      ref
          .read(hiddenTitlesProvider.notifier)
          .show(hidden.mediaType, hidden.tmdbId),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: SizedBox(
              width: hiddenPosterWidth,
              height: hiddenPosterWidth * 1.5,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: ArtworkPoster(
                  kind: movie ? MediaKind.movie : MediaKind.series,
                  images: [?hidden.image],
                  artwork: artwork,
                  width: hiddenPosterWidth,
                  title: hidden.title,
                  typographic: true,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hidden.title, style: theme.textTheme.titleMedium),
                Text(
                  year == null
                      ? (movie
                            ? strings.discoverKindMovie
                            : strings.discoverKindSeries)
                      : strings.discoverReason(
                          movie
                              ? strings.discoverKindMovie
                              : strings.discoverKindSeries,
                          year.toString(),
                        ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Semantics(
                  label: strings.suggestionsShowAgainSpoken(hidden.title),
                  button: true,
                  excludeSemantics: true,
                  onTap: show,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    onPressed: show,
                    icon: const Icon(Icons.visibility_outlined),
                    label: Text(strings.suggestionsShowAgain),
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
