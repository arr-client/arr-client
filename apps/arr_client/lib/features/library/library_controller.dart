import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/composition.dart';
import '../../app/providers.dart';
import 'library_entry.dart';
import 'library_query.dart';
import 'library_request.dart';
import 'library_source.dart';
import 'library_state.dart';

final libraryProvider =
    NotifierProvider.family<LibraryController, LibraryState, MediaKind>(
      LibraryController.new,
    );

class LibraryController extends Notifier<LibraryState> {
  LibraryController(this.kind);

  final MediaKind kind;

  static const maxAge = Duration(minutes: 5);

  @visibleForTesting
  DateTime Function() now = DateTime.now;

  late AppServices _services;
  String? _profileId;
  LibraryView? _view;
  LibraryView? _saved;
  LibraryView? _live;
  LibraryRequest? _pending;

  var _sources = <String, _Instance>{};

  List<Object?> _sortedFrom = const [];
  List<LibraryEntry> _sorted = const [];
  List<Object?> _filteredFrom = const [];
  List<LibraryEntry> _filtered = const [];

  @override
  LibraryState build() {
    _services = ref.watch(appServicesProvider);
    _profileId = null;
    _view = null;
    _saved = null;
    _live = null;
    _pending = null;
    _sources = {};
    _sortedFrom = const [];
    _filteredFrom = const [];
    ref.listen(scopeProvider, (_, scope) => _apply(scope));
    ref.listen(libraryRequestProvider, (_, request) => _offer(request));
    final removals = _services.cache.removals.listen(_remove);
    ref.onDispose(removals.cancel);
    final changes = _services.cache.changes.listen(_change);
    ref.onDispose(changes.cancel);
    scheduleMicrotask(() {
      if (!ref.mounted) return;
      _apply(ref.read(scopeProvider));
      _offer(ref.read(libraryRequestProvider));
    });
    return const LibraryState();
  }

  Future<void> refresh() => Future.wait([
    for (final instance in _sources.values.toList()) _load(instance),
  ]);

  Future<void> refreshIfOld() => Future.wait([
    for (final instance in _sources.values.toList())
      if (instance.answeredAt case final at?
          when now().difference(at) >= maxAge)
        _load(instance),
  ]);

  Future<void> retry(String instanceId) async {
    _services.prober.probe(instanceId);
    final instance = _sources[instanceId];
    if (instance != null) await _load(instance);
  }

  Future<void> reload(String instanceId) async {
    final instance = _sources[instanceId];
    if (instance == null) return;
    await instance.loading;
    if (ref.mounted && identical(_sources[instanceId], instance)) {
      await _load(instance);
    }
  }

  void setView(LibraryView view) {
    if (view == _view) return;
    _view = view;
    _publish();
    final saved = _saved;
    final live = _live;
    if (saved == null ||
        live == null ||
        view.filters != live.filters ||
        view.instanceScope != live.instanceScope) {
      _saved = null;
      _live = null;
      unawaited(_save(view));
      return;
    }
    final kept = LibraryView(
      layout: view.layout,
      sort: view.sort,
      filters: saved.filters,
      instanceScope: saved.instanceScope,
    );
    _saved = kept;
    unawaited(_save(kept));
  }

  void _offer(LibraryRequest? request) {
    if (request == null || request.consumed || request.kind != kind) return;
    _pending = request;
    _takePending();
  }

  void _takePending() {
    final request = _pending;
    final view = _view;
    if (request == null || view == null) return;
    _pending = null;
    request.consumed = true;
    _saved ??= view;
    final live = LibraryView(
      layout: view.layout,
      sort: view.sort,
      filters: request.filters,
      instanceScope: request.instanceId,
    );
    _live = live;
    _view = live;
    _publish();
  }

  void setFilters(LibraryFilters filters) {
    final view = _view;
    if (view == null) return;
    setView(
      LibraryView(
        layout: view.layout,
        sort: view.sort,
        filters: filters,
        instanceScope: view.instanceScope,
      ),
    );
  }

  void setText(String text) {
    final filters = _view?.filters;
    if (filters == null) return;
    setFilters(filters.copyWith(text: text));
  }

  void chooseQuick(String choice) {
    final filters = _view?.filters;
    if (filters != null) setFilters(quickApplied(filters, choice));
  }

  void clearFilters() => setFilters(const LibraryFilters());

  void setSort(LibrarySort sort) {
    final view = _view;
    if (view == null) return;
    setView(
      LibraryView(
        layout: view.layout,
        sort: sort,
        filters: view.filters,
        instanceScope: view.instanceScope,
      ),
    );
  }

  void setLayout(LibraryLayout layout) {
    final view = _view;
    if (view == null) return;
    setView(
      LibraryView(
        layout: layout,
        sort: view.sort,
        filters: view.filters,
        instanceScope: view.instanceScope,
      ),
    );
  }

