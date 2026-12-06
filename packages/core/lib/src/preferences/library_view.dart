import 'instance_option_id.dart';
import 'library_filters.dart';
import 'library_layout.dart';
import 'library_sort.dart';

final class LibraryView {
  const LibraryView({
    this.layout = LibraryLayout.grid,
    this.sort = const LibrarySort(),
    this.filters = const LibraryFilters(),
    this.instanceScope,
  });

  final LibraryLayout layout;

  final LibrarySort sort;

  final LibraryFilters filters;

  final String? instanceScope;

  LibraryView mapInstances(String? Function(String instanceId) replace) {
    Set<InstanceOptionId> mapped(Set<InstanceOptionId> ids) => {
      for (final id in ids)
        if (replace(id.instanceId) case final instanceId?)
          InstanceOptionId(instanceId, id.optionId),
    };

    final scope = instanceScope;
    return LibraryView(
      layout: layout,
      sort: sort,
      filters: LibraryFilters(
        text: filters.text,
        states: filters.states,
        monitored: filters.monitored,
        qualityProfiles: mapped(filters.qualityProfiles),
        tags: mapped(filters.tags),
        quick: filters.quick,
        facets: filters.facets,
      ),
      instanceScope: scope == null ? null : replace(scope),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LibraryView &&
      other.layout == layout &&
      other.sort == sort &&
      other.filters == filters &&
      other.instanceScope == instanceScope;

  @override
  int get hashCode => Object.hash(layout, sort, filters, instanceScope);
}
