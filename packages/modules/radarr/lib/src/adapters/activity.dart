import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/radarr_api.dart';

final class RadarrHistoryAdapter implements HistoryControls {
  RadarrHistoryAdapter(this._api);

  final RadarrApi _api;

  @override
  List<HistoryEventType> get kinds => historyFilterKinds;

  @override
  ServiceResult<ResultPage<HistoryEvent>> history({
    MediaTarget? target,
    int page = 1,
    bool withEpisodes = false,
  }) async {
    if (target == null) return _api.historyPage(page: page);
    if (page != 1) {
      return Ok(ResultPage(items: const [], page: page, hasMore: false));
    }
    return switch (await _api.movieHistory(target.item.remoteId)) {
      Ok(:final value) => Ok(
        ResultPage(items: value, page: page, hasMore: false),
      ),
      Err(:final error) => Err(error),
    };
  }

  @override
  ServiceResult<ResultPage<HistoryEvent>> historyFiltered(
    HistoryFilter filter, {
    int page = 1,
    bool withEpisodes = false,
  }) async =>
      filter.series.isNotEmpty ||
          (filter.eventType != null && !kinds.contains(filter.eventType))
      ? Ok(ResultPage(items: const [], page: page, hasMore: false))
      : _api.historyPage(page: page, filter: filter);

  @override
  ServiceResult<ResultPage<BlocklistEntry>> blocklistFiltered(
    BlocklistFilter filter, {
    int page = 1,
  }) async => filter.series.isNotEmpty
      ? Ok(ResultPage(items: const [], page: page, hasMore: false))
      : _api.blocklistFiltered(filter, page: page);

  @override
  ServiceResult<HistoryChoices> choices() => _api.historyChoices();

  @override
  ServiceResult<void> markFailed(int eventId) =>
      _api.shared.markFailed(eventId);

  @override
  ServiceResult<List<HistoryEvent>> eventsSince(DateTime since) =>
      _api.shared.eventsSince(since);

  @override
  ServiceResult<List<HistoryEvent>> importsSince(DateTime since) =>
      _api.shared.importsSince(since);

  @override
  ServiceResult<ResultPage<BlocklistEntry>> blocklist({int page = 1}) =>
      _api.shared.blocklist(page: page);

  @override
  ServiceResult<void> unblock(List<int> entryIds) =>
      _api.shared.unblock(entryIds);
}

final class RadarrQueueAdapter implements QueueProvider {
  RadarrQueueAdapter(this._api);

  final RadarrApi _api;

  @override
  ServiceResult<List<QueueItem>> queue({bool withEpisodes = false}) =>
      _api.queue();

  @override
  ServiceResult<void> remove(int queueId, RemoveOptions options) =>
      _api.shared.remove(queueId, options);

  @override
  ServiceResult<void> removeMany(List<int> queueIds, RemoveOptions options) =>
      _api.shared.removeMany(queueIds, options);

  @override
  ServiceResult<void> grabNow(int queueId) => _api.shared.grabNow(queueId);

  @override
  ServiceResult<List<ManualImportCandidate>> importCandidates(QueueItem item) =>
      _api.shared.importCandidates(item, mapping: _importMapping);

  @override
  ServiceResult<ImportChoices> importChoices() => _api.shared.importChoices();

  @override
  ServiceResult<ImportRelease?> importRelease(
    ManualImportCandidate candidate,
  ) async => const Ok(null);

  @override
  bool canImport(List<ManualImportCandidate> candidates) =>
      candidates.isNotEmpty && _allHaveMovies(candidates);

  @override
  ServiceResult<List<ManualImportCandidate>> reprocess(
    List<ManualImportCandidate> candidates,
  ) async => _allHaveMovies(candidates)
      ? await _api.shared.reprocess(candidates, mapping: _importMapping)
      : const Err(Validation([]));

  @override
  ServiceResult<Command> importFiles(
    List<ManualImportCandidate> candidates,
  ) async => _allHaveMovies(candidates)
      ? await _api.shared.importFiles(candidates, mapping: _importMapping)
      : const Err(Validation([]));

  static bool _allHaveMovies(List<ManualImportCandidate> candidates) =>
      candidates.every((candidate) => candidate.matchedRef != null);

  ServarrImportMapping get _importMapping => (
    match: (record) => (
      item: switch (record['movie']) {
        {'id': final int id} => _api.shared.refs({'movieId': id}).item,
        _ => null,
      },
      episodeIds: const [],
      images: const [],
    ),
    ids: (candidate) => {'movieId': ?candidate.matchedRef?.remoteId},
  );
}
