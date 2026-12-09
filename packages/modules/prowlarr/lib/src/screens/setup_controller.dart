library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../models/setup_records.dart';
import 'prowlarr_source.dart';

typedef _Reader<T> = ServiceResult<T> Function(ProwlarrSource source);

final applicationsProvider = NotifierProvider.autoDispose
    .family<
      SetupController<List<SyncedApplication>>,
      ViewState<List<SyncedApplication>>,
      ProwlarrSource
    >((source) => SetupController(source, (read) => read.setup.applications()));

final downloadClientsProvider = NotifierProvider.autoDispose
    .family<
      SetupController<List<ProwlarrDownloadClient>>,
      ViewState<List<ProwlarrDownloadClient>>,
      ProwlarrSource
    >(
      (source) =>
          SetupController(source, (read) => read.setup.downloadClients()),
    );

final tagsProvider = NotifierProvider.autoDispose
    .family<
      SetupController<List<ProwlarrTag>>,
      ViewState<List<ProwlarrTag>>,
      ProwlarrSource
    >((source) => SetupController(source, (read) => read.setup.tags()));

final applicationProblemsProvider = NotifierProvider.autoDispose
    .family<
      SetupController<List<ApplicationProblem>>,
      ViewState<List<ApplicationProblem>>,
      ProwlarrSource
    >(
      (source) =>
          SetupController(source, (read) => read.setup.applicationProblems()),
    );

final class SetupController<T> extends Notifier<ViewState<T>> {
  SetupController(this.source, this._read);

  final ProwlarrSource source;

  final _Reader<T> _read;

  DateTime _fetchedAt = DateTime.now();
  Future<void>? _loading;

  @override
  ViewState<T> build() {
    _loading = Future.microtask(_fetch);
    return ViewLoading<T>();
  }

  Future<void> refresh() {
    if (_loading case final loading?) return loading;
    switch (state) {
      case ViewData<T>(:final value, staleness: Staleness()):
        state = ViewData(value, staleness: Staleness(fetchedAt: _fetchedAt));
      case ViewError<T>():
        state = ViewLoading<T>();
      case ViewData<T>() || ViewLoading<T>():
        break;
    }
    return _loading = _fetch();
  }

  Future<void> _fetch() async {
    if (!ref.mounted) return;
    final answer = await source.guard(() => _read(source));
    if (!ref.mounted) return;
    _loading = null;
    switch (answer) {
      case Ok(:final value):
        _fetchedAt = DateTime.now();
        state = ViewData(value);
      case Err(:final error):
        state = switch (state) {
          ViewData<T>(:final value) => ViewData(
            value,
            staleness: Staleness(fetchedAt: _fetchedAt, failure: error),
          ),
          ViewLoading<T>() || ViewError<T>() => ViewError<T>(error),
        };
    }
  }
}
