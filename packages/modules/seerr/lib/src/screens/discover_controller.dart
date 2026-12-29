library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../adapters/extras.dart';
import 'seerr_source.dart';
import 'title_news.dart';

typedef DiscoverQuery = ({
  DiscoveryCategory category,
  String term,
  DiscoveryMediaType? mediaType,
  DiscoveryFacet? facet,
});

typedef FacetStart = ({DiscoveryMediaType mediaType, DiscoveryFacet facet});

typedef DiscoverScope = ({
  SeerrSource source,
  FacetStart? start,
  DiscoveryCategory? category,
});

DiscoverQuery categoryQuery(DiscoveryCategory category, {String term = ''}) =>
    (category: category, term: term, mediaType: null, facet: null);

DiscoverQuery facetQuery(DiscoveryMediaType mediaType, DiscoveryFacet facet) =>
    (
      category: DiscoveryCategory.trending,
      term: '',
      mediaType: mediaType,
      facet: facet,
    );

final class GenreList {
  const GenreList({this.facets, this.reading = false, this.failure});

  final List<DiscoveryFacet>? facets;

  final bool reading;

  final ServiceFailure? failure;
}

final class TitleRead {
  const TitleRead({
    this.title,
    this.reading = false,
    this.failure,
    this.sending = false,
  });

  final DiscoveryTitle? title;

  final bool reading;

  final ServiceFailure? failure;

  final bool sending;
}

final class DiscoverState {
  const DiscoverState({
    required this.query,
    required this.listing,
    this.items,
    this.people = const [],
    this.page = 0,
    this.hasMore = false,
    this.fetchedAt,
    this.failure,
    this.loading = false,
    this.loadingMore = false,
    this.moreFailure,
    this.reads = const {},
    this.rules,
    this.hide,
    this.genres = const {},
    this.genreLists = const {},
    this.genresOpen = false,
  });

  final DiscoverQuery query;

  final Object listing;

  final List<DiscoveryTitle>? items;

  final List<PersonHit> people;

  final int page;

  final bool hasMore;

  final DateTime? fetchedAt;

  final ServiceFailure? failure;

  final bool loading;

  final bool loadingMore;

  final ServiceFailure? moreFailure;

  final Map<DiscoveryRef, TitleRead> reads;

  final HideRules? rules;

  final bool? hide;

  final Map<DiscoveryMediaType, Map<int, String>> genres;

  final Map<DiscoveryMediaType, GenreList> genreLists;

  final bool genresOpen;

  bool get upcoming =>
      query.term.isEmpty &&
      query.facet == null &&
      (query.category == DiscoveryCategory.upcomingMovies ||
          query.category == DiscoveryCategory.upcomingSeries);

  bool get hiding => hide ?? rules?.any ?? false;

  bool get filters => hiding && rules != null && query.term.isEmpty;

  List<DiscoveryTitle>? get shown => switch (items) {
    final items? when filters => [
      for (final title in items)
        if (!rules!.hides(title)) title,
    ],
    final items => items,
  };

  int get hiddenCount => (items?.length ?? 0) - (shown?.length ?? 0);

  DiscoverState _with({
    List<DiscoveryTitle>? items,
    List<PersonHit>? people,
    int? page,
    bool? hasMore,
    DateTime? fetchedAt,
    ServiceFailure? failure,
    bool loading = false,
    bool loadingMore = false,
    ServiceFailure? moreFailure,
    Map<DiscoveryRef, TitleRead>? reads,
    HideRules? rules,
    bool? hide,
    Map<DiscoveryMediaType, Map<int, String>>? genres,
    Map<DiscoveryMediaType, GenreList>? genreLists,
    bool? genresOpen,
  }) => DiscoverState(
    query: query,
    listing: listing,
    items: items ?? this.items,
    people: people ?? this.people,
    page: page ?? this.page,
    hasMore: hasMore ?? this.hasMore,
    fetchedAt: fetchedAt ?? this.fetchedAt,
    failure: failure,
    loading: loading,
    loadingMore: loadingMore,
    moreFailure: moreFailure,
    reads: reads ?? this.reads,
    rules: rules ?? this.rules,
    hide: hide ?? this.hide,
    genres: genres ?? this.genres,
    genreLists: genreLists ?? this.genreLists,
    genresOpen: genresOpen ?? this.genresOpen,
  );
}

final discoverClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

final discoverProvider = NotifierProvider.autoDispose
    .family<DiscoverController, DiscoverState, DiscoverScope>(
      DiscoverController.new,
    );

final class DiscoverController extends Notifier<DiscoverState> {
  DiscoverController(this.scope);

