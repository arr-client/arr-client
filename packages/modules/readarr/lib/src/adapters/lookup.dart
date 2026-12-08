library;

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import '../api/readarr_api.dart';
import '../l10n/generated/readarr_localizations.dart';
import '../models/json_fields.dart';
import '../models/library_record.dart';
import '../models/media_record.dart';
import 'monitor_options.dart';

final readarrLookupHelp = Uri.https(
  'github.com',
  '/arr-client/arr-client/wiki/Music-and-books',
).replace(fragment: 'when-a-book-search-finds-nothing-or-fails');

String _emptyAnswerNote(BuildContext context) =>
    ReadarrLocalizations.of(context).emptyAnswerMayBeMetadata;

final class ReadarrLookupAdapter implements ExplainedLookup, ImportLists {
  ReadarrLookupAdapter(this._api);

  final ReadarrApi _api;

  @override
  Set<MediaKind> get itemKinds => const {MediaKind.author, MediaKind.book};

  @override
  LocalizedText get emptyAnswerNote => _emptyAnswerNote;

  @override
  Uri get helpPage => readarrLookupHelp;

  @override
  ServiceResult<List<AddCandidate>> lookup(String term) async {
    if (term.trim().isEmpty) return const Ok([]);
    switch (await _api.search(term)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        try {
          return Ok([
            for (final result in value)
              for (final kind in itemKinds)
                if (result[_resultField(kind)] case final JsonObject record)
                  _candidate(kind, record),
          ]);
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }

  @override
  ServiceResult<AddCandidate> find(AddCandidate candidate) {
    _requireAddable(candidate.kind);
    return _find(candidate);
  }

  @override
  ServiceResult<AddOptions> addOptions(MediaKind kind) {
    _requireAddable(kind);
    return _addOptions(kind);
  }

  @override
  ServiceResult<ItemRef> add(AddCandidate candidate, AddChoices choices) {
    _requireAddable(candidate.kind);
    return _add(candidate, choices);
  }

  @override
  ServiceResult<List<ImportList>> importLists() async {
    final List<JsonObject> records;
    switch (await _api.importLists()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        records = value;
    }
    var qualities = const <int, String>{};
    var metadata = const <int, String>{};
    if (records.isNotEmpty) {
      final (qualityAnswer, metadataAnswer) = await (
        _api.qualityProfiles(),
        _api.metadataProfiles(),
      ).wait;
      qualities = _profileNames(qualityAnswer);
      metadata = _profileNames(metadataAnswer);
    }
    try {
      return Ok([
        for (final record in records)
          ImportList(
            id: requireInt(record, 'id'),
            name: requireText(record, 'name'),
            implementation: optionalText(record, 'implementationName'),
            kind:
                ImportListKind.values.asNameMap()[record['listType']] ??
                ImportListKind.unknown,
            addsAutomatically: record['enableAutomaticAdd'] == true,
            searchesForMissing: record['shouldSearch'] == true,
            monitor: readarrListMonitorOptions
                .where((option) => option.id == record['shouldMonitor'])
                .firstOrNull,
            rootFolder: optionalText(record, 'rootFolderPath'),
            qualityProfile: qualities[record['qualityProfileId']],
            metadataProfile: metadata[record['metadataProfileId']],
          ),
      ]);
    } on FormatException {
      return const Err(MalformedResponse());
    }
  }

  ServiceResult<AddCandidate> _find(AddCandidate candidate) async {
    switch (await _lookupAgain(candidate)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        try {
          return Ok(_candidate(candidate.kind, value));
        } on FormatException {
          return const Err(MalformedResponse());
        }
    }
  }

  ServiceResult<AddOptions> _addOptions(MediaKind kind) async =>
      switch (await _api.options()) {
        Ok(:final value) => Ok(
          AddOptions(
            serverOptions: value,
            monitorOptions: kind == MediaKind.book
                ? readarrBookMonitorOptions
                : readarrMonitorOptions,
            monitorNewItemsOptions: readarrMonitorNewItemsOptions,
          ),
        ),
        Err(:final error) => Err(error),
      };

  ServiceResult<ItemRef> _add(
    AddCandidate candidate,
    AddChoices choices,
  ) async {
    final JsonObject record;
    switch (await _record(candidate)) {
      case Ok(:final value):
        record = value;
      case Err(:final error):
        return Err(error);
    }
    if (optionalPositive(record, 'id') != null) return const Err(Conflict());
    return candidate.kind == MediaKind.author
        ? _addAuthor(record, choices)
        : _addBook(record, choices);
  }

  ServiceResult<ItemRef> _addAuthor(
    JsonObject record,
    AddChoices choices,
  ) async {
    final JsonObject author;
    switch (await _newAuthor(record, choices, {
      'monitor': choices.monitorOptionId,
      'searchForMissingBooks': choices.searchNow,
    })) {
      case Ok(:final value):
        author = value;
      case Err(:final error):
        return Err(error);
    }
    return switch (await _api.addAuthor(author)) {
      Ok(:final value) => Ok(_api.authorRef(value)),
      Err(:final error) => Err(error),
    };
  }

  ServiceResult<ItemRef> _addBook(JsonObject record, AddChoices choices) async {
    var author = objectIn(record, 'author');
    if (author.isEmpty) return const Err(MalformedResponse());
    var held = optionalPositive(author, 'id') != null;
    if (optionalText(author, 'foreignAuthorId') case final foreignAuthorId?) {
      switch (await _heldAuthor(foreignAuthorId)) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          if (value != null && !held) {
            author = value;
            held = true;
          }
      }
    }
    if (!held) {
      final everyBook = choices.monitorOptionId == 'all';
      final foreignBookId = optionalText(record, 'foreignBookId');
      if (!everyBook && foreignBookId == null) {
        return const Err(MalformedResponse());
      }
      switch (await _newAuthor(author, choices, {
        'monitor': everyBook ? 'all' : 'future',
        'searchForMissingBooks': false,
        if (!everyBook) 'booksToMonitor': [foreignBookId],
      })) {
        case Ok(:final value):
          author = value;
        case Err(:final error):
          return Err(error);
      }
    }
    final book = <String, Object?>{
      ...record,
      'author': author,
      'monitored': true,
      'addOptions': <String, Object?>{'searchForNewBook': choices.searchNow},
    };
    return switch (await _api.addBook(book)) {
      Ok(:final value) => Ok(_api.bookRef(value)),
      Err(:final error) => Err(error),
    };
  }

  ServiceResult<JsonObject?> _heldAuthor(String foreignAuthorId) async {
    final JsonObject author;
    final int id;
    switch (await _api.authors()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final found = value
            .where(
              (one) =>
                  one['foreignAuthorId'] == foreignAuthorId &&
                  optionalPositive(one, 'id') != null,
            )
            .firstOrNull;
        if (found == null) return const Ok(null);
        author = found;
        id = requireInt(found, 'id');
    }
    if (author['addOptions'] is! JsonObject) return Ok(author);
    switch (await _api.commands()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        if (!value.any((command) => _scans(command, id))) return Ok(author);
        final name = optionalText(author, 'authorName') ?? '';
        return Err(
          NotReady(
            (context) =>
                ReadarrLocalizations.of(context).bookAddWhileScanning(name),
          ),
        );
    }
  }

  ServiceResult<JsonObject> _newAuthor(
    JsonObject record,
    AddChoices choices,
    JsonObject addOptions,
  ) async {
    final String rootFolder;
    switch (await _rootFolderPath(choices.rootFolderId)) {
      case Ok(:final value):
        rootFolder = value;
      case Err(:final error):
        return Err(error);
    }
    return Ok({
      ...record,
      'rootFolderPath': rootFolder,
      'qualityProfileId': choices.qualityProfileId,
      'metadataProfileId': ?choices.metadataProfileId,
      'tags': choices.tagIds.toList(),
      'monitorNewItems': ?choices.monitorNewItemsId,
      'monitored': true,
      'addOptions': addOptions,
    });
  }

  ServiceResult<JsonObject> _record(AddCandidate candidate) async {
    final own = candidate.sourceByInstance[_api.instanceId];
    if (own != null) return Ok(own);
    return _lookupAgain(candidate);
  }

  ServiceResult<JsonObject> _lookupAgain(AddCandidate candidate) async {
    final id = candidate.externalIds.foreignId;
    if (id == null) return const Err(NotFound());
    final kind = candidate.kind;
    final prefix = kind == MediaKind.author ? 'author' : 'work';
    switch (await _api.search('$prefix:$id')) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        if (value.isEmpty) return const Err(NotFound(hint: _emptyAnswerNote));
        for (final result in value) {
          if (result[_resultField(kind)] case final JsonObject record
              when record[_foreignIdField(kind)] == id) {
            return Ok(record);
          }
        }
        return const Err(NotFound());
    }
  }

