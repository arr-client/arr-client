import 'package:flutter/foundation.dart';

import '../models/item_state.dart';
import '../models/server_option.dart';
import '../models/server_option_kind.dart';
import 'instance_option_id.dart';

final class LibraryFilters {
  const LibraryFilters({
    this.text = '',
    this.states = const {},
    this.monitored,
    this.qualityProfiles = const {},
    this.tags = const {},
    this.quick,
  });

  final String text;

  final Set<ItemState> states;

  final bool? monitored;

  final Set<InstanceOptionId> qualityProfiles;

  final Set<InstanceOptionId> tags;

  final String? quick;

  LibraryFilters withoutQuick() => LibraryFilters(
    text: text,
    states: states,
    monitored: monitored,
    qualityProfiles: qualityProfiles,
    tags: tags,
  );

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
      other.quick == quick;

  @override
  int get hashCode => Object.hash(
    text,
    Object.hashAllUnordered(states),
    monitored,
    Object.hashAllUnordered(qualityProfiles),
    Object.hashAllUnordered(tags),
    quick,
  );
}
