import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:servarr/servarr.dart';

import '../l10n/generated/readarr_localizations.dart';
import '../models/json_fields.dart';
import '../models/media_record.dart';
import '../models/queue_record.dart';

const _apiPath = 'api/v1';

final class ReadarrApi {
  ReadarrApi(InstanceContext context)
    : instanceId = context.instance.id,
      _http = context.http,
      shared = ServarrClient(
        context.http,
        apiPath: _apiPath,
        includeUnknownParameter: 'includeUnknownAuthorItems',
        refs: (record) => _refs(context.instance.id, record),
        hasMetadataProfiles: true,
        correctsLanguages: false,
      );

  final String instanceId;

  final ServarrClient shared;

  final ServiceHttpClient _http;

  ItemRef authorRef(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.author, remoteId: id);

  ItemRef bookRef(int id) =>
      ItemRef(instanceId: instanceId, kind: MediaKind.book, remoteId: id);

  ServiceResult<List<JsonObject>> authors() => shared.read('author', asObjects);

  ServiceResult<JsonObject> author(int id) =>
      shared.read('author/$id', asObject);

  ServiceResult<List<JsonObject>> books(int authorId) =>
      shared.read('book', asObjects, query: _ofAuthor(authorId));

  ServiceResult<List<JsonObject>> allBooks() => shared.read('book', asObjects);

  ServiceResult<List<JsonObject>> series(int authorId) =>
      shared.read('series', asObjects, query: _ofAuthor(authorId));

  ServiceResult<JsonObject> book(int id) => shared.read('book/$id', asObject);

  ServiceResult<List<JsonObject>> editions(int bookId) =>
      shared.read('edition', asObjects, query: _ofBook(bookId));

  ServiceResult<List<JsonObject>> authorFiles(int authorId) =>
      shared.read('bookfile', asObjects, query: _ofAuthor(authorId));

  ServiceResult<List<JsonObject>> bookFiles(int bookId) =>
      shared.read('bookfile', asObjects, query: _ofBook(bookId));

  ServiceResult<JsonObject> tagSettings() =>
      shared.read('config/metadataprovider', asObject);

  ServiceResult<List<JsonObject>> unmappedFiles() => shared.read(
    'bookfile',
    asObjects,
    query: {
      'unmapped': ['true'],
    },
  );

  ServiceResult<List<JsonObject>> qualityDefinitions() =>
      shared.read('qualitydefinition', asObjects);

  ServiceResult<void> renamingAllowed() =>
      shared.renamingAllowed('renameBooks');

  ServiceResult<Command> renameFiles(JsonObject target) =>
      shared.startRename('renameBooks', 'RenameFiles', target);

  ServiceResult<Command> renameAuthors(List<int> authorIds) => shared
      .startRename('renameBooks', 'RenameAuthor', {'authorIds': authorIds});

  ServiceResult<bool> scrubsAudioTags() => shared.read(
    'config/metadataprovider',
    (json) => switch (asObject(json)['scrubAudioTags']) {
      final bool scrubs => scrubs,
      _ => throw const FormatException('No scrub setting'),
    },
  );

  ServiceResult<List<JsonObject>> renamePreview(int authorId, {int? bookId}) =>
      shared.read(
        'rename',
        asObjects,
        query: {..._ofAuthor(authorId), if (bookId != null) ..._ofBook(bookId)},
      );

  ServiceResult<List<JsonObject>> retagPreview(int authorId, {int? bookId}) =>
      shared.read(
        'retag',
        asObjects,
        query: bookId == null ? _ofAuthor(authorId) : _ofBook(bookId),
      );

  ServiceResult<void> setBookFileQuality(int fileId, JsonObject quality) =>
      _write(
        HttpMethod.put,
        'bookfile/editor',
        body: JsonBody({
          'bookFileIds': [fileId],
          'quality': quality,
        }),
        classify: _classifyEditor,
      );

  ServiceResult<void> updateBook(int id, JsonObject book) =>
      _write(HttpMethod.put, 'book/$id', body: JsonBody(book));

