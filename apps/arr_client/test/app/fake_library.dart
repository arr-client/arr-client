library;

import 'dart:async';

import 'package:core/core.dart';

class FakeLibrary implements LibraryProvider {
  FakeLibrary({
    this.itemKind = MediaKind.movie,
    this.items = const [],
    this.cached,
    this.serverOptions = const [],
  });

  @override
  final MediaKind itemKind;

  List<LibraryItem> items;

  Cached<List<LibraryItem>>? cached;

  List<ServerOption> serverOptions;

  Cached<List<ServerOption>>? savedOptions;

  ServiceFailure? failure;

  ServiceFailure? optionsFailure;

  ServiceFailure? cachedFailure;

  Completer<void>? gate;

  ModuleRoute Function(ItemRef ref)? route;

  var listed = 0;

  @override
  ServiceResult<List<LibraryItem>> list() async {
    listed++;
    await gate?.future;
    final failure = this.failure;
    return failure == null ? Ok(items) : Err(failure);
  }

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedList() async {
    final failure = cachedFailure;
    return failure == null ? Ok(cached) : Err(failure);
  }

  @override
  ServiceResult<Cached<LibraryItem>?> cachedItem(ItemRef ref) async => Ok(
    [
      for (final item in items)
        if (item.ref == ref) Cached(item, fetchedAt: DateTime.now()),
    ].firstOrNull,
  );

  @override
  ServiceResult<List<ServerOption>> options() async {
    final failure = optionsFailure;
    return failure == null ? Ok(serverOptions) : Err(failure);
  }

  @override
  ServiceResult<Cached<List<ServerOption>>?> cachedOptions() async =>
      Ok(savedOptions);

  @override
  ModuleRoute detailRoute(ItemRef ref) =>
      route?.call(ref) ?? (throw UnimplementedError());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
