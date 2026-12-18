part of '../servarr_client.dart';

const _blocklistPageSize = 50;

const _unblockBatchSize = 200;

mixin _ServarrActivity {
  ServarrClient get _client;

  ServiceResult<void> remove(int queueId, RemoveOptions options) =>
      _write(HttpMethod.delete, 'queue/$queueId', query: _removal(options));

  ServiceResult<void> removeMany(
    List<int> queueIds,
    RemoveOptions options,
  ) async {
    if (queueIds.isEmpty) return const Ok(null);
    return _write(
      HttpMethod.delete,
      'queue/bulk',
      query: _removal(options),
      body: JsonBody({'ids': queueIds}),
    );
  }

  ServiceResult<void> grabNow(int queueId) =>
      _write(HttpMethod.post, 'queue/grab/$queueId');

  ServiceResult<List<HistoryEvent>> importsSince(
    DateTime since, {
    Map<String, List<String>> filter = const {},
  }) => _client.itemHistory(
    'history/since',
    query: {
      ...filter,
      'date': [since.toUtc().toIso8601String()],
      'eventType': [importEventNumber],
    },
  );

  ServiceResult<void> markFailed(int eventId) =>
      _write(HttpMethod.post, 'history/failed/$eventId');

  ServiceResult<List<HistoryEvent>> eventsSince(
    DateTime since, {
    Map<String, List<String>> filter = const {},
  }) => _client.itemHistory(
    'history/since',
    query: {
      ...filter,
      'date': [since.toUtc().toIso8601String()],
    },
  );

  ServiceResult<ResultPage<BlocklistEntry>> blocklist({
    int page = 1,
    Map<String, List<String>> filter = const {},
    List<MediaImage> Function(JsonObject record)? images,
  }) => _client.read(
    'blocklist',
    (json) {
      final read = readPage(
        json,
        (record) =>
            blocklistEntry(record, _client.refs(record), images: images),
      );
      return ResultPage(
        items: read.records,
        page: page,
        hasMore: page * read.pageSize < read.totalRecords,
        total: read.totalRecords,
      );
    },
    query: {
      ...filter,
      'page': ['$page'],
      'pageSize': ['$_blocklistPageSize'],
      'sortKey': ['date'],
      'sortDirection': ['descending'],
    },
  );

  ServiceResult<void> unblock(List<int> entryIds) async {
    if (entryIds.isEmpty) return const Ok(null);
    if (entryIds.length == 1) {
      return _write(HttpMethod.delete, 'blocklist/${entryIds.single}');
    }
    for (var start = 0; start < entryIds.length; start += _unblockBatchSize) {
      final batch = entryIds.sublist(
        start,
        min(start + _unblockBatchSize, entryIds.length),
      );
      final result = batch.length == 1
          ? await _write(HttpMethod.delete, 'blocklist/${batch.single}')
          : await _write(
              HttpMethod.delete,
              'blocklist/bulk',
              body: JsonBody({'ids': batch}),
            );
      if (result case Err()) return result;
    }
    return const Ok(null);
  }

  ServiceResult<List<ManualImportCandidate>> importCandidates(
    QueueItem item, {
    required ServarrImportMapping mapping,
  }) async {
    final downloadId = item.downloadId;
    if (downloadId == null || downloadId.isEmpty) return const Ok([]);
    return _client.read(
      'manualimport',
      (json) => [
        for (final record in asObjects(json)) importCandidate(record, mapping),
      ],
      query: {
        'downloadId': [downloadId],
        'filterExistingFiles': ['true'],
      },
    );
  }

  ServiceResult<ImportChoices> importChoices() async {
    switch (await _client.read(
      'qualitydefinition',
      (json) => asObjects(json).map(definedQuality).toList(),
    )) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final qualities):
        if (!_client._correctsLanguages) {
          return Ok(ImportChoices(qualities: qualities, languages: const []));
        }
        return _client.read(
          'language',
          (json) => ImportChoices(
            qualities: qualities,
            languages: [
              for (final language in asObjects(json).map(readLanguage))
                if (language.id >= 0) language,
            ],
          ),
        );
    }
  }

  ServiceResult<List<ManualImportCandidate>> reprocess(
    List<ManualImportCandidate> candidates, {
    required ServarrImportMapping mapping,
  }) async {
    if (candidates.isEmpty) return const Ok([]);
    final List<JsonObject> entries;
    switch (await _entries(candidates, mapping)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        entries = value;
    }
    final sent = {
      for (final candidate in candidates) candidate.path: candidate,
    };
    return _client._send(
      HttpMethod.post,
      'manualimport',
      (json) => [
        for (final record in asObjects(json))
          if (sent.containsKey(record['path']) ||
              record['additionalFile'] != true)
            reprocessedCandidate(
              sent[requireString(record, 'path')] ??
                  (throw const FormatException('A file that was not sent')),
              record,
              mapping,
            ),
      ],
      body: JsonBody([
        for (final (index, candidate) in candidates.indexed)
          {'id': ?candidate.rawJson['id'], ...entries[index]},
      ]),
    );
  }

  ServiceResult<Command> importFiles(
    List<ManualImportCandidate> candidates, {
    required ServarrImportMapping mapping,
  }) async {
    if (candidates.isEmpty) return const Err(Validation([]));
    final List<JsonObject> entries;
    switch (await _entries(candidates, mapping)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        entries = value;
    }
    return _client._send(
      HttpMethod.post,
      'command',
      (json) => readCommand(asObject(json)),
      body: JsonBody({
        'name': 'ManualImport',
        'importMode': 'auto',
        'files': [
          for (final (index, candidate) in candidates.indexed)
            {...entries[index], 'folderName': ?candidate.rawJson['folderName']},
        ],
      }),
    );
  }

  ServiceResult<List<JsonObject>> _entries(
    List<ManualImportCandidate> candidates,
    ServarrImportMapping mapping,
  ) async {
    final corrected = {
      for (final candidate in candidates) ?correctedQualityId(candidate),
    };
    var qualities = const <int, JsonObject>{};
    if (corrected.isNotEmpty) {
      switch (await _client.read(
        'qualitydefinition',
        (json) => Map.fromEntries(asObjects(json).map(qualityById)),
      )) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          qualities = value;
      }
      if (!corrected.every(qualities.containsKey)) {
        return const Err(NotFound());
      }
    }
    return Ok([
      for (final candidate in candidates)
        importEntry(
          candidate,
          mapping,
          qualities,
          withLanguages: _client._correctsLanguages,
        ),
    ]);
  }

  ServiceResult<void> _write(
    HttpMethod method,
    String path, {
    Map<String, List<String>> query = const {},
    RequestBody? body,
  }) async {
    final request = ServiceRequest(
      method,
      '${_client._apiPath}/$path',
      query: query,
      body: body,
    );
    return switch (await _client._http.send(request)) {
      Ok() => const Ok(null),
      Err(:final error) => Err(error.failure),
    };
  }

  Map<String, List<String>> _removal(RemoveOptions options) => {
    'removeFromClient': ['${options.removeFromClient}'],
    'blocklist': ['${options.blocklist}'],
    if (options.blocklist) 'skipRedownload': ['${!options.searchReplacement}'],
  };
}
