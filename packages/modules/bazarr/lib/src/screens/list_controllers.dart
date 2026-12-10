library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import 'bazarr_source.dart';

typedef ListKey = ({BazarrSource source, SubtitleMediaType type});

@immutable
final class Pages<T> {
  const Pages({
    required this.items,
    required this.pages,
    required this.hasMore,
    this.loadingMore = false,
    this.moreFailure,
    this.total,
  });

  final List<T> items;

  final int pages;

  final bool hasMore;

  final bool loadingMore;

  final ServiceFailure? moreFailure;

  final int? total;

  Pages<T> _with({bool loadingMore = false, ServiceFailure? moreFailure}) =>
      Pages(
        items: items,
        pages: pages,
        hasMore: hasMore,
        loadingMore: loadingMore,
        moreFailure: moreFailure,
        total: total,
      );
}

abstract class PagedController<T> extends Notifier<ViewState<Pages<T>>> {
  DateTime _fetchedAt = DateTime.now();
  var _reads = 0;

  ServiceResult<ResultPage<T>> fetch(int number);

  Object? identify(T item) => null;

  Future<void> keep(Pages<T> pages) async {}

  Future<Cached<Pages<T>>?> kept() async => null;

  @override
  ViewState<Pages<T>> build() {
    unawaited(Future.microtask(() => _read(1)));
    return const ViewLoading();
  }

  Future<void> reload() {
    var upTo = 1;
    switch (state) {
      case ViewData(:final value):
        upTo = value.pages;
        state = ViewData(
          value._with(),
          staleness: Staleness(fetchedAt: _fetchedAt),
        );
      case ViewError():
        state = const ViewLoading();
      case ViewLoading():
        break;
    }
    return _read(upTo);
  }

  Future<void> _read(int upTo) async {
    if (!ref.mounted) return;
    final number = ++_reads;
    var read = Pages<T>(items: const [], pages: 0, hasMore: true);
    while (read.hasMore && read.pages < upTo) {
      final answer = await fetch(read.pages + 1);
      if (!ref.mounted || number != _reads) return;
      switch (answer) {
        case Ok(:final value):
          read = _add(read, value);
        case Err(:final error):
          if (state is! ViewData<Pages<T>>) {
            final saved = await kept();
            if (!ref.mounted || number != _reads) return;
            if (saved != null) {
              state = ViewData(
                saved.value,
                staleness: Staleness(
                  fetchedAt: saved.fetchedAt,
                  failure: error,
                ),
              );
              return;
            }
          }
          state = switch (state) {
            ViewData(:final value) => ViewData(
              value,
              staleness: Staleness(fetchedAt: _fetchedAt, failure: error),
            ),
            ViewLoading() || ViewError() => ViewError(error),
          };
          return;
      }
    }
    _fetchedAt = DateTime.now();
    state = ViewData(read);
    unawaited(keep(read));
  }

  Future<void> loadMore() async {
    final current = state;
    if (current is! ViewData<Pages<T>> || current.staleness != null) return;
    final before = current.value;
    if (before.loadingMore || !before.hasMore) return;
    final number = ++_reads;
    state = ViewData(before._with(loadingMore: true));
    final answer = await fetch(before.pages + 1);
    if (!ref.mounted || number != _reads) return;
    final next = switch (answer) {
      Ok(:final value) => _add(before, value),
      Err(:final error) => before._with(moreFailure: error),
    };
    state = ViewData(next);
    if (answer is Ok) unawaited(keep(next));
  }

  Pages<T> _add(Pages<T> read, ResultPage<T> page) {
    final known = {for (final item in read.items) ?identify(item)};
    final fresh = <T>[];
    for (final item in page.items) {
      final id = identify(item);
      if (id == null || known.add(id)) fresh.add(item);
    }
    return Pages(
      items: List.unmodifiable([...read.items, ...fresh]),
      pages: read.pages + 1,
      hasMore: page.hasMore && fresh.isNotEmpty,
      total: page.total ?? read.total,
    );
  }
}

final wantedProvider = NotifierProvider.autoDispose
    .family<WantedController, ViewState<Pages<SubtitleWant>>, ListKey>(
      WantedController.new,
    );

final class WantedController extends PagedController<SubtitleWant> {
  WantedController(this.key);

  final ListKey key;

  @override
  ServiceResult<ResultPage<SubtitleWant>> fetch(int number) => key.source.guard(
    () => key.source.provider.wanted(key.type, page: number),
  );

  @override
  Object identify(SubtitleWant item) => item.media;
}

final historyProvider = NotifierProvider.autoDispose
    .family<HistoryController, ViewState<Pages<SubtitleHistoryEvent>>, ListKey>(
      HistoryController.new,
    );

final class HistoryController extends PagedController<SubtitleHistoryEvent> {
  HistoryController(this.key);

  final ListKey key;

  @override
  ServiceResult<ResultPage<SubtitleHistoryEvent>> fetch(int number) => key
      .source
      .guard(() => key.source.provider.history(key.type, page: number));
}

final blacklistProvider = NotifierProvider.autoDispose
    .family<
      BlacklistController,
      ViewState<Pages<SubtitleBlacklistEntry>>,
      ListKey
    >(BlacklistController.new);

final class BlacklistController
    extends PagedController<SubtitleBlacklistEntry> {
  BlacklistController(this.key);

  final ListKey key;

  @override
  ServiceResult<ResultPage<SubtitleBlacklistEntry>> fetch(int number) => key
      .source
      .guard(() => key.source.provider.blacklist(key.type, page: number));
}
