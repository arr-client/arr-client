import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'search_facts.dart';
import 'search_held.dart';
import 'search_hit.dart';
import 'search_poster.dart';

class SearchTile extends StatelessWidget {
  const SearchTile({
    required this.hit,
    required this.libraries,
    required this.margin,
    required this.onTap,
    this.requests = const [],
    super.key,
  });

  final SearchHit hit;

  final List<HeldLine> libraries;

  final double margin;

  final VoidCallback? onTap;

  final List<Widget> requests;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final details = [?hit.parentTitle, ...factDetails(hit.facts, hit.year)];
    final result = MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: margin, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SearchPoster(hit: hit),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hit.title,
                        style: theme.textTheme.titleMedium,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (details.isNotEmpty)
                        Text(details.join(', '), style: quiet),
                      if (!hit.facts.isEmpty) FactLines(facts: hit.facts),
                      if (hit.overview case final overview?)
                        Text(
                          overview,
                          style: quiet,
                          maxLines: libraries.isEmpty ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      for (final line in libraries) _HeldRow(line: line),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        result,
        if (requests.isNotEmpty)
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: margin + searchPosterSize.width + 16,
              end: margin,
              bottom: 8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: requests,
            ),
          ),
      ],
    );
  }
}

class _HeldRow extends StatelessWidget {
  const _HeldRow({required this.line});

  final HeldLine line;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final held = line.held;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.check_circle_outline,
                size: MediaQuery.textScalerOf(context).scale(16),
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  strings.searchInLibrary(line.name),
                  style: theme.textTheme.labelLarge,
                ),
              ),
            ],
          ),
          switch (held) {
            HeldRead(:final state) => ItemStateLine(state),
            HeldUnread() => Text(
              strings.searchStateNotRead,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            HeldLoading() => const SizedBox.shrink(),
          },
          if (held case HeldRead(:final files?, :final episodes?))
            Text(
              strings.searchHeldEpisodes(files, episodes),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
