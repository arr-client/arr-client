library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'wanted_query.dart';

enum WantedKind { missing, cutoffUnmet }

typedef WantedPages = ({
  List<LibraryItem> items,
  int pages,
  bool hasMore,
  int? total,
});

const WantedPages _nothingRead = (
  items: [],
  pages: 0,
  hasMore: true,
  total: null,
);

bool isGone(LibraryItem item, Set<ItemRef> gone) =>
    gone.contains(item.ref) || gone.contains(item.parent);

Future<Result<WantedPages, ServiceFailure>?> readWantedPages(
  WantedProvider provider,
  WantedKind kind, {
  required Logger log,
  required bool Function() proceed,
  WantedQuery query = const WantedQuery(),
  WantedPages from = _nothingRead,
  int? upTo,
  void Function(int found)? onPage,
}) async {
  final ask = switch (provider) {
    WantedControls(:final sorts) => resolveWantedQuery(
      query,
      sorts.toSet(),
      fallback: wantedDefaultOrder(provider),
    ),
    _ => query,
  };
  final items = {for (final item in from.items) item.ref: item};
  var pages = from.pages;
  var hasMore = from.hasMore;
  var total = from.total;
  while (hasMore && (upTo == null || pages < upTo)) {
    if (!proceed()) return null;
    Result<ResultPage<LibraryItem>, ServiceFailure> result;
    try {
      final page = pages + 1;
      result = await switch ((kind, provider)) {
        (WantedKind.missing, final WantedControls controls) =>
          controls.missingBy(ask, page: page),
        (WantedKind.cutoffUnmet, final WantedControls controls) =>
          controls.cutoffUnmetBy(ask, page: page),
        (WantedKind.missing, _) => provider.missing(page: page),
        (WantedKind.cutoffUnmet, _) => provider.cutoffUnmet(page: page),
      };
    } catch (error) {
      log.log(LogLevel.error, 'A wanted list failed (${error.runtimeType})');
      result = const Err(MalformedResponse());
    }
    if (!proceed()) return null;
    switch (result) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final before = items.length;
        for (final item in value.items) {
          items.putIfAbsent(item.ref, () => item);
        }
        pages++;
        total = value.total;
        hasMore = value.hasMore && items.length > before;
        onPage?.call(items.length);
    }
  }
  return Ok((
    items: List.unmodifiable(items.values),
    pages: pages,
    hasMore: hasMore,
    total: total,
  ));
}

MediaKind? kindOfModule(String moduleId) => switch (moduleId) {
  'sonarr' => MediaKind.episode,
  'radarr' => MediaKind.movie,
  'lidarr' => MediaKind.album,
  'readarr' => MediaKind.book,
  _ => null,
};

final class WantedList {
  const WantedList({
    required this.instanceId,
    required this.name,
    this.loading = true,
    this.loadingMore = false,
    this.unconfirmed = false,
    this.kind,
    this.read,
    this.fetchedAt,
    this.failure,
  });

  final String instanceId;

  final String name;

  final bool loading;

  final bool loadingMore;

  final bool unconfirmed;

  final MediaKind? kind;

  final WantedPages? read;

  final DateTime? fetchedAt;

  final ServiceFailure? failure;
}

final wantedProvider = NotifierProvider.autoDispose
    .family<WantedController, List<WantedList>?, WantedKind>(
      WantedController.new,
    );

class WantedController extends Notifier<List<WantedList>?> {
  WantedController(this.kind);

  final WantedKind kind;

  var _lists = <WantedList>[];

  var _query = const WantedQuery();

  final _latest = <String, int>{};
  var _reads = 0;

  final _removed = <String, Set<ItemRef>>{};

  @override
  List<WantedList>? build() {
    ref.watch(scopeProvider.select(_servicesKey));
    final query = ref.watch(wantedQueryProvider).value;
    if (query == null) return null;
    _query = query;
    final lifecycle = AppLifecycleListener(onResume: () => unawaited(reload()));
    final removals = ref
        .read(appServicesProvider)
        .cache
        .removals
        .listen(_remove);
    ref.onDispose(() {
      lifecycle.dispose();
      unawaited(removals.cancel());
      _latest.clear();
    });

    final scope = ref.read(scopeProvider);
    if (scope == null) return null;
    _lists = [
      for (final (active, _) in scope.providers(CapabilityKind.wanted))
        WantedList(
          instanceId: active.instance.id,
          name: active.instance.name,
          kind: kindOfModule(active.module.id),
        ),
    ];
    for (final list in _lists) {
      unawaited(_load(list.instanceId));
    }
    return List.unmodifiable(_lists);
  }

  Future<void> reload([String? instanceId]) async {
    await Future.wait([
      for (final list in _lists)
        if (instanceId == null || list.instanceId == instanceId)
          _load(list.instanceId),
    ]);
  }

