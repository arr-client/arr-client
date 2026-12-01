/// The titles the discover screen lists, and how their requests stand. A list
/// says only whether a title is there; its requests are read from the title's
/// own record.
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'seerr_source.dart';
import 'title_news.dart';

/// What is listed: the titles matching [term], or else those of [category].
typedef DiscoverQuery = ({DiscoveryCategory category, String term});

/// What has been read of one title of the list.
final class TitleRead {
  /// Creates a [TitleRead].
  const TitleRead({
    this.title,
    this.reading = false,
    this.failure,
    this.sending = false,
  });

  /// As last read; null before a read has succeeded.
  final DiscoveryTitle? title;

  /// Whether a read is under way.
  final bool reading;

  /// Why the newest read failed.
  final ServiceFailure? failure;

  /// Whether a request for the title is on its way.
  final bool sending;
}

/// What is known of the list asked for.
final class DiscoverState {
  /// Creates a [DiscoverState].
  const DiscoverState({
    required this.query,
    required this.listing,
    this.items,
    this.page = 0,
    this.hasMore = false,
    this.fetchedAt,
    this.failure,
    this.loading = false,
    this.loadingMore = false,
    this.moreFailure,
    this.reads = const {},
  });

  /// What was asked for.
  final DiscoverQuery query;

  /// Stands for the list of [query]: its place is kept under it.
  final Object listing;

  /// Null until a read has succeeded.
  final List<DiscoveryTitle>? items;

  /// The last page read.
  final int page;

  /// Whether another page follows.
  final bool hasMore;

  /// When the first page was read.
  final DateTime? fetchedAt;

  /// Why the first page could not be read.
  final ServiceFailure? failure;

  /// Whether the first page is being read.
  final bool loading;

  /// Whether a further page is being read.
  final bool loadingMore;

  /// Why a further page could not be read.
  final ServiceFailure? moreFailure;

  /// The titles read one by one since the list was.
  final Map<DiscoveryRef, TitleRead> reads;

  /// This list with what is given changed. The failures and the flags are not
  /// carried over.
  DiscoverState _with({
    List<DiscoveryTitle>? items,
    int? page,
    bool? hasMore,
    DateTime? fetchedAt,
    ServiceFailure? failure,
    bool loading = false,
    bool loadingMore = false,
    ServiceFailure? moreFailure,
    Map<DiscoveryRef, TitleRead>? reads,
  }) => DiscoverState(
    query: query,
    listing: listing,
    items: items ?? this.items,
    page: page ?? this.page,
    hasMore: hasMore ?? this.hasMore,
    fetchedAt: fetchedAt ?? this.fetchedAt,
    failure: failure,
    loading: loading,
    loadingMore: loadingMore,
    moreFailure: moreFailure,
    reads: reads ?? this.reads,
  );
}

/// The list of one instance, while its screen is open.
final discoverProvider = NotifierProvider.autoDispose
    .family<DiscoverController, DiscoverState, SeerrSource>(
      DiscoverController.new,
    );

/// Reads the list asked for, a page at a time, and its titles one by one, as
/// they are shown, and again once a request for one has been answered. Only the
/// newest read of the list, and of each title, is believed.
final class DiscoverController extends Notifier<DiscoverState> {
  /// For [source].
  DiscoverController(this.source);

  /// What is browsed.
  final SeerrSource source;

  // Counts the reads of a first page.
  var _load = 0;

  // The newest read of each title of this list that has been read.
  final _newest = <DiscoveryRef, int>{};
  var _reads = 0;

  // The variants of each title whose request is on its way.
  final _sending = <DiscoveryRef, Set<bool>>{};

  @override
  DiscoverState build() {
    ref.listen(readTitleProvider(source), (_, title) {
      if (title != null) _opened(title);
    });
    final sends = source.requests.sends.listen(_sent);
    ref.onDispose(() => unawaited(sends.cancel()));
    // Not at once: there is no state to change until this returns.
    Future.microtask(refresh);
    return DiscoverState(
      query: (category: DiscoveryCategory.trending, term: ''),
      listing: Object(),
      loading: true,
    );
  }

  /// Lists what [query] names. What is listed already is left as it is.
  Future<void> show(DiscoverQuery query) async {
    if (query == state.query) return;
    state = DiscoverState(
      query: query,
      listing: Object(),
      loading: true,
      reads: _dropReads(),
    );
    await refresh();
  }

  /// Reads the first page again; what was read stays until the server answers.
  Future<void> refresh() async {
    if (!ref.mounted) return;
    final load = ++_load;
    state = state._with(loading: true);
    final answer = await _read(1);
    if (!ref.mounted || load != _load) return;
    state = switch (answer) {
      Ok(:final value) => state._with(
        items: List.unmodifiable(value.items),
        page: value.page,
        hasMore: value.hasMore,
        fetchedAt: DateTime.now(),
        reads: _dropReads(),
      ),
      Err(:final error) => state._with(failure: error),
    };
  }

  /// Reads the next page, if there is one and none is being read.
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
        // The pages of a changing list can overlap.
        final seen = {for (final title in items) _refOf(title)};
        state = state._with(
          items: List.unmodifiable([
            ...items,
            for (final title in value.items)
              if (seen.add(_refOf(title))) title,
          ]),
          page: value.page,
          hasMore: value.hasMore,
          failure: state.failure,
        );
      case Err(:final error):
        state = state._with(failure: state.failure, moreFailure: error);
    }
  }

  /// Reads [wanted] unless that has been done, or is under way, for this list.
  void readOnce(DiscoveryRef wanted) {
    if (ref.mounted && !_newest.containsKey(wanted)) unawaited(read(wanted));
  }

  /// Reads [wanted] again; what was read before stays meanwhile.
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

  // The title's own page has just read it, which is newer than a read under way.
  void _opened(DiscoveryTitle title) {
    final wanted = _refOf(title);
    if (!_lists(wanted)) return;
    _newest[wanted] = ++_reads;
    _put(wanted, title: title);
  }

  // A request has left or been answered.
  void _sent(RequestSend send) {
    if (!ref.mounted) return;
    final wanted = send.title;
    if (send.sending) {
      (_sending[wanted] ??= {}).add(send.is4k);
    } else {
      final variants = _sending[wanted]?..remove(send.is4k);
      if (variants != null && variants.isEmpty) _sending.remove(wanted);
      // Whatever the answer, the title may now have a request.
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

  // Another list is read anew; what is on its way is still shown as that.
  Map<DiscoveryRef, TitleRead> _dropReads() {
    _newest.clear();
    return Map.unmodifiable({
      for (final wanted in _sending.keys)
        wanted: const TitleRead(sending: true),
    });
  }

  ServiceResult<ResultPage<DiscoveryTitle>> _read(int page) {
    final (:category, :term) = state.query;
    return source.guard(
      () => term.isEmpty
          ? source.discovery.discover(category, page: page)
          : source.discovery.search(term, page: page),
    );
  }

  static DiscoveryRef _refOf(DiscoveryTitle title) =>
      DiscoveryRef(mediaType: title.mediaType, tmdbId: title.tmdbId);
}