  final DiscoverScope scope;

  SeerrSource get source => scope.source;

  var _load = 0;

  final _newest = <DiscoveryRef, int>{};
  var _reads = 0;

  final _genresAsked = <DiscoveryMediaType>{};

  final _sending = <DiscoveryRef, Set<bool>>{};

  @override
  DiscoverState build() {
    ref.listen(readTitleProvider(source), (_, title) {
      if (title != null) _opened(title);
    });
    final sends = source.requests.sends.listen(_sent);
    ref.onDispose(() => unawaited(sends.cancel()));
    Future.microtask(refresh);
    final start = scope.start;
    return DiscoverState(
      query: start == null
          ? categoryQuery(scope.category ?? DiscoveryCategory.trending)
          : facetQuery(start.mediaType, start.facet),
      listing: Object(),
      loading: true,
    );
  }

  Future<void> show(DiscoverQuery query) async {
    if (query == state.query) return;
    state = DiscoverState(
      query: query,
      listing: Object(),
      loading: true,
      reads: _dropReads(),
      rules: state.rules,
      hide: state.hide,
      genres: state.genres,
      genreLists: state.genreLists,
      genresOpen: state.genresOpen,
    );
    await refresh();
  }

  Future<void> toggleGenres() async {
    final open = !state.genresOpen;
    _keep(genresOpen: open);
    if (open) await _readGenreLists();
  }

  Future<void> retryGenres(DiscoveryMediaType type) async {
    if (state.genreLists[type]?.reading ?? false) return;
    await _readGenres(type, visible: true);
  }

  Future<void> _readGenreLists() async {
    for (final type in DiscoveryMediaType.values) {
      if (!ref.mounted || !state.genresOpen) return;
      final known = state.genreLists[type];
      if (known?.facets != null || (known?.reading ?? false)) continue;
      await _readGenres(type, visible: true);
    }
  }

  void _keep({
    Map<DiscoveryMediaType, Map<int, String>>? genres,
    Map<DiscoveryMediaType, GenreList>? genreLists,
    bool? genresOpen,
  }) {
    state = state._with(
      genres: genres,
      genreLists: genreLists,
      genresOpen: genresOpen,
      failure: state.failure,
      loading: state.loading,
      loadingMore: state.loadingMore,
      moreFailure: state.moreFailure,
    );
  }

  Future<void> _readGenres(
    DiscoveryMediaType type, {
    required bool visible,
  }) async {
    if (visible) {
      _keep(
        genreLists: {
          ...state.genreLists,
          type: GenreList(
            facets: state.genreLists[type]?.facets,
            reading: true,
          ),
        },
      );
    }
    final answer = await source.guard(() => source.discovery.genres(type));
    if (!ref.mounted) return;
    switch (answer) {
      case Ok(:final value):
        _keep(
          genres: {
            ...state.genres,
            type: {for (final genre in value) genre.id: genre.name},
          },
          genreLists: {
            ...state.genreLists,
            type: GenreList(facets: List.unmodifiable(value)),
          },
        );
      case Err(:final error):
        _genresAsked.remove(type);
        if (visible) {
          _keep(
            genreLists: {
              ...state.genreLists,
              type: GenreList(failure: error),
            },
          );
        }
    }
  }

  void hideListed({required bool hide}) => state = state._with(
    hide: hide,
    failure: state.failure,
    loading: state.loading,
    loadingMore: state.loadingMore,
    moreFailure: state.moreFailure,
  );

  Future<void> refresh() async {
    if (!ref.mounted) return;
    final load = ++_load;
    state = state._with(loading: true);
    final (rules, answer) = await (
      source.guard(source.titles.hiding),
      _read(1),
    ).wait;
    if (!ref.mounted || load != _load) return;
    final known = switch (rules) {
      Ok(:final value) => value,
      Err() => null,
    };
    state = switch (answer) {
      Ok(:final value) => state._with(
        items: List.unmodifiable(value.titles.items),
        page: value.titles.page,
        hasMore: value.titles.hasMore,
        people: List.unmodifiable(value.people),
        fetchedAt: DateTime.now(),
        reads: _dropReads(),
        rules: known,
      ),
      Err(:final error) => state._with(failure: error, rules: known),
    };
    if (answer case Ok()) {
      unawaited(_nameGenres());
    }
  }

  Future<void> _nameGenres() async {
    final wanted = {
      for (final title in state.items ?? const <DiscoveryTitle>[])
        title.mediaType,
    }.difference(_genresAsked);
    _genresAsked.addAll(wanted);
    await Future.wait([
      for (final type in wanted)
        if (state.genreLists[type]?.facets == null)
          _readGenres(type, visible: false),
    ]);
  }

