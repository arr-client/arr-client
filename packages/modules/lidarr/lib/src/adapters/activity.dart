/// Lidarr's queue, history, blocklist and manual import. All of it is the
/// shared Servarr client's but the history of one item and how a file is
/// matched to an artist, an album, a release of it and tracks.
library;

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/lidarr_api.dart';
import '../models/json_fields.dart';

/// The download queue and manual import.
final class LidarrQueueAdapter implements QueueProvider {
  /// Reads and writes with [_api].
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

  /// Asked by album, the server lists the tracks of the album's monitored
  /// release, and the release it chose for a file may be another.
  @override
  ServiceResult<ImportRelease?> importRelease(
    ManualImportCandidate candidate,
  ) async {
    final release = candidate.albumReleaseId;
    final album = candidate.albumId;
    if (release == null || album == null) return const Ok(null);
    return _api.release(release, albumId: album);
  }

  /// Files of one album must be of one release, as Lidarr's own web UI
  /// requires: the album is monitored for one release only.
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

  /// A candidate without an artist is [Validation], and then nothing is
  /// written. Lidarr identifies the tracks of a file again, so those of the
  /// answer may not be those sent.
  @override
  ServiceResult<List<ManualImportCandidate>> reprocess(
    List<ManualImportCandidate> candidates,
  ) async {
    if (!candidates.every((candidate) => candidate.matchedRef != null)) {
      return const Err(Validation([]));
    }
    return _api.shared.reprocess(candidates, mapping: _mapping);
  }

  /// A candidate without an artist, an album, tracks and a release of that
  /// album, or candidates [canImport] refuses together, are [Validation], and
  /// then nothing is written. Only the server
  /// chooses a release, so a newly chosen album takes a [reprocess] first.
  ///
  /// Importing deletes files. `replaceExistingFiles` is never sent, so the
  /// album's files are not all removed first, but Lidarr still deletes the file
  /// each matched track already has before it puts the new one there: for good
  /// where the server has no recycle bin. It also monitors the album for the
  /// files' release and, where the download client lets it move files and no
  /// music file is left in the download's folder, deletes that folder, past
  /// any recycle bin. Once every file sent is imported it counts the whole
  /// download as imported, and may have the download client remove it with its
  /// data, files not sent included. A screen that imports with this must warn
  /// of the deletions before it does.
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

  /// The release the server gave for the artist and album now chosen. One it
  /// gave for another album is not one of this album. Zero is none.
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

  // The server throws for a release id of zero, so none is left out.
  JsonObject _ids(ManualImportCandidate candidate) => {
    'artistId': ?candidate.matchedRef?.remoteId,
    'albumId': ?candidate.albumId,
    'albumReleaseId': ?_releaseId(candidate),
    'trackIds': candidate.trackIds,
  };
}

/// The history, overall or of an artist or an album, and the blocklist.
final class LidarrHistoryAdapter implements HistoryProvider {
  /// Reads and writes with [_api].
  LidarrHistoryAdapter(this._api);

  final LidarrApi _api;

  @override
  ServiceResult<ResultPage<HistoryEvent>> history({
    MediaTarget? target,
    int page = 1,
    bool withEpisodes = false,
  }) async {
    if (target == null) return _api.shared.history(page: page);
    final ref = target.item;
    if (ref.instanceId == _api.instanceId && target.seasonNumber == null) {
      switch (ref.kind) {
        case MediaKind.album:
          return _api.albumHistory(ref.remoteId, page: page);
        case MediaKind.artist:
          // Lidarr gives the history of an artist whole, as the first page.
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
  ServiceResult<ResultPage<BlocklistEntry>> blocklist({int page = 1}) =>
      _api.shared.blocklist(page: page);

  @override
  ServiceResult<void> unblock(List<int> entryIds) =>
      _api.shared.unblock(entryIds);
}
