library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../models/indexer_cache.dart';
import 'grabs.dart';
import 'prowlarr_source.dart';

@immutable
final class SearchFilters {
  const SearchFilters({
    this.categoryIds = const {},
    this.indexerIds = const {},
    this.type = IndexerSearchType.search,
  });

  final Set<int> categoryIds;

  final Set<int> indexerIds;

  final IndexerSearchType type;

  int get count =>
      (categoryIds.isEmpty ? 0 : 1) +
      (indexerIds.isEmpty ? 0 : 1) +
      (type == IndexerSearchType.search ? 0 : 1);

  SearchFilters copyWith({
    Set<int>? categoryIds,
    Set<int>? indexerIds,
    IndexerSearchType? type,
  }) => SearchFilters(
    categoryIds: categoryIds ?? this.categoryIds,
    indexerIds: indexerIds ?? this.indexerIds,
    type: type ?? this.type,
  );

  @override
  bool operator ==(Object other) =>
      other is SearchFilters &&
      setEquals(other.categoryIds, categoryIds) &&
      setEquals(other.indexerIds, indexerIds) &&
      other.type == type;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(categoryIds),
    Object.hashAllUnordered(indexerIds),
    type,
  );
}

const searchPageSize = 100;

typedef SearchQuery = ({String term, SearchFilters filters});

final class SearchState {
  const SearchState({
    this.query,
    this.listing,
    this.results,
    this.fetchedAt,
    this.failure,
    this.searching = false,
    this.offset = 0,
    this.full = const {},
  });

  final SearchQuery? query;

  final Object? listing;

  final List<Release>? results;

  final DateTime? fetchedAt;

  final ServiceFailure? failure;

  final bool searching;

  final int offset;

  final Set<int> full;
}

final searchProvider = NotifierProvider.autoDispose
    .family<SearchController, SearchState, ProwlarrSource>(
      SearchController.new,
    );

final class SearchController extends Notifier<SearchState> {
  SearchController(this.source);

  final ProwlarrSource source;

  var _search = 0;

  @override
  SearchState build() => const SearchState();

  Future<void> search(SearchQuery query) async {
    if (query.term.trim().isEmpty) return;
    if (state.searching && state.query == query) return;
    final search = ++_search;
    final same = state.query == query;
    final listing = same ? state.listing : Object();
    final results = same ? state.results : null;
    final fetchedAt = same ? state.fetchedAt : null;
    ref.read(grabsProvider.notifier).forgetAccepted(source.instanceId);
    state = SearchState(
      query: query,
      listing: listing,
      results: results,
      fetchedAt: fetchedAt,
      searching: true,
    );
    final answer = await source.guard(
      () => source.provider.search(
        query.term.trim(),
        categoryIds: query.filters.categoryIds,
        indexerIds: query.filters.indexerIds,
        type: query.filters.type,
        limit: searchPageSize,
      ),
    );
    if (!ref.mounted || search != _search) return;
    state = switch (answer) {
      Ok(:final value) => SearchState(
        query: query,
        listing: listing,
        results: List.unmodifiable(value),
        fetchedAt: DateTime.now(),
        full: _full(value),
      ),
      Err(:final error) => SearchState(
        query: query,
        listing: listing,
        results: results,
        fetchedAt: fetchedAt,
        failure: error is Validation ? const Validation([]) : error,
      ),
    };
  }

  Set<int> get pageable {
    final indexers = switch (ref.read(indexersProvider(source))) {
      ViewData(:final value) => value,
      _ => const <Indexer>[],
    };
    return {
      for (final indexer in indexers)
        if (indexer.supportsPagination && state.full.contains(indexer.id))
          indexer.id,
    };
  }

