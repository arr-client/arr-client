import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../adapters/collections.dart';
import '../adapters/files.dart';

final class MovieDetailSource {
  const MovieDetailSource({
    required this.instance,
    required this.movieId,
    required this.library,
    required this.history,
    required this.commands,
    required this.files,
    required this.collections,
  });

  final InstanceContext instance;

  final int movieId;

  final LibraryProvider library;

  final HistoryProvider history;

  final CommandProvider commands;

  final RadarrFiles files;

  final RadarrCollections collections;

  ItemRef get item => ItemRef(
    instanceId: instance.instance.id,
    kind: MediaKind.movie,
    remoteId: movieId,
  );

  bool get reportsLastSearch =>
      versionAtLeast(instance.instance.detectedVersion, 7);

  @override
  bool operator ==(Object other) =>
      other is MovieDetailSource &&
      identical(other.instance, instance) &&
      other.movieId == movieId;

  @override
  int get hashCode => Object.hash(identityHashCode(instance), movieId);
}

final class MovieDetailState {
  const MovieDetailState({
    this.movie = const ViewLoading(),
    this.files = const ViewLoading(),
    this.credits = const ViewLoading(),
    this.history = const ViewLoading(),
    this.options = const ViewLoading(),
  });

  final ViewState<Movie> movie;

  final ViewState<List<MediaFile>> files;

  final ViewState<List<Credit>> credits;

  final ViewState<ResultPage<HistoryEvent>> history;

  final ViewState<List<ServerOption>> options;

  MovieDetailState copyWith({
    ViewState<Movie>? movie,
    ViewState<List<MediaFile>>? files,
    ViewState<List<Credit>>? credits,
    ViewState<ResultPage<HistoryEvent>>? history,
    ViewState<List<ServerOption>>? options,
  }) => MovieDetailState(
    movie: movie ?? this.movie,
    files: files ?? this.files,
    credits: credits ?? this.credits,
    history: history ?? this.history,
    options: options ?? this.options,
  );
}

final movieDetailProvider = NotifierProvider.autoDispose
    .family<MovieDetailController, MovieDetailState, MovieDetailSource>(
      MovieDetailController.new,
    );

class MovieDetailController extends Notifier<MovieDetailState> {
  MovieDetailController(this.source);

  final MovieDetailSource source;

  var _load = 0;

  DateTime? _fetchedAt;

  @override
  MovieDetailState build() {
    _load = 0;
    _fetchedAt = null;
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(_open());
    });
    return const MovieDetailState();
  }

  Future<void> _open() async {
    final cached = await source.library.cachedItem(source.item);
    if (!ref.mounted) return;
    if (cached case Ok(
      value: Cached(value: final Movie movie, :final fetchedAt),
    )) {
      _fetchedAt = fetchedAt;
      state = state.copyWith(
        movie: ViewData(movie, staleness: Staleness(fetchedAt: fetchedAt)),
      );
    }
    final options = await source.library.cachedOptions();
    if (!ref.mounted) return;
    if (options case Ok(value: Cached(:final value, :final fetchedAt))) {
      state = state.copyWith(
        options: ViewData(value, staleness: Staleness(fetchedAt: fetchedAt)),
      );
    }
    await refresh();
  }

  Future<void> refresh() async {
    if (!ref.mounted) return;
    final load = ++_load;
    bool current() => ref.mounted && load == _load;

    state = MovieDetailState(
      movie: _retrying(state.movie),
      files: _retrying(state.files),
      credits: _retrying(state.credits),
      history: _retrying(state.history),
      options: _retrying(state.options),
    );

    await Future.wait([
      _movie(current),
      _files(),
      _credits(),
      _history(),
      _options(),
    ]);
  }

  Future<void> retryCredits() {
    state = state.copyWith(credits: _retrying(state.credits));
    return _credits();
  }

  Future<void> retryHistory() {
    state = state.copyWith(history: _retrying(state.history));
    return _history();
  }

  Future<void> retryOptions() {
    state = state.copyWith(options: _retrying(state.options));
    return _options();
  }

  Future<void> _files() => _part(
    () => source.library.files(source.item),
    () => state.files,
    (next) => state.copyWith(files: next),
  );

  Future<void> _credits() => _part(
    () => source.library.credits(source.item),
    () => state.credits,
    (next) => state.copyWith(credits: next),
  );

  Future<void> _history() => _part(
    () => source.history.history(target: MediaTarget(source.item)),
    () => state.history,
    (next) => state.copyWith(history: next),
  );

  Future<void> _options() => _part(
    source.library.options,
    () => state.options,
    (next) => state.copyWith(options: next),
  );

  Future<void> _part<T>(
    ServiceResult<T> Function() read,
    ViewState<T> Function() shown,
    MovieDetailState Function(ViewState<T> next) put,
  ) async {
    final load = _load;
    final result = await read();
    if (ref.mounted && load == _load) state = put(_after(result, shown()));
  }

  Future<void> _movie(bool Function() current) async {
    final result = switch (await source.library.item(source.item)) {
      Ok(value: final Movie movie) => Ok<Movie, ServiceFailure>(movie),
      Ok() => const Err<Movie, ServiceFailure>(MalformedResponse()),
      Err(:final error) => Err<Movie, ServiceFailure>(error),
    };
    if (!current()) return;
    final next = _after(result, state.movie);
    if (result is Ok) _fetchedAt = DateTime.now().toUtc();
    state = state.copyWith(movie: next);
  }

  ViewState<T> _after<T>(
    Result<T, ServiceFailure> result,
    ViewState<T> shown,
  ) => switch (result) {
    Ok(:final value) => ViewData(value),
    Err(:final error) => switch (shown) {
      ViewData(:final value) => ViewData(
        value,
        staleness: Staleness(
          fetchedAt: _fetchedAt ?? DateTime.now().toUtc(),
          failure: error,
        ),
      ),
      _ => ViewError(error),
    },
  };

  static ViewState<T> _retrying<T>(ViewState<T> state) => switch (state) {
    ViewError() => const ViewLoading(),
    ViewData(:final value, :final staleness?) => ViewData(
      value,
      staleness: Staleness(fetchedAt: staleness.fetchedAt),
    ),
    ViewLoading() || ViewData() => state,
  };
}
