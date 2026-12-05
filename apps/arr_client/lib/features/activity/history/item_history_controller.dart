library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import 'server_changes.dart';

typedef ItemHistoryKey = ({ItemRef item, Object client});

final itemHistoryProvider = NotifierProvider.autoDispose
    .family<ItemHistoryController, ItemHistoryState, ItemHistoryKey>(
      ItemHistoryController.new,
    );

final class ItemHistoryState {
  const ItemHistoryState({
    this.events,
    this.fetchedAt,
    this.failure,
    this.refreshing = true,
    this.page = 0,
    this.hasMore = false,
    this.loadingMore = false,
    this.moreFailure,
  });

  final List<HistoryEvent>? events;

  final DateTime? fetchedAt;

  final ServiceFailure? failure;

  final bool refreshing;

  final int page;

  final bool hasMore;

  final bool loadingMore;

  final ServiceFailure? moreFailure;

  ItemHistoryState _reading({
    bool refreshing = false,
    bool loadingMore = false,
    ServiceFailure? failure,
    ServiceFailure? moreFailure,
  }) => ItemHistoryState(
    events: events,
    fetchedAt: fetchedAt,
    page: page,
    hasMore: hasMore,
    refreshing: refreshing,
    loadingMore: loadingMore,
    failure: failure,
    moreFailure: moreFailure,
  );
}

final class ItemHistoryController extends Notifier<ItemHistoryState> {
  ItemHistoryController(this.key);

  final ItemHistoryKey key;

  var _generation = 0;
  var _retrying = false;

  @override
  ItemHistoryState build() {
    ref.listen(
      serverChangesProvider.select((changes) => changes.answered[key.client]),
      (_, _) => unawaited(refresh()),
    );
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(refresh());
    });
    return const ItemHistoryState();
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    state = state._reading(refreshing: true, failure: state.failure);
    final result = await _read(1);
    if (result == null || generation != _generation) return;
    state = switch (result) {
      Ok(:final value) => ItemHistoryState(
        events: _newestFirst(value.items),
        fetchedAt: DateTime.now(),
        refreshing: false,
        page: 1,
        hasMore: value.hasMore,
      ),
      Err(:final error) => state._reading(failure: error),
    };
  }

  Future<void> loadMore() async {
    final events = state.events;
    if (events == null ||
        !state.hasMore ||
        state.refreshing ||
        state.loadingMore ||
        state.failure != null) {
      return;
    }
    final generation = _generation;
    final page = state.page + 1;
    state = state._reading(loadingMore: true);
    final result = await _read(page);
    if (result == null || generation != _generation) return;
    state = switch (result) {
      Ok(:final value) => ItemHistoryState(
        events: _newestFirst([...events, ...value.items]),
        fetchedAt: state.fetchedAt,
        refreshing: false,
        page: page,
        hasMore: value.hasMore,
      ),
      Err(:final error) => state._reading(moreFailure: error),
    };
  }

  Future<void> retry({bool older = false}) async {
    if (_retrying) return;
    _retrying = true;
    final failure = older ? state.moreFailure : state.failure;
    final services = ref.read(appServicesProvider);
    try {
      final active = _active();
      if (active != null &&
          (active.instance.authFailed || failure is AuthFailed)) {
        await services.profiles.retryAuth(key.item.instanceId);
        await services.registry.refresh();
      }
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'A sign-in could not be retried (${error.runtimeType})',
      );
    } finally {
      _retrying = false;
    }
    if (!ref.mounted) return;
    await (older ? loadMore() : refresh());
  }

  ActiveInstance? _active() {
    final active = ref
        .read(appServicesProvider)
        .registry
        .scope
        ?.instance(key.item.instanceId);
    return active != null && identical(active.context.http, key.client)
        ? active
        : null;
  }

  Future<Result<ResultPage<HistoryEvent>, ServiceFailure>?> _read(
    int page,
  ) async {
    final active = _active();
    final provider = active?.capability(CapabilityKind.history);
    if (active == null || provider == null) return null;
    final log = ref.read(appServicesProvider).log;
    Result<ResultPage<HistoryEvent>, ServiceFailure> result;
    if (active.instance.authFailed) {
      result = Err(active.instance.authFailure);
    } else {
      try {
        result = await provider.history(
          target: MediaTarget(key.item),
          page: page,
        );
      } catch (error) {
        log.log(LogLevel.error, 'A history read failed (${error.runtimeType})');
        result = const Err(MalformedResponse());
      }
    }
    return ref.mounted && _active() != null ? result : null;
  }

  static List<HistoryEvent> _newestFirst(List<HistoryEvent> events) =>
      List.unmodifiable(
        {for (final event in events) event.id: event}.values.toList()
          ..sort((a, b) {
            final byDate = b.date.compareTo(a.date);
            return byDate != 0 ? byDate : b.id.compareTo(a.id);
          }),
      );
}
