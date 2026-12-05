import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

abstract class CachedItemController<T> extends Notifier<ViewState<T>> {
  ServiceResult<Cached<T>?> readCached();

  ServiceResult<T> fetch();

  Stream<ItemRef> get removals;

  ViewState<T>? without(ViewState<T> shown, ItemRef gone);

  DateTime _fetchedAt = DateTime.now();
  Future<void>? _loading;

  int _load = 0;

  @override
  ViewState<T> build() {
    final subscription = removals.listen((gone) {
      if (without(state, gone) case final next?) state = next;
    });
    ref.onDispose(subscription.cancel);
    unawaited(_start(_first));
    return const ViewLoading();
  }

  Future<void> refresh() => _loading ?? reload();

  Future<void> reload() => ref.mounted ? _start(_again) : Future.value();

  Future<void> _start(Future<void> Function(int load) run) {
    final load = ++_load;
    return _loading = run(load).whenComplete(() {
      if (load == _load) _loading = null;
    });
  }

  Future<void> _first(int load) async {
    final cached = await readCached();
    if (!ref.mounted || load != _load) return;
    if (cached case Ok(value: final saved?)) {
      _fetchedAt = saved.fetchedAt;
      state = ViewData(
        saved.value,
        staleness: Staleness(fetchedAt: _fetchedAt),
      );
    }
    await _fetch(load);
  }

  Future<void> _again(int load) async {
    switch (state) {
      case ViewData(:final value, staleness: Staleness()):
        state = ViewData(value, staleness: Staleness(fetchedAt: _fetchedAt));
      case ViewError():
        state = const ViewLoading();
      case ViewData() || ViewLoading():
        break;
    }
    await _fetch(load);
  }

  Future<void> _fetch(int load) async {
    final result = await fetch();
    if (!ref.mounted || load != _load) return;
    switch (result) {
      case Ok(:final value):
        _fetchedAt = DateTime.now();
        state = ViewData(value);
      case Err(error: NotFound()):
        state = const ViewError(NotFound());
      case Err(:final error):
        state = switch (state) {
          ViewData(:final value) => ViewData(
            value,
            staleness: Staleness(fetchedAt: _fetchedAt, failure: error),
          ),
          ViewLoading() || ViewError() => ViewError(error),
        };
    }
  }
}