  void setScope(String? instanceId) {
    final view = _view;
    if (view == null) return;
    setView(
      LibraryView(
        layout: view.layout,
        sort: view.sort,
        filters: view.filters,
        instanceScope: instanceId,
      ),
    );
  }

  void _apply(ProfileScope? scope) {
    if (scope == null) {
      _profileId = null;
      _view = null;
      _saved = null;
      _live = null;
      _sources = {};
      _publish();
      return;
    }
    if (scope.profileId != _profileId) {
      _profileId = scope.profileId;
      _view = null;
      _saved = null;
      _live = null;
      _sources = {};
      unawaited(_readView(scope.profileId));
    }

    final sources = <String, _Instance>{};
    final toLoad = <_Instance>[];
    for (final (active, library) in scope.providers(CapabilityKind.library)) {
      final provider = _ofKind(library);
      if (provider == null) continue;
      final id = active.instance.id;
      var instance = _sources[id];
      if (instance == null ||
          !identical(
            instance.source.active.context.http,
            active.context.http,
          )) {
        instance = _Instance(
          provider,
          LibrarySource(
            active: active,
            ordering: provider is LibraryOrdering ? provider : null,
          ),
        );
        toLoad.add(instance);
      } else {
        final before = instance.source.active.connection;
        instance.source = instance.source.copyWith(active: active);
        if (active.connection is ConnectionOnline &&
            before is! ConnectionOnline &&
            instance.source.failure != null) {
          toLoad.add(instance);
        }
      }
      sources[id] = instance;
    }
    _sources = sources;
    _publish();
    for (final instance in toLoad) {
      unawaited(_load(instance));
    }
  }

  LibraryProvider? _ofKind(LibraryProvider library) {
    if (library.itemKind == kind) return library;
    if (library is! LibraryShelves) return null;
    final shelf = library.shelf;
    return shelf.itemKind == kind ? shelf : null;
  }

  Future<void> _readView(String profileId) async {
    var view = const LibraryView();
    try {
      view = await _services.preferences.view(profileId, kind);
    } catch (error) {
      _warn('A library view could not be read', error);
    }
    if (!ref.mounted || _profileId != profileId) return;
    _view = view;
    _publish();
    _takePending();
    _dropUnresolved();
  }

  Future<void> _save(LibraryView view) async {
    final profileId = _profileId;
    if (profileId == null) return;
    try {
      await _services.preferences.saveView(profileId, kind, view);
    } catch (error) {
      _warn('A library view could not be saved', error);
    }
  }

  Future<void> _load(_Instance instance) =>
      instance.loading ??= _fetch(instance).whenComplete(() {
        instance.loading = null;
      });

  void _remove(ItemRef gone) {
    final instance = _sources[gone.instanceId];
    if (instance == null) return;
    final shelved = kind == MediaKind.book && gone.kind == MediaKind.author;
    if (gone.kind != kind && !shelved) return;
    instance.removed.add(gone);
    final entries = instance.source.entries;
    bool left(LibraryEntry entry) =>
        shelved ? entry.item.parent != gone : entry.item.ref != gone;
    if (entries == null || entries.every(left)) return;
    _update(
      instance,
      instance.source.copyWith(entries: entries.where(left).toList()),
    );
  }

  void _change(ItemRef changed) {
    if (changed.kind != kind) return;
    final instance = _sources[changed.instanceId];
    if (instance == null || instance.removed.contains(changed)) return;
    unawaited(_replaceRow(instance, changed));
  }

  Future<void> _replaceRow(_Instance instance, ItemRef changed) async {
    final result = await _read(() => instance.provider.cachedItem(changed));
    if (!_isCurrent(instance) || instance.removed.contains(changed)) return;
    final item = switch (result) {
      Ok(value: final cached?) => cached.value,
      _ => null,
    };
    final entries = instance.source.entries;
    if (item == null || entries == null) return;
    final row = LibraryEntry(item, ordering: instance.source.ordering);
    final index = entries.indexWhere((entry) => entry.item.ref == changed);
    _update(
      instance,
      instance.source.copyWith(
        entries: index < 0
            ? [...entries, row]
            : [...entries.take(index), row, ...entries.skip(index + 1)],
      ),
    );
  }