  Future<void> nextPage() async {
    final query = state.query;
    final results = state.results;
    final fetchedAt = state.fetchedAt;
    if (query == null || results == null || fetchedAt == null) return;
    if (state.searching) return;
    final ids = pageable;
    if (ids.isEmpty) return;
    final offset = state.offset + searchPageSize;
    final search = ++_search;
    state = SearchState(
      query: query,
      listing: state.listing,
      results: results,
      fetchedAt: fetchedAt,
      searching: true,
      offset: state.offset,
      full: state.full,
    );
    final answer = await source.guard(
      () => source.provider.search(
        query.term.trim(),
        categoryIds: query.filters.categoryIds,
        indexerIds: ids,
        type: query.filters.type,
        limit: searchPageSize,
        offset: offset,
      ),
    );
    if (!ref.mounted || search != _search) return;
    final before = state;
    state = switch (answer) {
      Ok(:final value) => SearchState(
        query: query,
        listing: before.listing,
        results: List.unmodifiable([...results, ..._unseen(results, value)]),
        fetchedAt: DateTime.now(),
        offset: offset,
        full: {...before.full.difference(ids), ..._full(value)},
      ),
      Err(:final error) => SearchState(
        query: query,
        listing: before.listing,
        results: results,
        fetchedAt: fetchedAt,
        failure: error is Validation ? const Validation([]) : error,
        offset: before.offset,
        full: before.full,
      ),
    };
  }

  Future<void> retry() async {
    if (state.query case final query?) await search(query);
  }
}

Set<int> _full(List<Release> page) {
  final counts = <int, int>{};
  for (final release in page) {
    counts.update(release.indexerId, (count) => count + 1, ifAbsent: () => 1);
  }
  return {
    for (final MapEntry(:key, :value) in counts.entries)
      if (value >= searchPageSize) key,
  };
}

Iterable<Release> _unseen(List<Release> have, List<Release> page) {
  final seen = {for (final release in have) (release.indexerId, release.guid)};
  return page.where(
    (release) => !seen.contains((release.indexerId, release.guid)),
  );
}

final categoriesProvider = FutureProvider.autoDispose
    .family<Result<List<IndexerCategory>, ServiceFailure>, ProwlarrSource>(
      (ref, source) => source.guard(source.provider.categories),
    );

final indexersProvider = NotifierProvider.autoDispose
    .family<IndexersController, ViewState<List<Indexer>>, ProwlarrSource>(
      IndexersController.new,
    );

final class IndexersController extends Notifier<ViewState<List<Indexer>>> {
  IndexersController(this.source);

  final ProwlarrSource source;

  DateTime _fetchedAt = DateTime.now();
  Future<void>? _loading;

  @override
  ViewState<List<Indexer>> build() {
    _loading = Future.microtask(_fetch);
    return const ViewLoading();
  }

  Future<void> refresh() {
    if (_loading case final loading?) return loading;
    switch (state) {
      case ViewData(:final value, staleness: Staleness()):
        state = ViewData(value, staleness: Staleness(fetchedAt: _fetchedAt));
      case ViewError():
        state = const ViewLoading();
      case ViewData() || ViewLoading():
        break;
    }
    return _loading = _fetch();
  }

  Future<void> _fetch() async {
    if (!ref.mounted) return;
    final answer = await source.guard(source.provider.indexers);
    if (!ref.mounted) return;
    _loading = null;
    switch (answer) {
      case Ok(:final value):
        _fetchedAt = DateTime.now();
        state = ViewData(value);
        unawaited(_keep(value));
      case Err(:final error):
        if (state is! ViewData<List<Indexer>>) {
          final kept = await _kept();
          if (!ref.mounted) return;
          if (kept != null) {
            _fetchedAt = kept.fetchedAt;
            state = ViewData(
              kept.value,
              staleness: Staleness(fetchedAt: kept.fetchedAt, failure: error),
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
    }
  }

  Future<void> _keep(List<Indexer> indexers) async {
    try {
      await source.cache.writeDocument(
        indexersDocument,
        encodeIndexers(indexers),
      );
    } on Object {
      source.logger.log(LogLevel.error, 'The indexers could not be kept');
    }
  }

  Future<Cached<List<Indexer>>?> _kept() async {
    try {
      final saved = await source.cache.readDocument(indexersDocument);
      final indexers = saved == null ? null : decodeIndexers(saved.value);
      return indexers == null
          ? null
          : Cached(indexers, fetchedAt: saved!.fetchedAt);
    } on Object {
      return null;
    }
  }
}
