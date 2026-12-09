library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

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

typedef SearchQuery = ({String term, SearchFilters filters});

final class SearchState {
  const SearchState({
    this.query,
    this.listing,
    this.results,
    this.fetchedAt,
    this.failure,
    this.searching = false,
  });

  final SearchQuery? query;

  final Object? listing;

  final List<Release>? results;

  final DateTime? fetchedAt;

  final ServiceFailure? failure;

  final bool searching;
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
      ),
    );
    if (!ref.mounted || search != _search) return;
    state = switch (answer) {
      Ok(:final value) => SearchState(
        query: query,
        listing: listing,
        results: List.unmodifiable(value),
        fetchedAt: DateTime.now(),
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

  Future<void> retry() async {
    if (state.query case final query?) await search(query);
  }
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