  Future<void> reloadBoth([String? instanceId]) async {
    final other = WantedKind.values.firstWhere((other) => other != kind);
    await Future.wait([
      reload(instanceId),
      ref.read(wantedProvider(other).notifier).reload(instanceId),
    ]);
  }

  Future<void> loadMore(String instanceId) async {
    final list = _list(instanceId);
    if (list == null || list.loading || !(list.read?.hasMore ?? false)) return;
    await _load(instanceId, more: true);
  }

  Future<void> retry(String instanceId) async {
    final services = ref.read(appServicesProvider);
    final active = services.registry.scope?.instance(instanceId);
    if (active != null &&
        (active.instance.authFailed ||
            _list(instanceId)?.failure is AuthFailed)) {
      try {
        await services.profiles.retryAuth(instanceId);
        await services.registry.refresh();
      } catch (error) {
        services.log.log(
          LogLevel.warning,
          'A sign-in could not be retried (${error.runtimeType})',
        );
      }
    }
    if (ref.mounted) await reload(instanceId);
  }

  WantedList? _list(String instanceId) =>
      _lists.where((list) => list.instanceId == instanceId).firstOrNull;

  void _put(WantedList next) {
    _lists = [
      for (final list in _lists)
        list.instanceId == next.instanceId ? next : list,
    ];
    state = List.unmodifiable(_lists);
  }

  void _remove(ItemRef gone) {
    (_removed[gone.instanceId] ??= {}).add(gone);
    final list = _list(gone.instanceId);
    final read = list?.read;
    if (list == null || read == null) return;
    final kept = _without(read, {gone});
    final removedHere = kept.items.length != read.items.length;
    _put(
      WantedList(
        instanceId: list.instanceId,
        name: list.name,
        loading: list.loading,
        loadingMore: list.loadingMore,
        unconfirmed: list.unconfirmed || !removedHere,
        kind: list.kind,
        read: kept,
        fetchedAt: list.fetchedAt,
        failure: list.failure,
      ),
    );
  }

  static WantedPages _without(WantedPages read, Set<ItemRef> gone) {
    final kept = [
      for (final item in read.items)
        if (!isGone(item, gone)) item,
    ];
    final total = read.total;
    return (
      items: List.unmodifiable(kept),
      pages: read.pages,
      hasMore: read.hasMore,
      total: total == null
          ? null
          : max(0, total - (read.items.length - kept.length)),
    );
  }

  Future<void> _load(String instanceId, {bool more = false}) async {
    final number = _latest[instanceId] = ++_reads;
    await null;
    bool wanted() => ref.mounted && _latest[instanceId] == number;
    if (!wanted()) return;
    final services = ref.read(appServicesProvider);
    final active = services.registry.scope?.instance(instanceId);
    final provider = active?.capability(CapabilityKind.wanted);
    final before = _list(instanceId);
    if (active == null || provider == null || before == null) return;
    _removed.remove(instanceId);
    _put(
      WantedList(
        instanceId: instanceId,
        name: before.name,
        loadingMore: more,
        unconfirmed: before.unconfirmed,
        kind: before.kind,
        read: before.read,
        fetchedAt: before.fetchedAt,
        failure: before.failure,
      ),
    );
    final loaded = before.read?.pages ?? 0;
    final result = active.instance.authFailed
        ? Err<WantedPages, ServiceFailure>(active.instance.authFailure)
        : await readWantedPages(
            provider,
            kind,
            log: services.log,
            proceed: () => wanted() && active.isCurrent,
            query: _query,
            from: more ? before.read! : _nothingRead,
            upTo: more ? loaded + 1 : max(1, loaded),
          );
    final now = _list(instanceId);
    if (result == null || !wanted() || now == null) return;
    final gone = _removed[instanceId] ?? const {};
    _put(switch (result) {
      Ok(:final value) => WantedList(
        instanceId: instanceId,
        name: now.name,
        loading: false,
        kind: now.kind,
        read: _without(value, gone),
        fetchedAt: DateTime.now(),
      ),
      Err(:final error) => WantedList(
        instanceId: instanceId,
        name: now.name,
        loading: false,
        unconfirmed: now.unconfirmed,
        kind: now.kind,
        read: now.read,
        fetchedAt: now.fetchedAt,
        failure: error,
      ),
    });
  }

  static String? _servicesKey(ProfileScope? scope) => scope == null
      ? null
      : jsonEncode([
          scope.profileId,
          for (final active in scope.instances)
            if (active.capabilities.contains(CapabilityKind.wanted))
              [
                active.instance.id,
                active.instance.name,
                identityHashCode(active.context.http),
              ],
        ]);
}
