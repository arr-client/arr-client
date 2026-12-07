library;

import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'discover_data.dart';

class DiscoverFacetBar extends ConsumerWidget {
  const DiscoverFacetBar({
    required this.source,
    required this.mediaType,
    required this.selected,
    required this.onPick,
    super.key,
  });

  final DiscoverySource source;
  final DiscoveryMediaType mediaType;
  final DiscoveryFacet? selected;
  final ValueChanged<DiscoveryFacet> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final movies = mediaType == DiscoveryMediaType.movie;
    final margin = ListTileTheme.of(context).contentPadding ?? EdgeInsets.zero;
    final answer = ref.watch(discoverFacetsProvider(source));
    final Widget content;
    switch (answer) {
      case AsyncData(value: Ok(:final value)):
        content = _Strip(
          label: movies
              ? strings.discoverFacetsLabelMovies
              : strings.discoverFacetsLabel,
          facets: value,
          selected: selected,
          onPick: onPick,
        );
      case AsyncData(value: Err()) || AsyncError():
        content = Padding(
          padding: margin.add(const EdgeInsets.symmetric(vertical: 4)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(strings.discoverFacetsFailed),
              ),
              TextButton(
                onPressed: () => ref.invalidate(discoverFacetsProvider(source)),
                child: Text(UiLocalizations.of(context).retry),
              ),
            ],
          ),
        );
      case _:
        content = Padding(
          padding: margin.add(const EdgeInsets.symmetric(vertical: 8)),
          child: LinearProgressIndicator(
            semanticsLabel: UiLocalizations.of(context).loading,
          ),
        );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: margin.add(const EdgeInsets.only(top: 16, bottom: 4)),
          child: Semantics(
            header: true,
            child: Text(
              strings.discoverBrowse,
              style: theme.textTheme.titleMedium,
            ),
          ),
        ),
        Padding(
          padding: margin.add(const EdgeInsets.only(bottom: 4)),
          child: Text(
            movies
                ? strings.discoverBrowseNoteMovies
                : strings.discoverBrowseNote,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        content,
      ],
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip({
    required this.label,
    required this.facets,
    required this.selected,
    required this.onPick,
  });

  final String label;
  final List<DiscoveryFacet> facets;
  final DiscoveryFacet? selected;
  final ValueChanged<DiscoveryFacet> onPick;

  @override
  Widget build(BuildContext context) {
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    final height = math.max(
      48.0,
      MediaQuery.textScalerOf(context).scale(14) * 1.5 + 24,
    );
    return Semantics(
      container: true,
      label: label,
      child: SizedBox(
        height: height,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: margin),
          child: Row(
            children: [
              for (final (index, facet) in facets.indexed) ...[
                if (index > 0) const SizedBox(width: 8),
                _FacetChip(
                  facet: facet,
                  selected: facet == selected,
                  onTap: () => onPick(facet),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FacetChip extends StatelessWidget {
  const _FacetChip({
    required this.facet,
    required this.selected,
    required this.onTap,
  });

  final DiscoveryFacet facet;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = switch (facet.kind) {
      DiscoveryFacetKind.genre => Icons.theater_comedy_outlined,
      DiscoveryFacetKind.network => Icons.live_tv,
      DiscoveryFacetKind.studio => Icons.movie_creation_outlined,
    };
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          child: ChoiceChip(
            avatar: selected ? null : Icon(icon),
            label: Text(facet.name),
            selected: selected,
            showCheckmark: true,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (_) => onTap(),
          ),
        ),
      ),
    );
  }
}