  ServiceResult<String> _rootFolderPath(int id) async {
    switch (await _api.rootFolders()) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        for (final folder in value) {
          if (folder['id'] != id) continue;
          return switch (optionalText(folder, 'path')) {
            final path? => Ok(path),
            null => const Err(MalformedResponse()),
          };
        }
        return const Err(Validation([]));
    }
  }

  AddCandidate _candidate(MediaKind kind, JsonObject record) {
    final isAuthor = kind == MediaKind.author;
    final id = optionalPositive(record, 'id');
    return AddCandidate(
      kind: kind,
      title: requireText(record, isAuthor ? 'authorName' : 'title'),
      parentTitle: isAuthor ? null : embeddedAuthorName(record),
      externalIds: ExternalIds(
        foreignId: optionalText(record, _foreignIdField(kind)),
      ),
      year: isAuthor ? null : optionalTime(record, 'releaseDate')?.year,
      overview: optionalText(record, 'overview'),
      images: readImages(record['images']),
      existingRefs: [
        if (id != null) isAuthor ? _api.authorRef(id) : _api.bookRef(id),
      ],
      sourceByInstance: {_api.instanceId: record},
      facts: _facts(isAuthor, record),
    );
  }
}

Map<int, String> _profileNames(
  Result<List<JsonObject>, ServiceFailure> answer,
) => switch (answer) {
  Ok(:final value) => {
    for (final profile in value)
      if (profile case {'id': final int id, 'name': final String name})
        id: name,
  },
  Err() => const {},
};

