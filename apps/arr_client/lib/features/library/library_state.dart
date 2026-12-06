import 'package:core/core.dart';

import 'library_entry.dart';
import 'library_source.dart';

final class LibraryState {
  const LibraryState({
    this.profileId,
    this.view,
    this.sources = const [],
    this.visible = const [],
    this.all = const [],
    this.total = 0,
  });

  final String? profileId;

  final LibraryView? view;

  final List<LibrarySource> sources;

  final List<LibraryEntry> visible;

  final List<LibraryEntry> all;

  final int total;

  String? get scopeId {
    final saved = view?.instanceScope;
    return sources.any((source) => source.id == saved) ? saved : null;
  }

  List<LibrarySource> get shown {
    final scope = scopeId;
    return scope == null
        ? sources
        : [
            for (final source in sources)
              if (source.id == scope) source,
          ];
  }

  LibraryOrdering? get ordering => shown
      .map((source) => source.ordering)
      .whereType<LibraryOrdering>()
      .firstOrNull;

  LibrarySource? source(String instanceId) =>
      sources.where((source) => source.id == instanceId).firstOrNull;
}
