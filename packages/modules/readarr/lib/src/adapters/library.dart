library;

import 'dart:convert';

import 'package:core/core.dart';

import '../api/readarr_api.dart';
import '../models/json_fields.dart';
import '../models/library_record.dart';
import '../models/media_record.dart';
import '../readarr_routes.dart';
import 'manage.dart';
import 'monitor_options.dart';
import 'queued_books.dart';

final class ReadarrLibraryAdapter implements UnmappedFilesEntry {
  ReadarrLibraryAdapter(this._api, this._cache)
    : _writes = ReadarrLibraryWrites(_api, _cache);

  final ReadarrApi _api;
  final CacheScope _cache;
  final ReadarrLibraryWrites _writes;

  @override
  MediaKind get itemKind => MediaKind.author;

  @override
  List<MonitorOption> get monitorOptions => readarrMonitorOptions;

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
        authorName: embeddedAuthorName(record),
        queue: QueueEffect.ofAll(queue.where((item) => item.itemRef == ref)),
        now: DateTime.now().toUtc(),
      );
      await _cache.put(entry);
      return book;
    });
  }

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
    final (read, authorEntry) = _author(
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
        authorName: read.title,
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
    required String? authorName,
    required QueueEffect queue,
    required DateTime now,
  }) {
    final book = readBook(
      record,
      ref: _api.bookRef(requireInt(record, 'id')),
      author: _api.authorRef(requireInt(record, 'authorId')),
      authorName: authorName,
      state: bookState(record, queue: queue, now: now),
    );
    return (book, _entry(book, record, now: now));
  }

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
    final record = _decode(entry);
    final authorId = entry.parentRemoteId ?? requireInt(record, 'authorId');
    var authorName = embeddedAuthorName(record);
    if (authorName == null) {
      final author = await _cache.entry(MediaKind.author, authorId);
      if (author != null) {
        authorName = optionalText(_decode(author), 'authorName');
      }
    }
    return readBook(
      record,
      ref: _api.bookRef(entry.remoteId),
      author: _api.authorRef(authorId),
      authorName: authorName,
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

ArgumentError _notOfThisRead(ItemRef ref) =>
    ArgumentError.value(ref.kind, 'kind', 'not an item of this read');

Future<Result<T, ServiceFailure>> _reading<T>(Future<T> Function() read) async {
  try {
    return Ok(await read());
  } on FormatException {
    return const Err(MalformedResponse());
  }
}
