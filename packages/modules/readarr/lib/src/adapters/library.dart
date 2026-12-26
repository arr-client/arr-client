library;

import 'dart:convert';

import 'package:core/core.dart';

import '../api/readarr_api.dart';
import '../models/json_fields.dart';
import '../models/library_record.dart';
import '../models/media_record.dart';
import '../readarr_routes.dart';
import 'library_ordering.dart';
import 'manage.dart';
import 'monitor_options.dart';
import 'queued_books.dart';
import 'series.dart';

final class ReadarrLibraryAdapter
    implements
        LibraryOrdering,
        RenameGated,
        LibraryShelves,
        AuthorSeriesEntry,
        UnmappedFilesEntry {
  ReadarrLibraryAdapter(this._api, this._cache)
    : _writes = ReadarrLibraryWrites(_api, _cache);

  final ReadarrApi _api;
  final CacheScope _cache;
  final ReadarrLibraryWrites _writes;

  @override
  MediaKind get itemKind => MediaKind.author;

  @override
  LibraryProvider get shelf => ReadarrBookShelf(this);

  @override
  ServiceResult<List<BookSeries>> seriesOfAuthor(ItemRef author) async {
    switch (await ReadarrSeries(_api).ofAuthor(author)) {
      case Ok(:final value):
        return Ok([
          for (final series in value)
            BookSeries(
              id: series.id,
              title: series.title,
              entries: [
                for (final entry in series.entries)
                  BookSeriesEntry(
                    bookId: entry.bookId,
                    order: entry.order,
                    position: entry.position,
                  ),
              ],
            ),
        ]);
      case Err(:final error):
        return Err(error);
    }
  }

  @override
  List<String> get sortFields => authorSortFields;

  @override
  List<String> get quickFilters => authorQuickFilters;

  @override
  List<String> get facetFields => authorFacetFields;

  @override
  Set<String> facet(String field, LibraryItem item) => authorFacet(field, item);

  @override
  LibraryFact? fact(String field, LibraryItem item, LibraryNames names) =>
      authorFact(field, item, names);

  @override
  bool matches(String filter, LibraryItem item) => authorMatches(filter, item);

  @override
  List<MonitorOption> get monitorOptions => readarrMonitorOptions;

  @override
  List<MonitorOption> get bulkMonitorOptions => readarrMonitorOptions;

  @override
  ServiceResult<void> bulkMonitoring(List<ItemRef> refs, String optionId) =>
      _writes.bulkMonitoring(refs, optionId);

  @override
  ServiceResult<void> renamingAllowed() => _writes.renamingAllowed();

  @override
  ServiceResult<void> bulkRename(List<ItemRef> refs) =>
      _writes.bulkRename(refs);

  @override
  ServiceResult<void> bulkDelete(
    List<ItemRef> refs, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) => _writes.bulkDelete(
    refs,
    deleteFiles: deleteFiles,
    addImportExclusion: addImportExclusion,
  );

  @override
  ServiceResult<List<LibraryItem>> list() async {
    final List<JsonObject> records;
    switch (await _api.authors()) {
      case Ok(:final value):
        records = value;
      case Err(:final error):
        return Err(error);
    }
    final List<QueueItem> queue;
    switch (await _queue()) {
      case Ok(:final value):
        queue = value;
      case Err(:final error):
        return Err(error);
    }
    final effects = authorEffects(queue);
    return _reading(() async {
      final now = DateTime.now().toUtc();
      final items = <LibraryItem>[];
      final entries = <CacheEntry>[];
      for (final record in records) {
        final (author, entry) = _author(
          record,
          queue:
              effects[_api.authorRef(requireInt(record, 'id'))] ??
              QueueEffect.none,
          now: now,
        );
        items.add(author);
        entries.add(entry);
      }
      await _cache.replace(MediaKind.author, entries);
      return items;
    });
  }

  @override
  ServiceResult<LibraryItem> item(ItemRef ref) => switch (ref.kind) {
    MediaKind.author => _oneAuthor(ref),
    MediaKind.book => _oneBook(ref),
    _ => throw _notOfThisRead(ref),
  };

  @override
  ServiceResult<List<LibraryItem>> children(ItemRef parent) {
    if (parent.kind != MediaKind.author) throw _notOfThisRead(parent);
    return _books(parent);
  }

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedList() => _reading(() async {
    final snapshot = await _cache.read(MediaKind.author);
    if (snapshot == null) return null;
    return Cached([
      for (final entry in snapshot.entries) _cachedAuthor(entry),
    ], fetchedAt: snapshot.fetchedAt);
  });

  @override
  ServiceResult<Cached<LibraryItem>?> cachedItem(ItemRef ref) {
    if (ref.kind != MediaKind.author && ref.kind != MediaKind.book) {
      throw _notOfThisRead(ref);
    }
    return _reading(() async {
      final entry = await _cache.entry(ref.kind, ref.remoteId);
      if (entry == null) return null;
      return Cached(
        entry.kind == MediaKind.author
            ? _cachedAuthor(entry)
            : await _cachedBook(entry),
        fetchedAt: entry.fetchedAt,
      );
    });
  }

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedChildren(ItemRef parent) {
    if (parent.kind != MediaKind.author) throw _notOfThisRead(parent);
    return _reading(() async {
      final snapshot = await _cache.read(
        MediaKind.book,
        parentRemoteId: parent.remoteId,
      );
      if (snapshot == null) return null;
      return Cached([
        for (final entry in snapshot.entries) await _cachedBook(entry),
      ], fetchedAt: snapshot.fetchedAt);
    });
  }

  @override
  ServiceResult<List<MediaFile>> files(ItemRef ref) {
    final read = switch (ref.kind) {
      MediaKind.author => _api.authorFiles,
      MediaKind.book => _api.bookFiles,
      _ => throw _notOfThisRead(ref),
    };
    return _files(ref, read(ref.remoteId));
  }

  @override
  ServiceResult<List<ServerOption>> options() async {
    final result = await _api.options();
    if (result case Ok(:final value)) await _cache.replaceOptions(value);
    return result;
  }

  @override
  ServiceResult<Cached<List<ServerOption>>?> cachedOptions() async =>
      Ok(await _cache.readOptions());

  @override
  ServiceResult<List<Credit>> credits(ItemRef ref) async => const Ok([]);

  @override
  ServiceResult<void> setMonitored(MediaTarget target, bool monitored) =>
      _writes.setMonitored(target, monitored);

  @override
  ServiceResult<void> applyMonitorOption(ItemRef ref, String optionId) =>
      _writes.applyMonitorOption(ref, optionId);

  @override
  ServiceResult<void> edit(ItemRef ref, ItemEdit changes) =>
      _writes.edit(ref, changes);

  @override
  ServiceResult<void> bulkEdit(List<ItemRef> refs, BulkEdit changes) =>
      _writes.bulkEdit(refs, changes);

  @override
  ServiceResult<void> delete(
    ItemRef ref, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) => _writes.delete(
    ref,
    deleteFiles: deleteFiles,
    addImportExclusion: addImportExclusion,
  );

  @override
  ServiceResult<void> deleteFile(MediaFile file) => _writes.deleteFile(file);

  @override
  ModuleRoute detailRoute(ItemRef ref) => itemRoute(ref);

  @override
  ModuleRoute get unmappedFilesRoute =>
      ModuleRoute(instanceId: _api.instanceId, path: unmappedPath);

  ServiceResult<List<MediaFile>> _files(
    ItemRef ref,
    ServiceResult<List<JsonObject>> answer,
  ) async => switch (await answer) {
    Ok(:final value) => _reading(() async => value.map(readFile).toList()),
    Err(:final error) => _gone(ref, error),
  };

  ServiceResult<LibraryItem> _oneAuthor(ItemRef ref) async {
    final JsonObject record;
    switch (await _api.author(ref.remoteId)) {
      case Ok(:final value):
        record = value;
      case Err(:final error):
        return _gone(ref, error);
    }
    final List<QueueItem> queue;
    switch (await _queue()) {
      case Ok(:final value):
        queue = value;
      case Err(:final error):
        return Err(error);
    }
    return _reading(() async {
      final (author, entry) = _author(
        record,
        queue: QueueEffect.ofAll(queue.where((item) => item.parent == ref)),
        now: DateTime.now().toUtc(),
      );
      await _cache.put(entry);
      return author;
    });
  }

  ServiceResult<LibraryItem> _oneBook(ItemRef ref) async {
    final JsonObject record;
    switch (await _api.book(ref.remoteId)) {
      case Ok(:final value):
        record = value;
      case Err(:final error):
        return _gone(ref, error);
    }
    final List<JsonObject> editions;
    switch (_notGone(await _api.editions(ref.remoteId))) {
      case Ok(:final value):
        editions = value;
      case Err(:final error):
        return Err(error);
    }
    final List<QueueItem> queue;
    switch (await _queue()) {
      case Ok(:final value):
        queue = value;
      case Err(:final error):
        return Err(error);
    }
    return _reading(() async {
      final (book, entry) = _book(
        {...record, 'editions': editions},
        author: _embeddedAuthor(record),
        queue: QueueEffect.ofAll(queue.where((item) => item.itemRef == ref)),
        now: DateTime.now().toUtc(),
      );
      await _cache.put(entry);
      return book;
    });
  }

  ServiceResult<List<LibraryItem>> _shelfList() async {
    final List<JsonObject> records;
    switch (await _api.allBooks()) {
      case Ok(:final value):
        records = value;
      case Err(:final error):
        return Err(_notGoneFailure(error));
    }
    final List<JsonObject> authors;
    switch (await _api.authors()) {
      case Ok(:final value):
        authors = value;
      case Err(:final error):
        return Err(_notGoneFailure(error));
    }
    final List<QueueItem> queue;
    switch (await _queue()) {
      case Ok(:final value):
        queue = value;
      case Err(:final error):
        return Err(error);
    }
    return _reading(() => _keepShelf(records, authors, queue));
  }

  Future<List<LibraryItem>> _keepShelf(
    List<JsonObject> records,
    List<JsonObject> authors,
    List<QueueItem> queue,
  ) async {
    final now = DateTime.now().toUtc();
    final queuedAuthors = authorEffects(queue);
    final byId = <int, JsonObject>{};
    final authorEntries = <CacheEntry>[];
    for (final record in authors) {
      final id = requireInt(record, 'id');
      byId[id] = record;
      authorEntries.add(
        _author(
          record,
          queue: queuedAuthors[_api.authorRef(id)] ?? QueueEffect.none,
          now: now,
        ).$2,
      );
    }
    final held = await _cache.read(MediaKind.book);
    final editions = <int, Object?>{
      for (final entry in held?.entries ?? const <CacheEntry>[])
        entry.remoteId: ?_decode(entry)['editions'],
    };
    final effects = bookEffects(queue);
    final items = <LibraryItem>[];
    final entries = <CacheEntry>[];
    for (final record in records) {
      final bookId = requireInt(record, 'id');
      final author = byId[requireInt(record, 'authorId')];
      final kept = held == null
          ? await _cachedEditions(bookId)
          : editions[bookId];
      final (book, entry) = _book(
        {...record, 'editions': ?kept},
        author: author,
        queue: effects[_api.bookRef(bookId)] ?? QueueEffect.none,
        now: now,
      );
      items.add(book);
      entries.add(entry);
    }
    await _cache.replace(MediaKind.author, authorEntries);
    await _cache.replace(MediaKind.book, entries);
    return items;
  }

  ServiceResult<Cached<List<LibraryItem>>?> _cachedShelf() =>
      _reading(() async {
        final snapshot = await _cache.read(MediaKind.book);
        if (snapshot == null) return null;
        final authors = await _cache.read(MediaKind.author);
        final byId = {
          for (final entry in authors?.entries ?? const <CacheEntry>[])
            entry.remoteId: _decode(entry),
        };
        return Cached([
          for (final entry in snapshot.entries)
            _readCachedBook(entry, byId[entry.parentRemoteId]),
        ], fetchedAt: snapshot.fetchedAt);
      });

  ServiceResult<List<LibraryItem>> _books(ItemRef parent) async {
    final id = parent.remoteId;
    final List<JsonObject> records;
    switch (await _api.books(id)) {
      case Ok(:final value):
        records = value;
      case Err(:final error):
        return _gone(parent, error);
    }
    final JsonObject author;
    switch (await _api.author(id)) {
      case Ok(:final value):
        author = value;
      case Err(:final error):
        return _gone(parent, error);
    }
    final List<QueueItem> queue;
    switch (await _queue()) {
      case Ok(:final value):
        queue = value;
      case Err(:final error):
        return Err(error);
    }
    return _reading(() => _keepBooks(parent, author, records, queue));
  }

  Future<List<LibraryItem>> _keepBooks(
    ItemRef parent,
    JsonObject author,
    List<JsonObject> records,
    List<QueueItem> queue,
  ) async {
    final effects = bookEffects(queue);
    final now = DateTime.now().toUtc();
    final (_, authorEntry) = _author(
      author,
      queue: QueueEffect.ofAll(queue.where((item) => item.parent == parent)),
      now: now,
    );
    final items = <LibraryItem>[];
    final entries = <CacheEntry>[];
    for (final record in records) {
      final bookId = requireInt(record, 'id');
      final (book, entry) = _book(
        {...record, 'editions': ?await _cachedEditions(bookId)},
        author: author,
        queue: effects[_api.bookRef(bookId)] ?? QueueEffect.none,
        now: now,
      );
      items.add(book);
      entries.add(entry);
    }
    await _cache.put(authorEntry);
    await _cache.replace(
      MediaKind.book,
      entries,
      parentRemoteId: parent.remoteId,
    );
    return items;
  }

  Result<T, ServiceFailure> _notGone<T>(Result<T, ServiceFailure> result) =>
      switch (result) {
        Err(error: NotFound()) => const Err(ServerError(statusCode: 404)),
        _ => result,
      };

  ServiceResult<List<QueueItem>> _queue() async => _notGone(await _api.queue());

  Future<Object?> _cachedEditions(int id) async {
    final entry = await _cache.entry(MediaKind.book, id);
    return entry == null ? null : _decode(entry)['editions'];
  }

  (Author, CacheEntry) _author(
    JsonObject record, {
    required QueueEffect queue,
    required DateTime now,
  }) {
    final author = readAuthor(
      record,
      _api.authorRef(requireInt(record, 'id')),
      authorState(record, queue: queue),
    );
    return (author, _entry(author, record, now: now));
  }

  (Book, CacheEntry) _book(
    JsonObject record, {
    required JsonObject? author,
    required QueueEffect queue,
    required DateTime now,
  }) {
    final book = _readBook(
      record,
      id: requireInt(record, 'id'),
      authorId: requireInt(record, 'authorId'),
      author: author,
      state: bookState(record, queue: queue, now: now),
    );
    return (book, _entry(book, record, now: now));
  }

  Book _readBook(
    JsonObject record, {
    required int id,
    required int authorId,
    required JsonObject? author,
    required ItemState state,
  }) {
    final source = author ?? const <String, Object?>{};
    return readBook(
      record,
      ref: _api.bookRef(id),
      author: _api.authorRef(authorId),
      authorName:
          optionalText(source, 'authorName') ?? embeddedAuthorName(record),
      authorSortName: optionalText(source, 'sortName'),
      qualityProfileId: optionalPositive(source, 'qualityProfileId'),
      state: state,
    );
  }

  JsonObject? _embeddedAuthor(JsonObject book) =>
      book['author'] is JsonObject ? objectIn(book, 'author') : null;

  CacheEntry _entry(
    LibraryItem item,
    JsonObject record, {
    required DateTime now,
  }) => CacheEntry(
    instanceId: item.ref.instanceId,
    kind: item.ref.kind,
    remoteId: item.ref.remoteId,
    parentRemoteId: item.parent?.remoteId,
    sortTitle: item.sortTitle,
    state: item.state,
    monitored: item.monitored,
    qualityProfileId: item.qualityProfileId,
    tagIds: item.tagIds.toList(),
    addedAt: item.addedAt,
    rawJson: jsonEncode(record),
    fetchedAt: now,
  );

  Author _cachedAuthor(CacheEntry entry) =>
      readAuthor(_decode(entry), _api.authorRef(entry.remoteId), entry.state);

  Future<Book> _cachedBook(CacheEntry entry) async {
    final authorId =
        entry.parentRemoteId ?? requireInt(_decode(entry), 'authorId');
    final author = await _cache.entry(MediaKind.author, authorId);
    return _readCachedBook(entry, author == null ? null : _decode(author));
  }

  Book _readCachedBook(CacheEntry entry, JsonObject? author) {
    final record = _decode(entry);
    return _readBook(
      record,
      id: entry.remoteId,
      authorId: entry.parentRemoteId ?? requireInt(record, 'authorId'),
      author: author ?? _embeddedAuthor(record),
      state: entry.state,
    );
  }

  JsonObject _decode(CacheEntry entry) => asObject(jsonDecode(entry.rawJson));

  Future<Result<T, ServiceFailure>> _gone<T>(
    ItemRef ref,
    ServiceFailure failure,
  ) async {
    if (failure is NotFound) await _cache.remove(ref.kind, ref.remoteId);
    return Err(failure);
  }
}

