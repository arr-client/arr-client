import 'package:flutter/foundation.dart';

import '../models/item_state.dart';
import 'library_filters.dart';

@immutable
final class SavedFilter {
  const SavedFilter({required this.name, required this.filters});

  final String name;

  final LibraryFilters filters;

  bool get hasCriteria =>
      filters.states.isNotEmpty ||
      filters.monitored != null ||
      filters.quick != null ||
      filters.facets.isNotEmpty;

  SavedFilter named(String value) =>
      SavedFilter(name: value, filters: appliedTo(const LibraryFilters()));

  bool isOn(LibraryFilters current) => appliedTo(current) == current;

  LibraryFilters toggledOn(LibraryFilters current) =>
      isOn(current) ? LibraryFilters(text: current.text) : appliedTo(current);

  LibraryFilters appliedTo(LibraryFilters current) => LibraryFilters(
    text: current.text,
    states: filters.states,
    monitored: filters.monitored,
    quick: filters.quick,
    facets: filters.facets,
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'states': [for (final state in filters.states) state.name],
    'monitored': filters.monitored,
    'quick': ?filters.quick,
    if (filters.facets.isNotEmpty)
      'facets': {
        for (final entry in filters.facets.entries)
          entry.key: entry.value.toList()..sort(),
      },
  };

  static SavedFilter? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final name = json['name'];
    if (name is! String || name.trim().isEmpty) return null;
    final states = ItemState.values.asNameMap();
    final facets = json['facets'];
    return SavedFilter(
      name: name,
      filters: LibraryFilters(
        states: {
          if (json['states'] case final List<Object?> names)
            for (final entry in names)
              if (entry is String && states[entry] != null) states[entry]!,
        },
        monitored: switch (json['monitored']) {
          final bool value => value,
          _ => null,
        },
        quick: switch (json['quick']) {
          final String value when value.isNotEmpty => value,
          _ => null,
        },
        facets: {
          if (facets is Map<String, Object?>)
            for (final MapEntry(:key, :value) in facets.entries)
              if ({
                    if (value is List<Object?>)
                      for (final item in value)
                        if (item is String && item.isNotEmpty) item,
                  }
                  case final values when values.isNotEmpty)
                key: values,
        },
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SavedFilter && other.name == name && other.filters == filters;

  @override
  int get hashCode => Object.hash(name, filters);
}

@immutable
final class SavedFilters {
  const SavedFilters([this.items = const []]);

  final List<SavedFilter> items;

  bool get isEmpty => items.isEmpty;

  SavedFilters saving(SavedFilter filter) {
    final key = filter.name.trim().toLowerCase();
    final replaced = items.any((item) => item.name.toLowerCase() == key);
    return SavedFilters([
      for (final item in items)
        if (item.name.toLowerCase() == key) filter else item,
      if (!replaced) filter,
    ]);
  }

  SavedFilters mapInstances(String? Function(String instanceId) replace) =>
      SavedFilters([
        for (final item in items)
          if (SavedFilter(
                name: item.name,
                filters: item.filters.mapInstances(replace),
              )
              case final mapped when mapped.hasCriteria || !item.hasCriteria)
            mapped,
      ]);

  SavedFilters removing(String name) => SavedFilters([
    for (final item in items)
      if (item.name != name) item,
  ]);

  Map<String, Object?> toJson() => {
    'filters': [for (final item in items) item.toJson()],
  };

  static SavedFilters fromJson(Map<String, Object?> json) {
    final list = json['filters'];
    if (list is! List<Object?>) return const SavedFilters();
    return SavedFilters([
      for (final entry in list) ?SavedFilter.fromJson(entry),
    ]);
  }

  @override
  bool operator ==(Object other) =>
      other is SavedFilters && listEquals(other.items, items);

  @override
  int get hashCode => Object.hashAll(items);
}
