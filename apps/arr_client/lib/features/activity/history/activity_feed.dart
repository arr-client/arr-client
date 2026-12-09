library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import 'history_filter_controller.dart';
import 'server_changes.dart';

final historyFeedProvider =
    NotifierProvider.autoDispose<HistoryFeed, FeedState<HistoryEvent>>(
      HistoryFeed.new,
    );

final blocklistFeedProvider =
    NotifierProvider.autoDispose<BlocklistFeed, FeedState<BlocklistEntry>>(
      BlocklistFeed.new,
    );

final class FeedSource<T> {
  const FeedSource({
    required this.instance,
    this.items,
    this.fetchedAt,
    this.failure,
    this.refreshing = true,
    this.hasMore = false,
    this.page = 0,
    this.total,
    this.loadingMore = false,
    this.moreFailure,
  });

  final ActiveInstance instance;

  final List<T>? items;

  final DateTime? fetchedAt;

  final ServiceFailure? failure;

  final bool refreshing;

  final bool hasMore;

  final int page;

  final int? total;

  final bool loadingMore;

  final ServiceFailure? moreFailure;

  String get id => instance.instance.id;

  bool get isStale => failure != null || refreshing;
}

typedef FeedRow<T> = ({FeedSource<T> source, T item});

final class FeedState<T> {
  const FeedState({
    required this.sources,
    required this.rows,
    required this.next,
  });

  final List<FeedSource<T>> sources;

  final List<FeedRow<T>> rows;

  final List<FeedSource<T>> next;

  FeedSource<T>? source(String instanceId) =>
      sources.where((source) => source.id == instanceId).firstOrNull;
}

abstract class ActivityFeed<T> extends Notifier<FeedState<T>> {
  final _feeds = <String, _Feed<T>>{};
  var _order = <String>[];
  final _retrying = <String>{};

  ServiceResult<ResultPage<T>> read(HistoryProvider provider, int page);

  void listenFilter(void Function() changed);

  int idOf(T item);

  DateTime dateOf(T item);

  @override
  FeedState<T> build() {
    ref.listen(scopeProvider, (_, scope) {
      _reconcile(scope);
      _publish();
    });
    listenFilter(_restart);
    ref.listen(serverChangesProvider.select((changes) => changes.answered), (
      before,
      answered,
    ) {
      for (final feed in _feeds.values) {
        final client = feed.instance.context.http;
        if (answered[client] != before?[client]) unawaited(_read(feed));
      }
      _publish();
    });
    ref.onDispose(() {
      _feeds.clear();
      _order = [];
    });
    _reconcile(ref.read(appServicesProvider).registry.scope);
    return _snapshot();
  }

  Future<void> refresh([String? instanceId]) async {
    _reconcile(ref.read(appServicesProvider).registry.scope);
    final reads = [
      for (final feed in _feeds.values)
        if (instanceId == null || instanceId == feed.id) _read(feed),
    ];
    _publish();
    await Future.wait(reads);
  }

  void _restart() {
    for (final feed in _feeds.values) {
      feed
        ..items = null
        ..fetchedAt = null
        ..failure = null
        ..moreFailure = null
        ..page = 0
        ..total = null
        ..hasMore = false;
      unawaited(_read(feed));
    }
    _publish();
  }

  Future<void> loadMore() async {
    await Future.wait([
      for (final source in state.next)
        if (_feeds[source.id] case final feed?) _readMore(feed),
    ]);
  }

