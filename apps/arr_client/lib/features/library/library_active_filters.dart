library;

import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'library_facets.dart';
import 'library_query.dart';
import 'library_state.dart';
import 'state_appearance.dart';

final class ActiveFilter {
  const ActiveFilter({
    required this.key,
    required this.label,
    required this.icon,
    required this.remove,
  });

  final String key;

  final String label;

  final IconData? icon;

  final LibraryFilters Function(LibraryFilters filters) remove;
}

List<ActiveFilter> activeFilters(LibraryState state, AppLocalizations strings) {
  final filters = state.view?.filters;
  if (filters == null) return const [];
  final shownIds = {for (final source in state.shown) source.id};
  final present = <String, Set<String>>{
    for (final field in filters.facets.keys)
      field: facetCounts(state.all, field).keys.toSet(),
  };
  String instanceSuffix(String instanceId) {
    if (state.shown.length < 2) return '';
    final name = state.source(instanceId)?.name;
    return name == null ? '' : ' ($name)';
  }

  String facetLabel(String field, String value) {
    final name = facetValueLabel(strings, field, value, sources: state.sources);
    final label = strings.libraryActiveFilter(
      facetTitle(strings, field),
      present[field]!.contains(value)
          ? name
          : strings.libraryFacetUnavailable(name),
    );
    final instanceId = facetInstance(field, value);
    return instanceId == null ? label : '$label${instanceSuffix(instanceId)}';
  }

  String named({
    required InstanceOptionId id,
    required ServerOptionKind kind,
    required String Function(String id) unknown,
  }) {
    final options = state.source(id.instanceId)?.options ?? const [];
    final found = options
        .where((option) => option.kind == kind && option.id == id.optionId)
        .firstOrNull;
    return found?.label ?? unknown('${id.optionId}');
  }

  return [
    for (final itemState in ItemState.values)
      if (filters.states.contains(itemState))
        ActiveFilter(
          key: 'state:${itemState.name}',
          label: strings.libraryActiveFilter(
            strings.libraryFilterState,
            itemState.label(strings),
          ),
          icon: itemState.icon,
          remove: (current) =>
              current.copyWith(states: current.states.difference({itemState})),
        ),
    for (final field in filters.facets.keys.toList()..sort())
      for (final value in sortedFacetValues(
        strings,
        field,
        shownFacetValues(state, field),
        sources: state.sources,
      ))
        ActiveFilter(
          key: 'facet:$field:$value',
          label: facetLabel(field, value),
          icon: facetValueIcon(field, value),
          remove: (current) => current.withFacet(
            field,
            toggledFacet(
              field,
              current.facets[field] ?? const {},
              value,
              on: false,
              known: knownFacetValues(state, field),
            ),
          ),
        ),
    for (final id in filters.qualityProfiles)
      if (shownIds.contains(id.instanceId))
        ActiveFilter(
          key: 'profile:${id.instanceId}:${id.optionId}',
          label:
              '${strings.libraryActiveFilter(strings.libraryFilterQuality, named(id: id, kind: ServerOptionKind.qualityProfile, unknown: strings.libraryFilterUnknownProfile))}'
              '${instanceSuffix(id.instanceId)}',
          icon: null,
          remove: (current) => current.copyWith(
            qualityProfiles: current.qualityProfiles.difference({id}),
          ),
        ),
    for (final id in filters.tags)
      if (shownIds.contains(id.instanceId))
        ActiveFilter(
          key: 'tag:${id.instanceId}:${id.optionId}',
          label:
              '${strings.libraryActiveFilter(strings.libraryFilterTags, named(id: id, kind: ServerOptionKind.tag, unknown: strings.libraryFilterUnknownTag))}'
              '${instanceSuffix(id.instanceId)}',
          icon: Icons.sell_outlined,
          remove: (current) =>
              current.copyWith(tags: current.tags.difference({id})),
        ),
  ];
}

class ActiveFilterRow extends StatelessWidget {
  const ActiveFilterRow({
    required this.filters,
    required this.onRemove,
    super.key,
  });

  final List<ActiveFilter> filters;

  final ValueChanged<ActiveFilter> onRemove;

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
      label: strings.libraryActiveFilters,
      child: SizedBox(
        height: height,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: margin),
          child: Row(
            children: [
              for (final (index, filter) in filters.indexed) ...[
                if (index > 0) const SizedBox(width: 8),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(
                      child: InputChip(
                        key: ValueKey(filter.key),
                        avatar: filter.icon == null
                            ? null
                            : ExcludeSemantics(child: Icon(filter.icon)),
                        label: Text(filter.label),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        deleteButtonTooltipMessage: strings.libraryRemoveFilter(
                          filter.label,
                        ),
                        onDeleted: () => onRemove(filter),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
