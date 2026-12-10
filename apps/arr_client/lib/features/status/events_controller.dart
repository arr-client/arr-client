library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'status_logic.dart';

enum EventFilter {
  warn(ServerLogLevel.warn),
  error(ServerLogLevel.error),
  all(null);

  const EventFilter(this.atLeast);

  final ServerLogLevel? atLeast;
}

final eventsProvider = NotifierProvider.autoDispose
    .family<EventsController, EventsState, String>(EventsController.new);

final class EventsState {
  const EventsState({
    this.filter = EventFilter.warn,
    this.entries,
    this.total = 0,
    this.page = 0,
    this.refreshing = true,
    this.loadingMore = false,
    this.failure,
    this.moreFailure,
    this.fetchedAt,
    this.limit,
    this.truncated = false,
  });

  final EventFilter filter;

  final List<ServerLogEntry>? entries;

  final int total;

  final int page;

  final bool refreshing;

  final bool loadingMore;

  final ServiceFailure? failure;

  final ServiceFailure? moreFailure;

  final DateTime? fetchedAt;

  final int? limit;

  final bool truncated;

  int get cutAt => limit ?? eventCap;

  bool get capped => (entries?.length ?? 0) >= cutAt;

  bool get cutOff => capped || (truncated && !hasMore);

  bool get hasMore {
    final shown = entries?.length ?? 0;
    return shown > 0 && shown < total && !capped;
  }

  EventsState _with({
    EventFilter? filter,
    bool? refreshing,
    bool? loadingMore,
    ServiceFailure? failure,
    ServiceFailure? moreFailure,
  }) => EventsState(
    filter: filter ?? this.filter,
    entries: entries,
    total: total,
    page: page,
    fetchedAt: fetchedAt,
    limit: limit,
    truncated: truncated,
    refreshing: refreshing ?? false,
    loadingMore: loadingMore ?? false,
    failure: failure,
    moreFailure: moreFailure,
  );
}

final class EventsController extends Notifier<EventsState> {
  EventsController(this.instanceId);

  final String instanceId;

  var _generation = 0;

  @override
  EventsState build() {
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(refresh());
    });
    return const EventsState();
  }

  Future<void> choose(EventFilter filter) {
    if (filter == state.filter) return Future.value();
    state = EventsState(filter: filter);
    return refresh(reload: false);
  }

  Future<void> refresh({bool reload = true}) async {
    final generation = ++_generation;
    final filter = state.filter;
    state = state._with(refreshing: true, failure: state.failure);
    final result = await _read(filter, 1, reload: reload);
    if (result == null || generation != _generation) return;
    state = switch (result) {
      Ok(:final value) => EventsState(
        filter: filter,
        entries: _distinct(value.entries),
        total: value.total,
        page: 1,
        refreshing: false,
        fetchedAt: DateTime.now(),
        limit: value.limit,
        truncated: value.truncated,
      ),
      Err(:final error) => state._with(failure: error),
    };
  }

  Future<void> loadMore() async {
    final entries = state.entries;
    if (entries == null ||
        !state.hasMore ||
        state.refreshing ||
        state.loadingMore ||
        state.failure != null) {
      return;
    }
    final generation = _generation;
    final filter = state.filter;
    final page = state.page + 1;
    state = state._with(loadingMore: true);
    final result = await _read(filter, page);
    if (result == null || generation != _generation) return;
    state = switch (result) {
      Ok(:final value) => EventsState(
        filter: filter,
        entries: _distinct([...entries, ...value.entries]),
        total: value.total,
        page: value.entries.isEmpty ? state.page : page,
        refreshing: false,
        fetchedAt: state.fetchedAt,
        limit: value.limit ?? state.limit,
        truncated: value.truncated,
      ),
      Err(:final error) => state._with(moreFailure: error),
    };
  }

  Future<Result<ServerLogPage, ServiceFailure>?> _read(
    EventFilter filter,
    int page, {
    bool reload = false,
  }) async {
    final active = ref.read(scopeProvider)?.instance(instanceId);
    final provider = active?.capability(CapabilityKind.health);
    if (active == null || provider is! SystemReports) return null;
    final Object memory = provider;
    if (reload && memory is EventsMemory) memory.forgetEvents();
    final log = ref.read(appServicesProvider).log;
    Result<ServerLogPage, ServiceFailure> result;
    if (active.instance.authFailed) {
      result = Err(active.instance.authFailure);
    } else {
      try {
        result = await provider.events(
          atLeast: filter.atLeast,
          page: page,
          pageSize: eventPageSize,
        );
      } catch (error) {
        log.log(LogLevel.error, 'An events read failed (${error.runtimeType})');
        result = const Err(MalformedResponse());
      }
    }
    return ref.mounted ? result : null;
  }

  static List<ServerLogEntry> _distinct(List<ServerLogEntry> entries) =>
      List.unmodifiable({for (final entry in entries) entry.id: entry}.values);
}
