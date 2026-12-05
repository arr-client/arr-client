library;

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/readarr_api.dart';
import '../models/json_fields.dart';

final class ReadarrQueueAdapter implements QueueProvider {
  ReadarrQueueAdapter(this._api);

  final ReadarrApi _api;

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
  ) async => const Ok(null);

  @override
  bool canImport(List<ManualImportCandidate> candidates) {
    final editions = <int?, String?>{};
    return candidates.isNotEmpty &&
        candidates.every(
          (candidate) =>
              _isComplete(candidate) &&
              editions.putIfAbsent(
                    candidate.bookId,
                    () => _editionId(candidate),
                  ) ==
                  _editionId(candidate),
        );
  }

  @override
  ServiceResult<List<ManualImportCandidate>> reprocess(
    List<ManualImportCandidate> candidates,
  ) async {
    if (!candidates.every((candidate) => candidate.matchedRef != null)) {
      return const Err(Validation([]));
    }
    final sent = {
      for (final candidate in candidates) candidate.path: candidate,
    };
    return switch (await _api.shared.reprocess(candidates, mapping: _mapping)) {
      Ok(:final value) => Ok([
        for (final answer in value) _ofItsBook(answer, sent[answer.path]),
      ]),
      Err(:final error) => Err(error),
    };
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
      candidate.bookId != null &&
      _editionId(candidate) != null;

  String? _editionId(ManualImportCandidate candidate) {
    final record = candidate.rawJson;
    final isOfMatch =
        objectIn(record, 'book')['id'] == candidate.bookId &&
        objectIn(record, 'author')['id'] == candidate.matchedRef?.remoteId;
    return isOfMatch ? optionalText(record, 'foreignEditionId') : null;
  }

  ManualImportCandidate _ofItsBook(
    ManualImportCandidate answer,
    ManualImportCandidate? sent,
  ) {
    final before = sent?.rawJson;
    if (before == null ||
        objectIn(before, 'book')['id'] == answer.bookId ||
        answer.rawJson['foreignEditionId'] != before['foreignEditionId']) {
      return answer;
    }
    return ManualImportCandidate(
      path: answer.path,
      size: answer.size,
      downloadId: answer.downloadId,
      selected: answer.selected,
      matchedRef: answer.matchedRef,
      bookId: answer.bookId,
      quality: answer.quality,
      languages: answer.languages,
      rejections: answer.rejections,
      rawJson: {...answer.rawJson}..remove('foreignEditionId'),
    );
  }

  ServarrImportMapping get _mapping => (match: _match, ids: _ids);

  ServarrMatch _match(JsonObject record) {
    final authorId = optionalPositive(objectIn(record, 'author'), 'id');
    return (
      item: authorId == null ? null : _api.authorRef(authorId),
      episodeIds: const [],
      images: const [],
    );
  }

  JsonObject _ids(ManualImportCandidate candidate) => {
    'authorId': ?candidate.matchedRef?.remoteId,
    'bookId': ?candidate.bookId,
    'foreignEditionId': ?_editionId(candidate),
  };
}

final class ReadarrHistoryAdapter implements HistoryProvider {
  ReadarrHistoryAdapter(this._api);

  final ReadarrApi _api;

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
        case MediaKind.book:
          return _api.bookHistory(ref.remoteId, page: page);
        case MediaKind.author:
          if (page != 1) {
            return Ok(ResultPage(items: const [], page: page, hasMore: false));
          }
          return switch (await _api.authorHistory(ref.remoteId)) {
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
