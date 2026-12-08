import 'package:flutter/foundation.dart';

import '../models/item_state.dart';
import '../models/server_option.dart';
import '../models/server_option_kind.dart';
import '../module/capabilities/library_ordering.dart';
import 'instance_option_id.dart';

final class LibraryFilters {
  const LibraryFilters({
    this.text = '',
    this.states = const {},
    this.monitored,
    this.qualityProfiles = const {},
    this.tags = const {},
    this.quick,
    this.facets = const {},
  });

  final String text;

  final Set<ItemState> states;

  final bool? monitored;

  final Set<InstanceOptionId> qualityProfiles;

  final Set<InstanceOptionId> tags;

  final String? quick;

  final Map<String, Set<String>> facets;

  LibraryFilters withFacet(String field, Set<String> values) {
    final next = {
      for (final entry in facets.entries)
        if (entry.key != field) entry.key: entry.value,
      if (values.isNotEmpty) field: values,
    };
    return copyWith(facets: next);
  }

  LibraryFilters withoutFacet(String field) => withFacet(field, const {});

  LibraryFilters copyWith({
    String? text,
    Set<ItemState>? states,
    Set<InstanceOptionId>? qualityProfiles,
    Set<InstanceOptionId>? tags,
    Map<String, Set<String>>? facets,
  }) => LibraryFilters(
    text: text ?? this.text,
    states: states ?? this.states,
    monitored: monitored,
    qualityProfiles: qualityProfiles ?? this.qualityProfiles,
    tags: tags ?? this.tags,
    quick: quick,
    facets: facets ?? this.facets,
  );

  LibraryFilters withoutQuick() => LibraryFilters(
    text: text,
    states: states,
    monitored: monitored,
    qualityProfiles: qualityProfiles,
    tags: tags,
    facets: facets,
  );

  LibraryFilters mapInstances(String? Function(String instanceId) replace) {
    Set<InstanceOptionId> mapped(Set<InstanceOptionId> ids) => {
      for (final id in ids)
        if (replace(id.instanceId) case final instanceId?)
          InstanceOptionId(instanceId, id.optionId),
    };

    String? mappedValue(String field, String value) {
      final instanceId = facetInstance(field, value);
      if (instanceId == null) return value;
      final next = replace(instanceId);
      if (next == null) return null;
      final id = InstanceOptionId.ofFacetValue(value)!;
      return InstanceOptionId(next, id.optionId).facetValue;
    }

    return LibraryFilters(
      text: text,
      states: states,
      monitored: monitored,
      qualityProfiles: mapped(qualityProfiles),
      tags: mapped(tags),
      quick: quick,
      facets: {
        for (final MapEntry(key: field, value: values) in facets.entries)
          if ({for (final value in values) ?mappedValue(field, value)}
              case final kept when kept.isNotEmpty)
            field: kept,
      },
    );
  }

  LibraryFilters withoutUnresolved(Map<String, List<ServerOption>> options) {
    Set<InstanceOptionId> resolved(
      Set<InstanceOptionId> ids,
      ServerOptionKind kind,
    ) => {
      for (final id in ids)
        if (options[id.instanceId]?.any(
              (option) => option.kind == kind && option.id == id.optionId,
            ) ??
            true)
          id,
    };

    return LibraryFilters(
      text: text,
      states: states,
      monitored: monitored,
      qualityProfiles: resolved(
        qualityProfiles,
        ServerOptionKind.qualityProfile,
      ),
      tags: resolved(tags, ServerOptionKind.tag),
      quick: quick,
      facets: facets,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LibraryFilters &&
      other.text == text &&
      setEquals(other.states, states) &&
      other.monitored == monitored &&
      setEquals(other.qualityProfiles, qualityProfiles) &&
      setEquals(other.tags, tags) &&
      other.quick == quick &&
      _sameFacets(other.facets, facets);

  static bool _sameFacets(
    Map<String, Set<String>> a,
    Map<String, Set<String>> b,
  ) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final other = b[entry.key];
      if (other == null || !setEquals(other, entry.value)) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    text,
    Object.hashAllUnordered(states),
    monitored,
    Object.hashAllUnordered(qualityProfiles),
    Object.hashAllUnordered(tags),
    quick,
    Object.hashAllUnordered([
      for (final entry in facets.entries)
        Object.hash(entry.key, Object.hashAllUnordered(entry.value)),
    ]),
  );
}