final class ReadarrBookShelf implements LibraryOrdering {
  ReadarrBookShelf(this._library);

  final ReadarrLibraryAdapter _library;

  @override
  MediaKind get itemKind => MediaKind.book;

  @override
  List<String> get sortFields => bookSortFields;

  @override
  List<String> get quickFilters => bookQuickFilters;

  @override
  List<String> get facetFields => bookFacetFields;

  @override
  Set<String> facet(String field, LibraryItem item) => bookFacet(field, item);

  @override
  LibraryFact? fact(String field, LibraryItem item, LibraryNames names) =>
      bookFact(field, item);

  @override
  bool matches(String filter, LibraryItem item) =>
      bookMatches(filter, item, DateTime.now().toUtc());

  @override
  ServiceResult<List<LibraryItem>> list() => _library._shelfList();

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedList() =>
      _library._cachedShelf();

  @override
  ServiceResult<LibraryItem> item(ItemRef ref) => _library.item(ref);

  @override
  ServiceResult<Cached<LibraryItem>?> cachedItem(ItemRef ref) =>
      _library.cachedItem(ref);

  @override
  ServiceResult<List<LibraryItem>> children(ItemRef parent) =>
      _library.children(parent);

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedChildren(ItemRef parent) =>
      _library.cachedChildren(parent);