  ServiceResult<List<JsonObject>> search(String term) async {
    final request = ServiceRequest(
      HttpMethod.get,
      '$_apiPath/search',
      query: {
        'term': [term],
      },
    );
    switch (await _http.send(request)) {
      case Err(:final error):
        return Err(_namingMetadata(error));
      case Ok(:final value):
        try {
          return Ok(asObjects(jsonDecode(value.text)));
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }

  ServiceResult<List<JsonObject>> commands() =>
      shared.read('command', asObjects);

  ServiceResult<List<JsonObject>> rootFolders() =>
      shared.read('rootfolder', asObjects);

  ServiceResult<List<JsonObject>> importLists() =>
      shared.read('importlist', asObjects);

  ServiceResult<List<JsonObject>> qualityProfiles() =>
      shared.read('qualityprofile', asObjects);

  ServiceResult<List<JsonObject>> metadataProfiles() =>
      shared.read('metadataprofile', asObjects);

  ServiceResult<JsonObject> systemStatus() =>
      shared.read('system/status', asObject);

  ServiceResult<List<JsonObject>> scheduledTasks() =>
      shared.read('system/task', asObjects);

  ServiceResult<List<JsonObject>> updates() => shared.read('update', asObjects);

  ServiceResult<JsonObject> log({
    required String? level,
    required int page,
    required int pageSize,
  }) => shared.read(
    'log',
    asObject,
    query: {
      'page': ['$page'],
      'pageSize': ['$pageSize'],
      'sortKey': ['time'],
      'sortDirection': ['descending'],
      if (level != null) 'level': [level],
    },
  );

  ServiceResult<List<ServerTask>> commandTasks() => shared.read(
    'command',
    (json) => [
      for (final record in asObjects(json))
        ServerTask(
          id: requireInt(record, 'id'),
          name: requireText(record, 'name'),
          label: optionalText(record, 'commandName'),
          status:
              CommandStatus.values.asNameMap()[optionalText(
                record,
                'status',
              )] ??
              CommandStatus.unknown,
          queued: optionalTime(record, 'queued'),
          started: optionalTime(record, 'started'),
        ),
    ],
  );

  ServiceResult<int> missingBookCount() => shared.read(
    'wanted/missing',
    (json) => requireInt(asObject(json), 'totalRecords'),
    query: {
      'page': ['1'],
      'pageSize': ['1'],
      'sortKey': ['releaseDate'],
      'sortDirection': ['descending'],
      'monitored': ['true'],
    },
  );

  ServiceResult<int> addAuthor(JsonObject author) => _add('author', author);

  ServiceResult<int> addBook(JsonObject book) => _add('book', book);

  ServiceResult<List<QueueItem>> queue() =>
      shared.queue(query: _embedded, details: queueDetails, book: queueBook);

  ServiceResult<List<ServerOption>> options() => shared.options();

  ServiceResult<List<HistoryEvent>> authorHistory(
    int authorId, {
    required bool named,
  }) async {
    final held = <Object?, JsonObject>{};
    if (named) {
      if (await books(authorId) case Ok(:final value)) {
        for (final book in value) {
          held[book['id']] = book;
        }
      }
    }
    return shared.itemHistory(
      'history/author',
      query: {..._ofAuthor(authorId), ..._embedded},
      images: embeddedBookImages,
      completed: (record) => {'book': ?held[record['bookId']], ...record},
    );
  }

  ServiceResult<ResultPage<HistoryEvent>> allHistory({
    required int page,
    HistoryEventType? eventType,
  }) => shared.history(
    page: page,
    filter: {
      ..._embedded,
      if (eventTypeIds[eventType] case final id?) 'eventType': ['$id'],
    },
    images: embeddedBookImages,
  );

  static const eventTypeIds = {
    HistoryEventType.grabbed: 1,
    HistoryEventType.imported: 3,
    HistoryEventType.failed: 4,
    HistoryEventType.deleted: 5,
    HistoryEventType.renamed: 6,
    HistoryEventType.retagged: 9,
    HistoryEventType.ignored: 10,
  };

  ServiceResult<ResultPage<HistoryEvent>> bookHistory(
    int bookId, {
    required int page,
  }) => shared.history(
    page: page,
    filter: {..._ofBook(bookId), ..._embedded},
    images: embeddedBookImages,
  );

  ServiceResult<List<HistoryEvent>> eventsSince(DateTime since) =>
      shared.eventsSince(since, filter: _embedded);

  ServiceResult<List<HistoryEvent>> importsSince(DateTime since) =>
      shared.importsSince(since, filter: _embedded);

  ServiceResult<List<JsonObject>> booksById(List<int> ids) => shared.read(
    'book',
    asObjects,
    query: {
      'bookIds': [for (final id in ids) '$id'],
    },
  );

  ServiceResult<void> monitorBooks(List<int> ids, {required bool monitored}) =>
      _write(
        HttpMethod.put,
        'book/monitor',
        body: JsonBody({'bookIds': ids, 'monitored': monitored}),
        classify: _classifyByIds,
      );

  ServiceResult<void> bookshelf(List<int> ids, {required String monitor}) =>
      _write(
        HttpMethod.post,
        'bookshelf',
        body: JsonBody({
          'authors': [
            for (final id in ids) {'id': id},
          ],
          'monitoringOptions': {'monitor': monitor},
        }),
        classify: _classifyByIds,
      );

  ServiceResult<void> delete(
    String path, {
    required bool deleteFiles,
    required bool addImportListExclusion,
  }) => _write(
    HttpMethod.delete,
    path,
    query: {
      'deleteFiles': ['$deleteFiles'],
      'addImportListExclusion': ['$addImportListExclusion'],
    },
  );

  ServiceResult<void> deleteBookFile(int id) =>
      _write(HttpMethod.delete, 'bookfile/$id');

  ServiceResult<void> _write(
    HttpMethod method,
    String path, {
    Map<String, List<String>> query = const {},
    RequestBody? body,
    ServiceFailure Function(HttpError error)? classify,
  }) async {
    final request = ServiceRequest(
      method,
      '$_apiPath/$path',
      query: query,
      body: body,
    );
    return switch (await _http.send(request)) {
      Ok() => const Ok(null),
      Err(:final error) => Err(classify?.call(error) ?? error.failure),
    };
  }

  ServiceResult<int> _add(String path, JsonObject record) async {
    final request = ServiceRequest(
      HttpMethod.post,
      '$_apiPath/$path',
      body: JsonBody(record),
    );
    switch (await _http.send(request)) {
      case Err(:final error):
        return Err(
          _refusedAsExisting(error) ? const Conflict() : _namingMetadata(error),
        );
      case Ok(:final value):
        final Object? added;
        try {
          added = jsonDecode(value.text);
        } on FormatException {
          return const Err(OutcomeUnknown());
        }
        return switch (added) {
          {'id': final int id} when id > 0 => Ok(id),
          _ => const Err(OutcomeUnknown()),
        };
    }
  }

  static const _embedded = {
    'includeAuthor': ['true'],
    'includeBook': ['true'],
  };

  static Map<String, List<String>> _ofAuthor(int id) => {
    'authorId': ['$id'],
  };

  static Map<String, List<String>> _ofBook(int id) => {
    'bookId': ['$id'],
  };
}

ServiceFailure _classifyByIds(HttpError error) => switch (error.failure) {
  _ when _saysNoSuchRecord(error) => const NotFound(),
  NotFound() => const ServerError(statusCode: 404),
  final failure => failure,
};

ServiceFailure _classifyEditor(HttpError error) =>
    _saysNoSuchRecord(error) ? const NotFound() : error.failure;

bool _saysNoSuchRecord(HttpError error) {
  final response = error.response;
  return response != null &&
      response.statusCode == 500 &&
      response.text.contains('Expected query to return 1 rows but returned 0');
}

ServiceFailure _namingMetadata(HttpError error) {
  final body = _errorBody(error);
  return switch (error.failure) {
    ServerError(:final statusCode, :final message)
        when body is JsonObject && body['message'] is String =>
      ServerError(
        statusCode: statusCode,
        message: message,
        hint: _metadataMayBeTheCause,
      ),
    Validation(:final messages) when _saysUnknownToMetadata(body) => Validation(
      messages,
      hint: _metadataMayBeTheCause,
    ),
    final failure => failure,
  };
}

String _metadataMayBeTheCause(BuildContext context) =>
    ReadarrLocalizations.of(context).metadataMayBeTheCause;

Object? _errorBody(HttpError error) {
  final response = error.response;
  if (response == null) return null;
  try {
    return jsonDecode(response.text);
  } on FormatException {
    return null;
  }
}

bool _saysUnknownToMetadata(Object? body) =>
    body is List<Object?> &&
    body.any(
      (refusal) => switch (refusal) {
        {'errorMessage': final String message} => message.endsWith(
          'with this ID was not found',
        ),
        _ => false,
      },
    );

bool _refusedAsExisting(HttpError error) {
  final refusals = _errorBody(error);
  return error.failure is Validation &&
      refusals is List<Object?> &&
      refusals.any(
        (refusal) =>
            refusal is JsonObject &&
            refusal['errorCode'] == 'AuthorExistsValidator',
      );
}

ServarrRefs _refs(String instanceId, JsonObject record) {
  ItemRef? ref(MediaKind kind, Object? value) => switch (value) {
    final int id when id > 0 => ItemRef(
      instanceId: instanceId,
      kind: kind,
      remoteId: id,
    ),
    _ => null,
  };
  final bookId = switch (record['bookIds']) {
    [final only] => only,
    _ => record['bookId'],
  };
  return (
    item: ref(MediaKind.book, bookId),
    parent: ref(MediaKind.author, record['authorId']),
  );
}
