library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../adapters/extras.dart';
import 'seerr_source.dart';

abstract class ReadController<T> extends Notifier<ViewState<T>> {
  SeerrSource get source;

  ServiceResult<T> read();

  DateTime _fetchedAt = DateTime.now();

  @override
  ViewState<T> build() {
    Future.microtask(refresh);
    return ViewLoading<T>();
  }

  Future<void> refresh() async {
    if (!ref.mounted) return;
    final before = state;
    if (before is ViewError<T>) state = ViewLoading<T>();
    final answer = await source.guard(read);
    if (!ref.mounted) return;
    switch (answer) {
      case Ok(:final value):
        _fetchedAt = DateTime.now();
        state = ViewData(value);
      case Err(:final error):
        state = switch (before) {
          ViewData<T>(:final value) => ViewData(
            value,
            staleness: Staleness(fetchedAt: _fetchedAt, failure: error),
          ),
          ViewLoading<T>() || ViewError<T>() => ViewError<T>(error),
        };
    }
  }
}

final class PersonPage {
  const PersonPage({required this.detail, this.credits, this.creditsFailure});

  final PersonDetail detail;

  final PersonCredits? credits;

  final ServiceFailure? creditsFailure;
}

typedef PersonKey = (SeerrSource, int);

final personProvider = NotifierProvider.autoDispose
    .family<PersonController, ViewState<PersonPage>, PersonKey>(
      PersonController.new,
    );

final class PersonController extends ReadController<PersonPage> {
  PersonController(this.key);

  final PersonKey key;

  @override
  SeerrSource get source => key.$1;

  @override
  ServiceResult<PersonPage> read() async {
    final (detail, credits) = await (
      source.guard(() => source.titles.person(key.$2)),
      source.guard(() => source.titles.credits(key.$2)),
    ).wait;
    return switch ((detail, credits)) {
      (Err(:final error), _) => Err(error),
      (Ok(value: final detail), Ok(value: final credits)) => Ok(
        PersonPage(detail: detail, credits: credits),
      ),
      (Ok(value: final detail), Err(:final error)) => switch (state) {
        ViewData<PersonPage>(:final value) when value.credits != null => Err(
          error,
        ),
        _ => Ok(PersonPage(detail: detail, creditsFailure: error)),
      },
    };
  }
}

typedef CollectionKey = (SeerrSource, int);

final collectionProvider = NotifierProvider.autoDispose
    .family<CollectionController, ViewState<TitleCollection>, CollectionKey>(
      CollectionController.new,
    );

final class CollectionController extends ReadController<TitleCollection> {
  CollectionController(this.key);

  final CollectionKey key;

  @override
  SeerrSource get source => key.$1;

  @override
  ServiceResult<TitleCollection> read() => source.titles.collection(key.$2);
}

enum ShelfKind { similar, recommended }

typedef RailsKey = (SeerrSource, DiscoveryRef);

final railsRefreshProvider = NotifierProvider.autoDispose
    .family<RailsRefresh, int, RailsKey>(RailsRefresh.new);

final class RailsRefresh extends Notifier<int> {
  RailsRefresh(this.key);

  final RailsKey key;

  @override
  int build() => 0;

  void again() => state++;
}

typedef ShelfKey = (SeerrSource, DiscoveryRef, ShelfKind);

final class ShelfState {
  const ShelfState({
    this.items,
    this.page = 0,
    this.hasMore = false,
    this.loading = true,
    this.loadingMore = false,
    this.failure,
    this.moreFailure,
  });

  final List<DiscoveryTitle>? items;

  final int page;

  final bool hasMore;

  final bool loading;

  final bool loadingMore;

  final ServiceFailure? failure;

  final ServiceFailure? moreFailure;
}

final shelfProvider = NotifierProvider.autoDispose
    .family<ShelfController, ShelfState, ShelfKey>(ShelfController.new);

final class ShelfController extends Notifier<ShelfState> {
  ShelfController(this.key);

  final ShelfKey key;

  @override
  ShelfState build() {
    Future.microtask(refresh);
    return const ShelfState();
  }

  ServiceResult<ResultPage<DiscoveryTitle>> _read(int page) {
    final (source, ref, kind) = key;
    return source.guard(
      () => switch (kind) {
        ShelfKind.similar => source.titles.similar(ref, page: page),
        ShelfKind.recommended => source.discovery.related(ref, page: page),
      },
    );
  }

  Future<void> refresh() async {
    if (!ref.mounted) return;
    final items = state.items;
    state = ShelfState(items: items, page: state.page, hasMore: state.hasMore);
    final answer = await _read(1);
    if (!ref.mounted) return;
    state = switch (answer) {
      Ok(:final value) => ShelfState(
        items: List.unmodifiable(value.items),
        page: value.page,
        hasMore: value.hasMore,
        loading: false,
      ),
      Err(:final error) => ShelfState(
        items: items,
        page: state.page,
        hasMore: state.hasMore,
        loading: false,
        failure: error,
      ),
    };
  }

  Future<void> more() async {
    final before = state;
    final items = before.items;
    if (items == null || !before.hasMore || before.loading) return;
    if (before.loadingMore) return;
    state = ShelfState(
      items: items,
      page: before.page,
      hasMore: true,
      loading: false,
      loadingMore: true,
    );
    final answer = await _read(before.page + 1);
    if (!ref.mounted) return;
    state = switch (answer) {
      Ok(:final value) => ShelfState(
        items: List.unmodifiable([...items, ..._fresh(items, value.items)]),
        page: value.page,
        hasMore: value.hasMore,
        loading: false,
      ),
      Err(:final error) => ShelfState(
        items: items,
        page: before.page,
        hasMore: true,
        loading: false,
        moreFailure: error,
      ),
    };
  }

  static List<DiscoveryTitle> _fresh(
    List<DiscoveryTitle> seen,
    List<DiscoveryTitle> more,
  ) {
    final known = {for (final title in seen) (title.mediaType, title.tmdbId)};
    return [
      for (final title in more)
        if (known.add((title.mediaType, title.tmdbId))) title,
    ];
  }
}