  Future<void> retry(String instanceId, {bool older = false}) async {
    final feed = _feeds[instanceId];
    if (feed == null || !_retrying.add(instanceId)) return;
    final failure = older ? feed.moreFailure : feed.failure;
    final services = ref.read(appServicesProvider);
    try {
      if (feed.instance.instance.authFailed || failure is AuthFailed) {
        await services.profiles.retryAuth(instanceId);
        await services.registry.refresh();
      }
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'A sign-in could not be retried (${error.runtimeType})',
      );
    } finally {
      _retrying.remove(instanceId);
    }
    if (!ref.mounted) return;
    _reconcile(services.registry.scope);
    final now = _feeds[instanceId];
    if (now == null) return;
    if (!identical(now, feed)) return _publish();
    await (older ? _readMore(now) : refresh(instanceId));
  }

  void _reconcile(ProfileScope? scope) {
    final providers = scope?.providers(CapabilityKind.history) ?? const [];
    _order = [for (final (active, _) in providers) active.instance.id];
    _feeds.removeWhere((id, _) => !_order.contains(id));
    for (final (active, _) in providers) {
      final id = active.instance.id;
      final feed = _feeds[id];
      if (feed != null &&
          identical(feed.instance.context.http, active.context.http)) {
        feed.instance = active;
        continue;
      }
      final made = _feeds[id] = _Feed<T>(active);
      scheduleMicrotask(() {
        if (ref.mounted && made.generation == 0) unawaited(_read(made));
      });
    }
  }

  bool _isCurrent(_Feed<T> feed, int generation) =>
      ref.mounted &&
      identical(_feeds[feed.id], feed) &&
      generation == feed.generation;

  Future<void> _read(_Feed<T> feed) async {
    final generation = ++feed.generation;
    feed
      ..refreshing = true
      ..loadingMore = false
      ..moreFailure = null;
    final result = await _page(feed, 1);
    if (result == null || !_isCurrent(feed, generation)) return;
    feed.refreshing = false;
    switch (result) {
      case Ok(:final value):
        feed
          ..items = _newestFirst(value.items)
          ..fetchedAt = DateTime.now()
          ..failure = null
          ..page = 1
          ..total = value.total
          ..hasMore = value.hasMore;
      case Err(:final error):
        feed.failure = error;
    }
    _publish();
  }

  Future<void> _readMore(_Feed<T> feed) async {
    final items = feed.items;
    if (items == null ||
        !feed.hasMore ||
        feed.refreshing ||
        feed.loadingMore ||
        feed.failure != null) {
      return;
    }
    final generation = feed.generation;
    final page = feed.page + 1;
    feed
      ..loadingMore = true
      ..moreFailure = null;
    _publish();
    final result = await _page(feed, page);
    if (result == null || !_isCurrent(feed, generation)) return;
    feed.loadingMore = false;
    switch (result) {
      case Ok(:final value):
        feed
          ..items = _newestFirst([...items, ...value.items])
          ..page = page
          ..total = value.total ?? feed.total
          ..hasMore = value.hasMore;
      case Err(:final error):
        feed.moreFailure = error;
    }
    _publish();
  }

  Future<Result<ResultPage<T>, ServiceFailure>?> _page(
    _Feed<T> feed,
    int page,
  ) async {
    await null;
    if (!ref.mounted) return null;
    final active = feed.instance;
    final log = ref.read(appServicesProvider).log;
    if (active.instance.authFailed) return Err(active.instance.authFailure);
    try {
      final provider = active.capability(CapabilityKind.history);
      if (provider == null) return null;
      final result = await read(provider, page);
      return ref.mounted ? result : null;
    } catch (error) {
      log.log(LogLevel.error, 'A history read failed (${error.runtimeType})');
      return const Err(MalformedResponse());
    }
  }

  List<T> _newestFirst(List<T> items) => List.unmodifiable(
    {for (final item in items) idOf(item): item}.values.toList()..sort((a, b) {
      final byDate = dateOf(b).compareTo(dateOf(a));
      return byDate != 0 ? byDate : idOf(b).compareTo(idOf(a));
    }),
  );

  void _publish() {
    if (ref.mounted) state = _snapshot();
  }

  FeedState<T> _snapshot() {
    final sources = [
      for (final id in _order)
        if (_feeds[id] case final feed?) feed.snapshot(),
    ];
    final open = [
      for (final source in sources)
        if (source.hasMore &&
            source.failure == null &&
            source.moreFailure == null)
          source,
    ];
    DateTime? oldest(FeedSource<T> source) {
      final items = source.items;
      return items == null || items.isEmpty ? null : dateOf(items.last);
    }

    DateTime? end;
    for (final source in open) {
      final date = oldest(source);
      if (date != null && (end == null || date.isAfter(end))) end = date;
    }
    final rows = <FeedRow<T>>[
      for (final source in sources)
        for (final item in source.items ?? <T>[])
          if (end == null || !dateOf(item).isBefore(end))
            (source: source, item: item),
    ];
    final order = List.generate(rows.length, (index) => index)
      ..sort((a, b) {
        final byDate = dateOf(rows[b].item).compareTo(dateOf(rows[a].item));
        return byDate != 0 ? byDate : a.compareTo(b);
      });
    return FeedState(
      sources: sources,
      rows: [for (final index in order) rows[index]],
      next: [
        for (final source in open)
          if (oldest(source) == end || oldest(source) == null) source,
      ],
    );
  }
}

final class HistoryFeed extends ActivityFeed<HistoryEvent> {
  @override
  void listenFilter(void Function() changed) =>
      ref.listen(historyFilterProvider, (_, _) => changed());

  @override
  ServiceResult<ResultPage<HistoryEvent>> read(
    HistoryProvider provider,
    int page,
  ) async {
    final filter = ref.read(historyFilterProvider);
    if (filter.isEmpty) return provider.history(page: page, withEpisodes: true);
    if (provider is! HistoryControls) {
      return Ok(ResultPage(items: const [], page: page, hasMore: false));
    }
    return provider.historyFiltered(filter, page: page, withEpisodes: true);
  }

  @override
  int idOf(HistoryEvent item) => item.id;

  @override
  DateTime dateOf(HistoryEvent item) => item.date;
}

final class BlocklistFeed extends ActivityFeed<BlocklistEntry> {
  @override
  void listenFilter(void Function() changed) =>
      ref.listen(blocklistFilterProvider, (_, _) => changed());

  @override
  ServiceResult<ResultPage<BlocklistEntry>> read(
    HistoryProvider provider,
    int page,
  ) async {
    final filter = ref.read(blocklistFilterProvider);
    if (filter.isEmpty) return provider.blocklist(page: page);
    if (provider is! HistoryControls) {
      return Ok(ResultPage(items: const [], page: page, hasMore: false));
    }
    return provider.blocklistFiltered(filter, page: page);
  }

  @override
  int idOf(BlocklistEntry item) => item.id;

  @override
  DateTime dateOf(BlocklistEntry item) => item.date;
}

final class _Feed<T> {
  _Feed(this.instance);

  ActiveInstance instance;
  List<T>? items;
  DateTime? fetchedAt;
  ServiceFailure? failure;
  var refreshing = true;
  var page = 0;
  var hasMore = false;
  int? total;
  var loadingMore = false;
  ServiceFailure? moreFailure;

  var generation = 0;

  String get id => instance.instance.id;

  FeedSource<T> snapshot() => FeedSource(
    instance: instance,
    items: items,
    fetchedAt: fetchedAt,
    failure: failure,
    refreshing: refreshing,
    hasMore: hasMore,
    page: page,
    total: total,
    loadingMore: loadingMore,
    moreFailure: moreFailure,
  );
}