  Future<void> more() async {
    final before = state;
    if (before.items == null ||
        !before.hasMore ||
        before.loading ||
        before.loadingMore) {
      return;
    }
    final load = _load;
    state = before._with(failure: before.failure, loadingMore: true);
    final answer = await _read(before.page + 1);
    if (!ref.mounted || load != _load) return;
    final items = state.items!;
    switch (answer) {
      case Ok(:final value):
        final seen = {for (final title in items) _refOf(title)};
        state = state._with(
          items: List.unmodifiable([
            ...items,
            for (final title in value.titles.items)
              if (seen.add(_refOf(title))) title,
          ]),
          page: value.titles.page,
          hasMore: value.titles.hasMore,
          failure: state.failure,
        );
        unawaited(_nameGenres());
      case Err(:final error):
        state = state._with(failure: state.failure, moreFailure: error);
    }
  }

  void readOnce(DiscoveryRef wanted) {
    if (ref.mounted && !_newest.containsKey(wanted)) unawaited(read(wanted));
  }

  Future<void> read(DiscoveryRef wanted) async {
    if (!ref.mounted) return;
    final number = _newest[wanted] = ++_reads;
    final before = state.reads[wanted]?.title;
    _put(wanted, title: before, reading: true);
    final answer = await source.guard(() => source.discovery.detail(wanted));
    if (!ref.mounted || _newest[wanted] != number) return;
    switch (answer) {
      case Ok(:final value):
        _put(wanted, title: value);
      case Err(:final error):
        _put(wanted, title: before, failure: error);
    }
  }

  void _opened(DiscoveryTitle title) {
    final wanted = _refOf(title);
    if (!_lists(wanted)) return;
    _newest[wanted] = ++_reads;
    _put(wanted, title: title);
  }

  void _sent(RequestSend send) {
    if (!ref.mounted) return;
    final wanted = send.title;
    if (send.sending) {
      (_sending[wanted] ??= {}).add(send.is4k);
    } else {
      final variants = _sending[wanted]?..remove(send.is4k);
      if (variants != null && variants.isEmpty) _sending.remove(wanted);
      if (_lists(wanted)) {
        unawaited(read(wanted));
        return;
      }
    }
    final before = state.reads[wanted];
    _put(
      wanted,
      title: before?.title,
      reading: before?.reading ?? false,
      failure: before?.failure,
    );
  }

  bool _lists(DiscoveryRef wanted) =>
      state.items?.any((item) => _refOf(item) == wanted) ?? false;

  void _put(
    DiscoveryRef wanted, {
    DiscoveryTitle? title,
    bool reading = false,
    ServiceFailure? failure,
  }) {
    state = state._with(
      reads: Map.unmodifiable({
        ...state.reads,
        wanted: TitleRead(
          title: title,
          reading: reading,
          failure: failure,
          sending: _sending.containsKey(wanted),
        ),
      }),
      failure: state.failure,
      loading: state.loading,
      loadingMore: state.loadingMore,
      moreFailure: state.moreFailure,
    );
  }

  Map<DiscoveryRef, TitleRead> _dropReads() {
    _newest.clear();
    return Map.unmodifiable({
      for (final wanted in _sending.keys)
        wanted: const TitleRead(sending: true),
    });
  }

  ServiceResult<DiscoverySearch> _read(int page) {
    final (:category, :term, :mediaType, :facet) = state.query;
    return source.guard(
      () => switch ((term, mediaType, facet)) {
        ('', final type?, final chosen?) => _titlesOnly(
          source.discovery.browse(type, chosen, page: page),
        ),
        ('', _, _) => _titlesOnly(
          source.discovery.discover(category, page: page),
        ),
        _ => _search(term, page),
      },
    );
  }

  ServiceResult<DiscoverySearch> _search(String term, int page) {
    final discovery = source.discovery;
    if ((discovery as Object) case final PeopleSearch people) {
      return people.searchWithPeople(term, page: page);
    }
    return _titlesOnly(discovery.search(term, page: page));
  }

  ServiceResult<DiscoverySearch> _titlesOnly(
    ServiceResult<ResultPage<DiscoveryTitle>> read,
  ) async => switch (await read) {
    Err(:final error) => Err(error),
    Ok(:final value) => Ok(DiscoverySearch(titles: value)),
  };

  static DiscoveryRef _refOf(DiscoveryTitle title) =>
      DiscoveryRef(mediaType: title.mediaType, tmdbId: title.tmdbId);
}
