library;

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/sonarr_api.dart';
import '../models/json_fields.dart';
import '../models/media_record.dart';

final class SonarrQueueAdapter implements QueueControls {
  SonarrQueueAdapter(this._api);

  final SonarrApi _api;

  @override
  ServiceResult<List<QueueItem>> queue({bool withEpisodes = false}) =>
      withEpisodes ? _api.queueWithEpisodes() : _api.queue();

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
      _api.shared.importCandidates(item, mapping: _mapping);

  @override
  ServiceResult<ImportChoices> importChoices() => _api.shared.importChoices();

  @override
  ServiceResult<ImportRelease?> importRelease(
    ManualImportCandidate candidate,
  ) async => const Ok(null);

  @override
  bool canImport(List<ManualImportCandidate> candidates) =>
      candidates.isNotEmpty && candidates.every(_isMatched);

  @override
  ServiceResult<List<ManualImportCandidate>> reprocess(
    List<ManualImportCandidate> candidates,
  ) async {
    if (!candidates.every(_isMatched)) return const Err(Validation([]));
    return _api.shared.reprocess(candidates, mapping: _mapping);
  }

  @override
  ServiceResult<Command> importFiles(
    List<ManualImportCandidate> candidates,
  ) async {
    if (!candidates.every(_isMatched)) return const Err(Validation([]));
    return _api.shared.importFiles(candidates, mapping: _mapping);
  }

  bool _isMatched(ManualImportCandidate candidate) =>
      candidate.matchedRef != null && candidate.episodeIds.isNotEmpty;

  ServarrImportMapping get _mapping => (match: _match, ids: _ids);

  ServarrMatch _match(JsonObject record) {
    final seriesId = switch (record['series']) {
      final JsonObject series => optionalPositive(series, 'id'),
      _ => optionalPositive(record, 'seriesId'),
    };
    return (
      images: embeddedSeriesImages(record['series']),
      item: seriesId == null ? null : _api.seriesRef(seriesId),
      episodeIds: [
        if (record['episodes'] case final Object episodes)
          for (final episode in asObjects(episodes)) requireInt(episode, 'id'),
      ],
    );
  }

  JsonObject _ids(ManualImportCandidate candidate) => {
    'seriesId': ?candidate.matchedRef?.remoteId,
    'seasonNumber': ?candidate.rawJson['seasonNumber'],
    'episodeIds': candidate.episodeIds,
  };
}

final class SonarrHistoryAdapter implements HistoryControls {
  SonarrHistoryAdapter(this._api);

  final SonarrApi _api;

  @override
  List<HistoryEventType> get kinds => historyFilterKinds;

  @override
  ServiceResult<ResultPage<HistoryEvent>> history({
    MediaTarget? target,
    int page = 1,
    bool withEpisodes = false,
  }) async {
    if (target == null) {
      return withEpisodes
          ? _api.historyWithEpisodes(page: page)
          : _api.shared.history(page: page);
    }
    final ref = target.item;
    switch (ref.kind) {
      case MediaKind.episode:
        return _api.episodeHistory(ref.remoteId, page: page);
      case MediaKind.series:
        if (page != 1) {
          return Ok(ResultPage(items: const [], page: page, hasMore: false));
        }
        final result = await _api.seriesHistory(
          ref.remoteId,
          seasonNumber: target.seasonNumber,
        );
        return switch (result) {
          Ok(:final value) => Ok(
            ResultPage(items: value, page: page, hasMore: false),
          ),
          Err(:final error) => Err(error),
        };
      default:
        throw ArgumentError.value(ref.kind, 'kind', 'not an item of this read');
    }
  }

  @override
  ServiceResult<ResultPage<HistoryEvent>> historyFiltered(
    HistoryFilter filter, {
    int page = 1,
    bool withEpisodes = false,
  }) async => _unknownKind(filter)
      ? Ok(ResultPage(items: const [], page: page, hasMore: false))
      : _api.historyWithEpisodes(page: page, filter: filter);

  @override
  ServiceResult<ResultPage<BlocklistEntry>> blocklistFiltered(
    BlocklistFilter filter, {
    int page = 1,
  }) => _api.blocklistFiltered(filter, page: page);

  bool _unknownKind(HistoryFilter filter) =>
      filter.eventType != null && !kinds.contains(filter.eventType);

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