CandidateFacts _facts(bool isAuthor, JsonObject record) {
  final rating = optionalNumber(objectIn(record, 'ratings'), 'value');
  return CandidateFacts(
    disambiguation: optionalText(record, 'disambiguation'),
    rating: rating != null && rating > 0 ? rating.toDouble() : null,
    ratingScale: 5,
    status: isAuthor
        ? switch (record['status']) {
            'continuing' => SeriesStatus.continuing,
            'ended' => SeriesStatus.ended,
            _ => SeriesStatus.unknown,
          }
        : SeriesStatus.unknown,
    showsContinuing: isAuthor,
    series: isAuthor ? null : optionalText(record, 'seriesTitle'),
    genres: switch (record['genres']) {
      final List<Object?> list when !isAuthor => [
        for (final genre in list)
          if (genre is String && genre.trim().isNotEmpty) genre,
      ],
      _ => const [],
    },
    pageCount: isAuthor ? null : optionalPositive(record, 'pageCount'),
  );
}

bool _scans(JsonObject command, int authorId) {
  if (!const {
        'RefreshAuthor',
        'BulkRefreshAuthor',
        'RescanFolders',
      }.contains(command['name']) ||
      !const {'queued', 'started'}.contains(command['status'])) {
    return false;
  }
  final body = objectIn(command, 'body');
  if (body['authorId'] case final int one) return one == authorId;
  return switch (body['authorIds']) {
    final List<Object?> ids when ids.isNotEmpty => ids.contains(authorId),
    _ => true,
  };
}

String _resultField(MediaKind kind) =>
    kind == MediaKind.author ? 'author' : 'book';

String _foreignIdField(MediaKind kind) =>
    kind == MediaKind.author ? 'foreignAuthorId' : 'foreignBookId';

void _requireAddable(MediaKind kind) {
  if (kind != MediaKind.author && kind != MediaKind.book) {
    throw ArgumentError.value(kind, 'kind', 'Readarr adds authors and books');
  }
}