  Future<void> _fetch(_Instance instance) async {
    final provider = instance.provider;
    instance.removed.clear();
    _update(instance, instance.source.copyWith(isLoading: true));
    if (instance.source.options == null) {
      final saved = await _read(provider.cachedOptions);
      if (!_isCurrent(instance)) return;
      if (saved case Ok(value: final saved?)) {
        _update(instance, instance.source.copyWith(options: saved.value));
      }
    }
    if (instance.source.entries == null) {
      final cached = await _read(provider.cachedList);
      if (!_isCurrent(instance)) return;
      if (cached case Ok(value: final cached?)) {
        _update(
          instance,
          instance.source.copyWith(
            entries: _entries(instance, cached.value),
            fetchedAt: () => cached.fetchedAt,
          ),
        );
      }
    }
    final options = _fetchOptions(instance);
    final result = await _read(provider.list);
    if (_isCurrent(instance)) {
      _update(instance, switch (result) {
        Ok(:final value) => instance.source.copyWith(
          entries: _entries(instance, [
            for (final item in value)
              if (!instance.removed.contains(item.ref) &&
                  !instance.removed.contains(item.parent))
                item,
          ]),
          fetchedAt: () => null,
          failure: () => null,
          isLoading: false,
        ),
        Err(:final error) => instance.source.copyWith(
          fetchedAt: () =>
              instance.source.fetchedAt ??
              (instance.source.entries == null ? null : instance.loadedAt),
          failure: () => error,
          isLoading: false,
        ),
      });
      instance.answeredAt = now();
      if (result is Ok) instance.loadedAt = instance.answeredAt;
    }
    await options;
  }

  Future<void> _fetchOptions(_Instance instance) async {
    final result = await _read(instance.provider.options);
    if (!_isCurrent(instance)) return;
    switch (result) {
      case Ok(:final value):
        instance.optionsAnswered = true;
        _update(
          instance,
          instance.source.copyWith(options: value, optionsFailed: false),
        );
        _dropUnresolved();
      case Err():
        _update(instance, instance.source.copyWith(optionsFailed: true));
    }
  }

  void _dropUnresolved() {
    final filters = _view?.filters;
    if (filters == null) return;
    var resolved = filters.withoutUnresolved({
      for (final MapEntry(key: id, value: instance) in _sources.entries)
        if (instance.optionsAnswered) id: ?instance.source.options,
    });
    final quick = resolved.quick;
    if (quick != null && _sources.isNotEmpty) {
      final offered = {
        for (final instance in _sources.values)
          ...?instance.source.ordering?.quickFilters,
      };
      if (!offered.contains(quick)) resolved = resolved.withoutQuick();
    }
    if (resolved != filters) setFilters(resolved);
  }

  Future<Result<T, ServiceFailure>> _read<T>(
    ServiceResult<T> Function() read,
  ) async {
    try {
      return await read();
    } catch (error) {
      _services.log.log(
        LogLevel.error,
        'A module failed to read (${error.runtimeType})',
      );
      return const Err(MalformedResponse());
    }
  }

  bool _isCurrent(_Instance instance) =>
      ref.mounted &&
      instance.source.active.isCurrent &&
      identical(_sources[instance.source.id], instance);

  void _update(_Instance instance, LibrarySource source) {
    instance.source = source;
    _publish();
  }

  List<LibraryEntry> _entries(_Instance instance, List<LibraryItem> items) {
    final ordering = instance.source.ordering;
    return [for (final item in items) LibraryEntry(item, ordering: ordering)];
  }

  void _publish() {
    final view = _view;
    final all = LibraryState(
      profileId: _profileId,
      view: view,
      sources: [for (final instance in _sources.values) instance.source],
    );
    final shown = all.shown;

    final sort = view?.sort ?? const LibrarySort();
    final sortedFrom = [
      sort,
      all.ordering,
      for (final source in shown) ...[source.entries, source.options],
    ];
    if (!_same(sortedFrom, _sortedFrom)) {
      _sortedFrom = sortedFrom;
      final names = {
        for (final source in shown) source.id: namesOf(source.options),
      };
      _sorted = sortEntries(
        [for (final source in shown) ...?source.entries],
        sort,
        names: (instanceId) => names[instanceId] ?? const LibraryNames(),
        offered: LibrarySortField.offered(all.ordering),
      );
    }
    final filters = view?.filters ?? const LibraryFilters();
    final ids = {for (final source in shown) source.id};
    final filteredFrom = [_sorted, filters, ...ids];
    if (!_same(filteredFrom, _filteredFrom)) {
      _filteredFrom = filteredFrom;
      _filtered = filterEntries(_sorted, filters, ids);
    }

    state = LibraryState(
      profileId: _profileId,
      view: view,
      sources: all.sources,
      visible: _filtered,
      all: _sorted,
      total: _sorted.length,
    );
  }

  static bool _same(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _warn(String message, Object error) =>
      _services.log.log(LogLevel.warning, '$message (${error.runtimeType})');
}

final class _Instance {
  _Instance(this.provider, this.source);

  final LibraryProvider provider;
  LibrarySource source;
  Future<void>? loading;

  DateTime? loadedAt;

  DateTime? answeredAt;

  var optionsAnswered = false;

  final removed = <ItemRef>{};
}
