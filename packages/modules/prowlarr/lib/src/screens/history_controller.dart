library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../models/history_records.dart';
import 'prowlarr_source.dart';

@immutable
final class HistoryList {
  const HistoryList({
    required this.events,
    required this.hasMore,
    this.nextPage = 2,
    this.loadingMore = false,
    this.moreFailure,
  });

  final List<IndexerEvent> events;

  final bool hasMore;

  final int nextPage;

  final bool loadingMore;

  final ServiceFailure? moreFailure;

  HistoryList copyWith({bool? loadingMore, ServiceFailure? moreFailure}) =>
      HistoryList(
        events: events,
        hasMore: hasMore,
        nextPage: nextPage,
        loadingMore: loadingMore ?? this.loadingMore,
        moreFailure: moreFailure,
      );
}

typedef HistoryKey = (ProwlarrSource, IndexerHistoryFilter);

final historyProvider = NotifierProvider.autoDispose
    .family<HistoryController, ViewState<HistoryList>, HistoryKey>(
      HistoryController.new,
    );

final class HistoryController extends Notifier<ViewState<HistoryList>> {
  HistoryController(this.key);

  final HistoryKey key;

  ProwlarrSource get _source => key.$1;

  IndexerHistoryFilter get _filter => key.$2;

  DateTime _fetchedAt = DateTime.now();
  Future<void>? _loading;
  int _epoch = 0;

  @override
  ViewState<HistoryList> build() {
    _loading = Future.microtask(_fetch);
    return const ViewLoading();
  }

  Future<void> refresh() {
    if (_loading case final loading?) return loading;
    _epoch++;
    switch (state) {
      case ViewData(:final value, staleness: Staleness()):
        state = ViewData(
          value.copyWith(loadingMore: false),
          staleness: Staleness(fetchedAt: _fetchedAt),
        );
      case ViewData(:final value):
        state = ViewData(value.copyWith(loadingMore: false));
      case ViewError():
        state = const ViewLoading();
      case ViewData() || ViewLoading():
        break;
    }
    return _loading = _fetch();
  }

  Future<void> _fetch() async {
    if (!ref.mounted) return;
    final answer = await _source.guard(() => _source.history.page(_filter));
    if (!ref.mounted) return;
    _loading = null;
    switch (answer) {
      case Ok(:final value):
        _fetchedAt = DateTime.now();
        state = ViewData(
          HistoryList(
            events: List.unmodifiable(value.items),
            hasMore: value.hasMore,
          ),
        );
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

  Future<void> loadMore() async {
    final current = state;
    if (current is! ViewData<HistoryList> || _loading != null) return;
    final list = current.value;
    final epoch = _epoch;
    if (!list.hasMore || list.loadingMore) return;
    state = ViewData(
      list.copyWith(loadingMore: true),
      staleness: current.staleness,
    );
    final answer = await _source.guard(
      () => _source.history.page(_filter, page: list.nextPage),
    );
    if (!ref.mounted || epoch != _epoch) return;
    switch (answer) {
      case Ok(:final value):
        final seen = {for (final event in list.events) event.id};
        state = ViewData(
          HistoryList(
            events: List.unmodifiable([
              ...list.events,
              for (final event in value.items)
                if (!seen.contains(event.id)) event,
            ]),
            hasMore: value.hasMore && value.items.isNotEmpty,
            nextPage: list.nextPage + 1,
          ),
          staleness: current.staleness,
        );
      case Err(:final error):
        state = ViewData(
          list.copyWith(loadingMore: false, moreFailure: error),
          staleness: current.staleness,
        );
    }
  }
}