  @override
  ServiceResult<List<MediaFile>> files(ItemRef ref) => _library.files(ref);

  @override
  ServiceResult<List<ServerOption>> options() => _library.options();

  @override
  ServiceResult<Cached<List<ServerOption>>?> cachedOptions() =>
      _library.cachedOptions();

  @override
  ServiceResult<List<Credit>> credits(ItemRef ref) => _library.credits(ref);

  @override
  List<MonitorOption> get monitorOptions => _library.monitorOptions;

  @override
  ServiceResult<void> setMonitored(MediaTarget target, bool monitored) =>
      _library.setMonitored(target, monitored);

  @override
  ServiceResult<void> applyMonitorOption(ItemRef ref, String optionId) =>
      _library.applyMonitorOption(ref, optionId);

  @override
  ServiceResult<void> edit(ItemRef ref, ItemEdit changes) =>
      _library.edit(ref, changes);

  @override
  ServiceResult<void> bulkEdit(List<ItemRef> refs, BulkEdit changes) =>
      _library.bulkEdit(refs, changes);

  @override
  ServiceResult<void> delete(
    ItemRef ref, {
    required bool deleteFiles,
    required bool addImportExclusion,
  }) => _library.delete(
    ref,
    deleteFiles: deleteFiles,
    addImportExclusion: addImportExclusion,
  );

  @override
  ServiceResult<void> deleteFile(MediaFile file) => _library.deleteFile(file);

  @override
  ModuleRoute detailRoute(ItemRef ref) => _library.detailRoute(ref);
}

ServiceFailure _notGoneFailure(ServiceFailure failure) =>
    failure is NotFound ? const ServerError(statusCode: 404) : failure;

ArgumentError _notOfThisRead(ItemRef ref) =>
    ArgumentError.value(ref.kind, 'kind', 'not an item of this read');

Future<Result<T, ServiceFailure>> _reading<T>(Future<T> Function() read) async {
  try {
    return Ok(await read());
  } on FormatException {
    return const Err(MalformedResponse());
  }
}
