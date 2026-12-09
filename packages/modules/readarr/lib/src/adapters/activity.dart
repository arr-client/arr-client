library;

import 'package:core/core.dart';
import 'package:servarr/servarr.dart';

import '../api/readarr_api.dart';
import '../models/json_fields.dart';
import '../models/library_record.dart';
import '../models/media_record.dart';

final class ReadarrQueueAdapter implements ImportEditions {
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
  ServiceResult<List<Edition>> importEditions(int bookId) async =>
      switch (await _api.editions(bookId)) {
        Ok(:final value) => Ok([
          for (final record in value)
            if (record['bookId'] == bookId) readEdition(record),
        ]),
        Err(:final error) => Err(error),
      };

  @override
  String? importEditionId(ManualImportCandidate candidate) =>
      _editionId(candidate);

  @override
  ManualImportCandidate onEdition(
    ManualImportCandidate candidate,
    String editionId,
  ) => _withRawJson(candidate, {
    ...candidate.rawJson,
    'author': {
      ...objectIn(candidate.rawJson, 'author'),
      'id': candidate.matchedRef?.remoteId,
    },
    'book': {...objectIn(candidate.rawJson, 'book'), 'id': candidate.bookId},
    'foreignEditionId': editionId,
  });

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
    return _withRawJson(
      answer,
      {...answer.rawJson}..remove('foreignEditionId'),
    );
  }

  ManualImportCandidate _withRawJson(
    ManualImportCandidate candidate,
    JsonObject rawJson,
  ) => ManualImportCandidate(
    path: candidate.path,
    size: candidate.size,
    downloadId: candidate.downloadId,
    selected: candidate.selected,
    matchedRef: candidate.matchedRef,
    bookId: candidate.bookId,
    quality: candidate.quality,
    languages: candidate.languages,
    rejections: candidate.rejections,
    rawJson: rawJson,
  );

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

final class ReadarrHistoryAdapter implements HistoryControls {
  ReadarrHistoryAdapter(this._api);

  final ReadarrApi _api;

  @override
  List<HistoryEventType> get kinds => ReadarrApi.eventTypeIds.keys.toList();

  @override
  ServiceResult<ResultPage<HistoryEvent>> historyFiltered(
    HistoryFilter filter, {
    int page = 1,
    bool withEpisodes = false,
  }) async {
    if (filter.series.isNotEmpty ||
        filter.languages.isNotEmpty ||
        (filter.eventType != null && !kinds.contains(filter.eventType))) {
      return Ok(ResultPage(items: const [], page: page, hasMore: false));
    }
    final read = await _api.allHistory(page: page, eventType: filter.eventType);
    if (filter.qualities.isEmpty) return read;
    return switch (read) {
      Ok(:final value) => Ok(
        ResultPage(
          items: [
            for (final event in value.items)
              if (filter.qualities.contains(event.quality?.id)) event,
          ],
          page: value.page,
          hasMore: value.hasMore,
        ),
      ),
      Err(:final error) => Err(error),
    };
  }

  @override
  ServiceResult<ResultPage<BlocklistEntry>> blocklistFiltered(
    BlocklistFilter filter, {
    int page = 1,
  }) async => filter.series.isNotEmpty
      ? Ok(ResultPage(items: const [], page: page, hasMore: false))
      : _blocklist(page, filter);

  @override
  ServiceResult<HistoryChoices> choices() async =>
      switch (await _api.shared.importChoices()) {
        Ok(:final value) => Ok(
          HistoryChoices(
            qualities: [
              for (final quality in value.qualities)
                (id: quality.id, name: quality.name),
            ],
          ),
        ),
        Err(:final error) => Err(error),
      };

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
        case MediaKind.book:
          return _api.bookHistory(ref.remoteId, page: page);
        case MediaKind.author:
          return _ofAuthor(ref, page: page, named: true);
        default:
      }
    }
    throw ArgumentError.value(ref.kind, 'kind', 'not an item of this read');
  }

  ServiceResult<ResultPage<HistoryEvent>> pageHistory(ItemRef ref) =>
      ref.kind == MediaKind.author && ref.instanceId == _api.instanceId
      ? _ofAuthor(ref, page: 1, named: false)
      : history(target: MediaTarget(ref));

  ServiceResult<ResultPage<HistoryEvent>> _ofAuthor(
    ItemRef ref, {
    required int page,
    required bool named,
  }) async {
    if (page != 1) {
      return Ok(ResultPage(items: const [], page: page, hasMore: false));
    }
    return switch (await _api.authorHistory(ref.remoteId, named: named)) {
      Ok(:final value) => Ok(
        ResultPage(items: value, page: page, hasMore: false),
      ),
      Err(:final error) => Err(error),
    };
  }

  @override
  ServiceResult<void> markFailed(int eventId) =>
      _api.shared.markFailed(eventId);

  @override
  ServiceResult<List<HistoryEvent>> eventsSince(DateTime since) =>
      _api.eventsSince(since);

  @override
  ServiceResult<List<HistoryEvent>> importsSince(DateTime since) =>
      _api.importsSince(since);

  @override
  ServiceResult<ResultPage<BlocklistEntry>> blocklist({int page = 1}) =>
      _blocklist(page, const BlocklistFilter());

  ServiceResult<ResultPage<BlocklistEntry>> _blocklist(
    int page,
    BlocklistFilter filter,
  ) async => switch (await _api.shared.blocklist(page: page)) {
    Ok(:final value) => Ok(
      ResultPage(
        items: await _named([
          for (final entry in value.items)
            if (filter.matches(entry)) entry,
        ]),
        page: value.page,
        hasMore: value.hasMore,
        total: filter.isEmpty ? value.total : null,
      ),
    ),
    Err(:final error) => Err(error),
  };

  @override
  ServiceResult<void> unblock(List<int> entryIds) =>
      _api.shared.unblock(entryIds);

  Future<List<BlocklistEntry>> _named(List<BlocklistEntry> entries) async {
    final ids = {
      for (final entry in entries)
        if (entry.itemRef case ItemRef(kind: MediaKind.book, :final remoteId))
          remoteId,
    };
    final books = {
      for (final book in await _books(ids.toList())) book['id']: book,
    };
    return [
      for (final entry in entries)
        _withBook(
          entry,
          entry.itemRef?.kind == MediaKind.book
              ? books[entry.itemRef?.remoteId]
              : null,
        ),
    ];
  }

  Future<List<JsonObject>> _books(List<int> ids) async {
    if (ids.isEmpty) return const [];
    switch (await _api.booksById(ids)) {
      case Ok(:final value):
        return value;
      case Err(error: ServerError(statusCode: 500)) when ids.length > 1:
        final each = await Future.wait([
          for (final id in ids) _books([id]),
        ]);
        return [for (final books in each) ...books];
      case Err():
        return const [];
    }
  }

  BlocklistEntry _withBook(BlocklistEntry entry, JsonObject? book) {
    final title = book == null ? null : optionalText(book, 'title');
    return BlocklistEntry(
      id: entry.id,
      sourceTitle: entry.sourceTitle,
      date: entry.date,
      itemRef: entry.itemRef,
      quality: entry.quality,
      reason: entry.reason,
      protocol: entry.protocol,
      indexer: entry.indexer,
      seriesTitle: title == null
          ? entry.seriesTitle
          : [?entry.seriesTitle, title].join(' - '),
      subjectKind: title == null ? MediaKind.author : MediaKind.book,
      images: title == null ? const [] : readImages(book?['images']),
    );
  }
}
