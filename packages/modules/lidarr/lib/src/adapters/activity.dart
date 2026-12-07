library;

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/lidarr_api.dart';
import '../models/json_fields.dart';

final class LidarrQueueAdapter implements QueueProvider {
  LidarrQueueAdapter(this._api);

  final LidarrApi _api;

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
      _api.shared.importCandidates(item, mapping: _mapping);

  @override
  ServiceResult<ImportChoices> importChoices() => _api.shared.importChoices();

  @override
  ServiceResult<ImportRelease?> importRelease(
    ManualImportCandidate candidate,
  ) async {
    final release = candidate.albumReleaseId;
    final album = candidate.albumId;
    if (release == null || album == null) return const Ok(null);
    return _api.release(release, albumId: album);
  }

  @override
  bool canImport(List<ManualImportCandidate> candidates) {
    final releases = <int?, int?>{};
    return candidates.isNotEmpty &&
        candidates.every(
          (candidate) =>
              _isComplete(candidate) &&
              releases.putIfAbsent(
                    candidate.albumId,
                    () => _releaseId(candidate),
                  ) ==
                  _releaseId(candidate),
        );
  }

  @override
  ServiceResult<List<ManualImportCandidate>> reprocess(
    List<ManualImportCandidate> candidates,
  ) async {
    if (!candidates.every((candidate) => candidate.matchedRef != null)) {
      return const Err(Validation([]));
    }
    return _api.shared.reprocess(candidates, mapping: _mapping);
  }

  @override
  ServiceResult<Command> importFiles(
    List<ManualImportCandidate> candidates,
  ) async {
    if (!canImport(candidates)) return const Err(Validation([]));
    return _api.shared.importFiles(candidates, mapping: _mapping);
  }

  bool _isComplete(ManualImportCandidate candidate) =>
      candidate.matchedRef != null &&
      candidate.albumId != null &&
      candidate.trackIds.isNotEmpty &&
      _releaseId(candidate) != null;

  int? _releaseId(ManualImportCandidate candidate) {
    final record = candidate.rawJson;
    final isOfMatch =
        objectIn(record, 'album')['id'] == candidate.albumId &&
        objectIn(record, 'artist')['id'] == candidate.matchedRef?.remoteId;
    return isOfMatch ? optionalPositive(record, 'albumReleaseId') : null;
  }

  ServarrImportMapping get _mapping => (match: _match, ids: _ids);

  ServarrMatch _match(JsonObject record) {
    final artistId = optionalPositive(objectIn(record, 'artist'), 'id');
    return (
      item: artistId == null ? null : _api.artistRef(artistId),
      episodeIds: const [],
      images: const [],
    );
  }

  JsonObject _ids(ManualImportCandidate candidate) => {
    'artistId': ?candidate.matchedRef?.remoteId,
    'albumId': ?candidate.albumId,
    'albumReleaseId': ?_releaseId(candidate),
    'trackIds': candidate.trackIds,
  };
}

final class LidarrHistoryAdapter implements HistoryControls {
  LidarrHistoryAdapter(this._api);

  final LidarrApi _api;

  @override
  List<HistoryEventType> get kinds => LidarrApi.eventTypeIds.keys.toList();

  @override
  ServiceResult<ResultPage<HistoryEvent>> historyFiltered(
    HistoryFilter filter, {
    int page = 1,
    bool withEpisodes = false,
  }) async =>
      filter.series.isNotEmpty ||
          filter.languages.isNotEmpty ||
          (filter.eventType != null && !kinds.contains(filter.eventType))
      ? Ok(ResultPage(items: const [], page: page, hasMore: false))
      : _api.allHistory(page: page, filter: filter);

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
  ServiceResult<ResultPage<HistoryEvent>> history({
    MediaTarget? target,
    int page = 1,
    bool withEpisodes = false,
  }) async {
    if (target == null) return _api.allHistory(page: page);
    final ref = target.item;
    if (ref.instanceId == _api.instanceId && target.seasonNumber == null) {
      switch (ref.kind) {
        case MediaKind.album:
          return _api.albumHistory(ref.remoteId, page: page);
        case MediaKind.artist:
          if (page != 1) {
            return Ok(ResultPage(items: const [], page: page, hasMore: false));
          }
          return switch (await _api.artistHistory(ref.remoteId)) {
            Ok(:final value) => Ok(
              ResultPage(items: value, page: page, hasMore: false),
            ),
            Err(:final error) => Err(error),
          };
        default:
      }
    }
    throw ArgumentError.value(ref.kind, 'kind', 'not an item of this read');
  }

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
