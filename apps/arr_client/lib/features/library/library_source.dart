import 'package:core/core.dart';

import 'library_entry.dart';

final class LibrarySource {
  const LibrarySource({
    required this.active,
    this.entries,
    this.fetchedAt,
    this.isLoading = false,
    this.failure,
    this.options,
    this.optionsFailed = false,
    this.ordering,
  });

  final ActiveInstance active;

  final List<LibraryEntry>? entries;

  final DateTime? fetchedAt;

  final bool isLoading;

  final ServiceFailure? failure;

  final List<ServerOption>? options;

  final bool optionsFailed;

  final LibraryOrdering? ordering;

  String get id => active.instance.id;

  String get name => active.instance.name;

  LibrarySource copyWith({
    ActiveInstance? active,
    List<LibraryEntry>? entries,
    DateTime? Function()? fetchedAt,
    bool? isLoading,
    ServiceFailure? Function()? failure,
    List<ServerOption>? options,
    bool? optionsFailed,
  }) => LibrarySource(
    active: active ?? this.active,
    entries: entries ?? this.entries,
    fetchedAt: fetchedAt == null ? this.fetchedAt : fetchedAt(),
    isLoading: isLoading ?? this.isLoading,
    failure: failure == null ? this.failure : failure(),
    options: options ?? this.options,
    optionsFailed: optionsFailed ?? this.optionsFailed,
    ordering: ordering,
  );
}
