library;

import 'package:core/core.dart';

import 'library_entry.dart';

enum LibrarySortField {
  title,
  monitoredStatus,
  network,
  qualityProfile,
  nextAiring,
  previousAiring,
  added,
  seasons,
  episodeProgress,
  episodeCount,
  latestSeason,
  path,
  size,
  rating,
  tags,
  year,
  runtime,
  inCinemas,
  digitalRelease,
  physicalRelease,
  metadataProfile,
  lastAlbum,
  nextAlbum,
  albums,
  tracks,
  trackProgress,
  lastName,
  nextBook,
  lastBook,
  books,
  bookProgress,
  author,
  releaseDate;

  static const common = [title, added, year, size];

  static LibrarySortField of(String name) => values.asNameMap()[name] ?? title;

  static LibrarySortField resolve(String name, List<LibrarySortField> offered) {
    final field = of(name);
    if (offered.contains(field)) return field;
    return offered.contains(title) ? title : offered.firstOrNull ?? title;
  }

  static List<LibrarySortField> offered(LibraryOrdering? ordering) {
    if (ordering == null) return common;
    final byName = values.asNameMap();
    return [for (final name in ordering.sortFields) ?byName[name]];
  }

  bool get ascendingFirst => const {
    title,
    network,
    qualityProfile,
    metadataProfile,
    nextAiring,
    nextAlbum,
    path,
    tags,
    lastName,
    nextBook,
    author,
  }.contains(this);
}

LibraryNames namesOf(List<ServerOption>? options) => LibraryNames(
  profiles: {
    for (final option in options ?? const <ServerOption>[])
      if (option.kind == ServerOptionKind.qualityProfile)
        option.id: option.label,
  },
  tags: {
    for (final option in options ?? const <ServerOption>[])
      if (option.kind == ServerOptionKind.tag) option.id: option.label,
  },
  metadataProfiles: {
    for (final option in options ?? const <ServerOption>[])
      if (option.kind == ServerOptionKind.metadataProfile)
        option.id: option.label,
  },
);

LibraryFact? factOf(
  LibraryEntry entry,
  LibrarySortField field,
  LibraryNames names,
) {
  final item = entry.item;
  return switch (field) {
    LibrarySortField.title => null,
    LibrarySortField.added => switch (item.addedAt) {
      final added? => DateFact(added),
      null => null,
    },
    LibrarySortField.year => switch (item.year) {
      final year? => CountFact(year),
      null => null,
    },
    LibrarySortField.size => BytesFact(item.sizeOnDisk),
    _ => entry.ordering?.fact(field.name, item, names),
  };
}

List<LibraryEntry> sortEntries(
  List<LibraryEntry> entries,
  LibrarySort sort, {
  LibraryNames Function(String instanceId)? names,
  List<LibrarySortField>? offered,
}) {
  final field = offered == null
      ? LibrarySortField.of(sort.field)
      : LibrarySortField.resolve(sort.field, offered);
  final sign = sort.ascending ? 1 : -1;
  final facts = field == LibrarySortField.title
      ? const <LibraryFact?>[]
      : [
          for (final entry in entries)
            factOf(
              entry,
              field,
              names?.call(entry.instanceId) ?? const LibraryNames(),
            ),
        ];
  int values(int a, int b) {
    if (field == LibrarySortField.title) {
      return sign * entries[a].sortKey.compareTo(entries[b].sortKey);
    }
    final left = facts[a]?.key;
    final right = facts[b]?.key;
    if (left == null || right == null) {
      if (left == right) return 0;
      return left == null ? 1 : -1;
    }
    return sign * Comparable.compare(left, right);
  }

  final order = List<int>.generate(entries.length, (index) => index)
    ..sort((a, b) {
      var result = values(a, b);
      if (result == 0) {
        result = entries[a].sortKey.compareTo(entries[b].sortKey);
      }
      return result != 0 ? result : a.compareTo(b);
    });
  return [for (final index in order) entries[index]];
}

const quickAll = 'all';
const quickMonitored = 'monitored';
const quickUnmonitored = 'unmonitored';

List<String> quickChoices(LibraryOrdering ordering) => [
  quickAll,
  quickMonitored,
  quickUnmonitored,
  ...ordering.quickFilters,
];

