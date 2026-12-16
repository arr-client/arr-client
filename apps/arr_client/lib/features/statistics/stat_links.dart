library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation/destinations.dart';
import '../../app/navigation/locations.dart';
import '../library/library_request.dart';
import '../search/add/open_item.dart';

final class StatLinks {
  const StatLinks({
    required this.kind,
    required this.instanceId,
    required this.openLibrary,
    this.openWanted,
    this.openItem,
    this.facets = const {},
    this.quickFilters = const {},
  });

  factory StatLinks.of({
    required BuildContext context,
    required WidgetRef ref,
    required ActiveInstance active,
    required MediaKind kind,
  }) {
    final provider = active.capability(CapabilityKind.library);
    final ordering = provider is LibraryOrdering ? provider : null;
    return StatLinks(
      kind: kind,
      instanceId: active.instance.id,
      facets: {...?ordering?.facetFields},
      quickFilters: {...?ordering?.quickFilters},
      openLibrary: (filters) {
        ref
            .read(libraryRequestProvider.notifier)
            .open(kind: kind, instanceId: active.instance.id, filters: filters);
        context.go(destinationLocation(AppDestination.library));
      },
      openItem: (ref, title) {
        final location = itemLocation(active, ref, title);
        if (location != null) context.push(location);
      },
      openWanted: active.capabilities.contains(CapabilityKind.wanted)
          ? () => context.go(moreLocation(MoreEntry.wanted))
          : null,
    );
  }

  final MediaKind kind;
  final String instanceId;
  final ValueChanged<LibraryFilters> openLibrary;
  final VoidCallback? openWanted;
  final void Function(ItemRef ref, String title)? openItem;
  final Set<String> facets;
  final Set<String> quickFilters;

  VoidCallback library([LibraryFilters filters = const LibraryFilters()]) =>
      () => openLibrary(filters);

  VoidCallback? item(ItemRef ref, String title) {
    final open = openItem;
    return open == null ? null : () => open(ref, title);
  }

  VoidCallback? facet(String field, String value) => facets.contains(field)
      ? library(
          LibraryFilters(
            facets: {
              field: {value},
            },
          ),
        )
      : null;

  VoidCallback? quick(String choice) => quickFilters.contains(choice)
      ? library(LibraryFilters(quick: choice))
      : null;

  VoidCallback state(Set<ItemState> states) =>
      library(LibraryFilters(states: states));

  VoidCallback profile(int id) => library(
    LibraryFilters(qualityProfiles: {InstanceOptionId(instanceId, id)}),
  );

  VoidCallback tag(int id) =>
      library(LibraryFilters(tags: {InstanceOptionId(instanceId, id)}));
}