String quickSelected(LibraryFilters filters) =>
    filters.quick ??
    switch (filters.monitored) {
      true => quickMonitored,
      false => quickUnmonitored,
      null => quickAll,
    };

LibraryFilters quickApplied(LibraryFilters filters, String choice) {
  final generic = {quickAll, quickMonitored, quickUnmonitored};
  return LibraryFilters(
    text: filters.text,
    states: filters.states,
    monitored: switch (choice) {
      quickMonitored => true,
      quickUnmonitored => false,
      _ => null,
    },
    qualityProfiles: filters.qualityProfiles,
    tags: filters.tags,
    quick: generic.contains(choice) ? null : choice,
    facets: filters.facets,
  );
}

Map<String, int> facetCounts(List<LibraryEntry> entries, String field) {
  final counts = <String, int>{};
  for (final entry in entries) {
    final values = entry.ordering?.facet(field, entry.item) ?? const {};
    for (final value in values) {
      counts[value] = (counts[value] ?? 0) + 1;
    }
  }
  return counts;
}

Set<String> expandedFacet(String field, Set<String> chosen, Set<String> known) {
  final expanded = <String>{};
  for (final wanted in chosen) {
    final found = known.where(
      (value) => facetValueCovers(field, wanted, value),
    );
    found.isEmpty ? expanded.add(wanted) : expanded.addAll(found);
  }
  return expanded;
}

Set<String> toggledFacet(
  String field,
  Set<String> chosen,
  String value, {
  required bool on,
  required Set<String> known,
}) {
  if (on) return {...chosen, value};
  return {
    for (final wanted in chosen)
      if (!facetValueCovers(field, wanted, value))
        wanted
      else
        ...known.where(
          (other) => other != value && facetValueCovers(field, wanted, other),
        ),
  };
}

Map<String, Set<String>> effectiveFacets(
  List<LibraryEntry> entries,
  Map<String, Set<String>> chosen,
) {
  final effective = <String, Set<String>>{};
  for (final MapEntry(key: field, value: values) in chosen.entries) {
    if (values.isEmpty) continue;
    final present = facetCounts(entries, field).keys.toSet();
    final kept = expandedFacet(field, values, present).intersection(present);
    if (kept.isNotEmpty) effective[field] = kept;
  }
  return effective;
}

List<LibraryEntry> filterEntries(
  List<LibraryEntry> entries,
  LibraryFilters filters,
  Set<String> shownInstances,
) {
  final text = filters.text.trim().toLowerCase();
  Set<InstanceOptionId> shown(Set<InstanceOptionId> ids) => {
    for (final id in ids)
      if (shownInstances.contains(id.instanceId)) id,
  };
  final profiles = shown(filters.qualityProfiles);
  final tags = shown(filters.tags);
  final states = filters.states;
  final monitored = filters.monitored;
  final quick = filters.quick;
  final facets = effectiveFacets(entries, filters.facets);
  if (text.isEmpty &&
      facets.isEmpty &&
      states.isEmpty &&
      monitored == null &&
      quick == null &&
      profiles.isEmpty &&
      tags.isEmpty) {
    return entries;
  }
  bool passes(LibraryEntry entry) {
    final item = entry.item;
    if (text.isNotEmpty && !entry.matchesText(text)) return false;
    if (states.isNotEmpty && !states.contains(item.state)) return false;
    if (monitored != null && item.monitored != monitored) return false;
    if (quick != null && !(entry.ordering?.matches(quick, item) ?? true)) {
      return false;
    }
    for (final MapEntry(key: field, value: wanted) in facets.entries) {
      final ordering = entry.ordering;
      if (ordering == null) continue;
      if (!ordering.facet(field, item).any(wanted.contains)) return false;
    }
    if (profiles.isNotEmpty) {
      final profile = item.qualityProfileId;
      if (profile == null ||
          !profiles.contains(InstanceOptionId(entry.instanceId, profile))) {
        return false;
      }
    }
    return tags.isEmpty ||
        item.tagIds.any(
          (tag) => tags.contains(InstanceOptionId(entry.instanceId, tag)),
        );
  }

  return [
    for (final entry in entries)
      if (passes(entry)) entry,
  ];
}
