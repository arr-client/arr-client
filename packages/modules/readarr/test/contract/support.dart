import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/readarr_module.dart';

import '../allow_list.dart';

const instanceId = 'i1';

const recordedVersion = '0.4.18.2805';

const bookshelfVersion = '0.4.21.182';

Object? _decode(String name, String version) =>
    jsonDecode(File('test/fixtures/$version/$name.json').readAsStringSync());

List<Map<String, Object?>> records(
  String name, [
  String version = recordedVersion,
]) => (_decode(name, version)! as List<Object?>).cast<Map<String, Object?>>();

Map<String, Object?> record(String name, [String version = recordedVersion]) =>
    _decode(name, version)! as Map<String, Object?>;

List<Map<String, Object?>> pageRecords(String name) =>
    (record(name)['records']! as List<Object?>).cast<Map<String, Object?>>();

Map<String, Object?> byId(List<Map<String, Object?>> list, int id) =>
    list.singleWhere((record) => record['id'] == id);

ItemRef authorRef(int id) =>
    ItemRef(instanceId: instanceId, kind: MediaKind.author, remoteId: id);

ItemRef bookRef(int id) =>
    ItemRef(instanceId: instanceId, kind: MediaKind.book, remoteId: id);

MediaTarget author([int id = 1]) => MediaTarget(authorRef(id));

MediaTarget book([int id = 8]) => MediaTarget(bookRef(id));

const movie = MediaTarget(
  ItemRef(instanceId: instanceId, kind: MediaKind.movie, remoteId: 1),
);

const elsewhere = ItemRef(
  instanceId: 'i2',
  kind: MediaKind.author,
  remoteId: 1,
);

List<Map<String, Object?>> found(
  List<Map<String, Object?>> results,
  String kind,
) => [
  for (final result in results)
    if (result[kind] case final Map<String, Object?> record) record,
];

List<String> _messages(String body) {
  final Object? json;
  try {
    json = jsonDecode(body);
  } on FormatException {
    return const [];
  }
  return [
    if (json is List<Object?>)
      for (final entry in json)
        if (entry case {'errorMessage': final String message}) message,
    if (json case {'message': final String message}) message,
  ];
}

Result<ServiceResponse, HttpError> _answer(
  int status,
  String body, {
  String contentType = 'application/json; charset=utf-8',
  bool write = false,
}) {
  final response = ServiceResponse(
    statusCode: status,
    headers: {
      'content-type': [contentType],
    },
    bytes: Uint8List.fromList(utf8.encode(body)),
  );
  final failure = switch (status) {
    >= 200 && < 300 when contentType.startsWith('text/html') =>
      const ProxyInterception(),
    >= 200 && < 300 => null,
    400 || 422 => Validation(_messages(body)),
    401 => const AuthFailed(),
    403 => const Forbidden(),
    404 => const NotFound(),
    409 => const Conflict(),
    502 || 504 when write => const OutcomeUnknown(),
    _ => ServerError(statusCode: status),
  };
  return failure == null
      ? Ok(response)
      : Err(HttpError(failure, response: response));
}

const commandFixtures = {
  'BookSearch': 'manage_command_search_book',
  'AuthorSearch': 'manage_command_search_author',
  'RefreshAuthor': 'manage_command_refresh_author',
  'RefreshBook': 'manage_command_refresh_book',
  'RescanFolders': 'manage_command_rescan',
  'ManualImport': 'activity_command_manualimport',
  'RenameAuthor': 'manage_command_rename_author',
  'RenameFiles': 'command_rename_files',
  'RetagFiles': 'command_retag_files',
};

const libraryCommandFixtures = {
  'RefreshAuthor': 'library_command_refresh_all',
  'RssSync': 'library_command_rss_sync',
  'MissingBookSearch': 'library_command_missing_search',
};

class FakeReadarr implements ServiceHttpClient {
  final authors = records('author');

  final books = [...records('book_author_1'), ...records('book_author_2')];

  final editions = {
    8: records('edition_book_8'),
    10: records('edition_book_10'),
  };
  final bookFiles = records('bookfile_author_1');

  List<Map<String, Object?>> series = [];

  void holdPage({String version = recordedVersion}) {
    authors
      ..clear()
      ..add(record('page_author', version));
    books
      ..clear()
      ..addAll(records('page_books', version));
    bookFiles.clear();
    editions.clear();
    series = records('page_series', version);
    if (version == recordedVersion) {
      bookFiles.addAll(records('page_bookfiles'));
      editions[1] = records('page_editions');
    }
  }

  final queue = pageRecords('activity_queue');

  List<Map<String, Object?>> unmapped = [];

  List<Map<String, Object?>>? unmappedRoots;

  final history = pageRecords('activity_history');

  final historySince = records('activity_history_since');
  final blocklist = pageRecords('activity_blocklist');
  final calendar = records('overview_calendar');
  final wantedMissing = pageRecords('overview_wanted_missing');
  final wantedCutoff = pageRecords('overview_wanted_cutoff');
  final qualityProfiles = records('qualityprofile');
  final metadataProfiles = records('metadataprofile');
  final rootFolders = records('rootfolder');
  final tags = records('tag');
  List<Map<String, Object?>> health = records('overview_health');
  List<Map<String, Object?>> diskSpace = records('overview_diskspace');
  List<Map<String, Object?>> manualImport = records('activity_manualimport');
  List<Map<String, Object?>> reprocessed = records(
    'activity_manualimport_reprocess',
  );

  List<Map<String, Object?>> search = records('search');
  static const searchTerm = 'frankenstein';

  List<Map<String, Object?>> searchById = records('search_existing');

  Map<String, Object?> command = record('manage_command_status');

  List<Map<String, Object?>> commands = [];

  Map<String, Object?> naming = record('config_naming_renaming');

  Map<String, Object?> metadataProvider = record('config_metadataprovider');

  List<Map<String, Object?>> renamePreview = records('rename_preview_empty');

  List<Map<String, Object?>> retagPreview = records('retag_preview_empty');

  void holdAudioBooks() {
    final held = records('book_audio');
    final ids = {for (final book in held) book['id']};
    books
      ..removeWhere((book) => ids.contains(book['id']))
      ..addAll([
        for (final book in held) {...book, 'title': 'Audio book ${book['id']}'},
      ]);
    final files = records('bookfile_audio');
    final taken = {for (final file in files) file['id']};
    bookFiles
      ..removeWhere((file) => taken.contains(file['id']))
      ..addAll(files);
    rootFolders.first['path'] = '/redacted';
    editions[15] = [
      for (final edition in records('edition_book_audio'))
        {...edition, 'title': 'Edition ${edition['id']}'},
    ];
  }

  static const addedId = 99;

  final requests = <ServiceRequest>[];

  Result<ServiceResponse, HttpError>? always;

  Result<ServiceResponse, HttpError>? writeAnswer;

  final writeAnswers = <String, Result<ServiceResponse, HttpError>>{};

  final overrides = <String, Result<ServiceResponse, HttpError>>{};

  String? holdPath;

  Completer<void>? holdRead;

  void goOffline() => always = const Err(HttpError(Unreachable()));

  Iterable<ServiceRequest> get writes =>
      requests.where((request) => request.method != HttpMethod.get);

  static Result<ServiceResponse, HttpError> body(
    String body, {
    int status = 200,
    String contentType = 'application/json; charset=utf-8',
    bool write = false,
  }) => _answer(status, body, contentType: contentType, write: write);

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    expect(request.path, startsWith('api/v1/'));
    final path = request.path.substring('api/v1/'.length);
    if (request.method != HttpMethod.get) {
      return always ??
          writeAnswers[path] ??
          writeAnswer ??
          _written(request, path);
    }
    final gate = holdRead;
    if (gate != null && path == holdPath) {
      holdRead = null;
      await gate.future;
    }
    return always ?? overrides[path] ?? _read(path, request.query);
  }

  Result<ServiceResponse, HttpError> _written(
    ServiceRequest request,
    String path,
  ) {
    Result<ServiceResponse, HttpError> ok(String body, [int status = 200]) =>
        _answer(status, body, write: true);

    switch ((request.method, path)) {
      case (HttpMethod.post, 'author'):
        final sent = sentBody(request)! as Map<String, Object?>;
        if (_holds(authors, 'foreignAuthorId', sent)) {
          return ok(jsonEncode(records('author_add_exists')), 400);
        }
        return ok(
          jsonEncode({
            ...record('author_add'),
            'foreignAuthorId': sent['foreignAuthorId'],
            'id': addedId,
          }),
          201,
        );
      case (HttpMethod.post, 'book'):
        final sent = sentBody(request)! as Map<String, Object?>;
        if (_holds(books, 'foreignBookId', sent)) {
          return ok(jsonEncode(record('book_add_exists')), 409);
        }
        return ok(
          jsonEncode({
            ...record('book_add'),
            'foreignBookId': sent['foreignBookId'],
            'id': addedId,
          }),
          201,
        );
      case (HttpMethod.post, 'command'):
        final sent = sentBody(request)! as Map<String, Object?>;
        if (sent['filter'] == 'matched' ||
            sent.containsKey('replaceExistingFiles')) {
          return ok(jsonEncode(command), 201);
        }
        final fixtures = sent.length == 1
            ? libraryCommandFixtures
            : commandFixtures;
        return ok(jsonEncode(record(fixtures[sent['name']]!)), 201);
      case (HttpMethod.post, 'release'):
        return ok(jsonEncode(sentBody(request)));
      case (HttpMethod.post, 'manualimport'):
        final paths = {
          for (final file in sentBody(request)! as List<Object?>)
            (file! as Map<String, Object?>)['path'],
        };
        return ok(
          jsonEncode([
            for (final file in reprocessed)
              if (paths.contains(file['path'])) file,
          ]),
          202,
        );
      case (HttpMethod.post, 'bookshelf'):
        return ok(jsonEncode(sentBody(request)), 202);
      case (HttpMethod.put, 'book/monitor'):
        final sent = sentBody(request)! as Map<String, Object?>;
        final ids = sent['bookIds']! as List<Object?>;
        if (!ids.every((id) => books.any((book) => book['id'] == id))) {
          return ok(
            '{"message":"Expected query to return 1 rows but returned 0"}',
            500,
          );
        }
        return ok('[]', 202);
      case (HttpMethod.put, 'author/editor'):
        return ok('[]', 202);
      case (HttpMethod.put, 'bookfile/editor'):
        return ok(jsonEncode(records('bookfile_editor_accepted')), 202);
      case (HttpMethod.delete, 'queue/bulk' || 'blocklist/bulk'):
        return ok('{}');
    }
    final known = switch (request.method) {
      HttpMethod.put => RegExp(r'^(author|book)/\d+$'),
      HttpMethod.delete => RegExp(
        r'^(author|book|bookfile|queue|blocklist)/\d+$',
      ),
      HttpMethod.post => RegExp(r'^(queue/grab|history/failed)/\d+$'),
      _ => null,
    };
    if (known == null || !known.hasMatch(path)) {
      fail('not a write of the module: ${request.method.name} $path');
    }
    if (request.method == HttpMethod.put &&
        path.startsWith('book/') &&
        (sentBody(request)! as Map<String, Object?>)['editions'] == null) {
      return ok(jsonEncode(record('book_put_without_editions')), 500);
    }
    return ok('', request.method == HttpMethod.put ? 202 : 200);
  }

  bool _holds(
    List<Map<String, Object?>> held,
    String field,
    Map<String, Object?> sent,
  ) => held.any((item) => item[field] == sent[field]);

  Result<ServiceResponse, HttpError> _read(
    String path,
    Map<String, List<String>> query,
  ) {
    String? one(String name) => query[name]?.single;
    int? number(String name) => switch (one(name)) {
      final value? => int.parse(value),
      null => null,
    };
    Set<int>? numbers(String name) =>
        query[name]?.expand((value) => value.split(',')).map(int.parse).toSet();
    List<Map<String, Object?>> asked(Iterable<Map<String, Object?>> list) => [
      for (final record in list)
        {
          for (final MapEntry(:key, :value) in record.entries)
            if (!const {'author', 'book'}.contains(key) ||
                one(key == 'author' ? 'includeAuthor' : 'includeBook') ==
                    'true')
              key: value,
        },
    ];
    bool has(List<Map<String, Object?>> list, int? id) =>
        list.any((item) => item['id'] == id);
    final missing = _json({'message': 'NotFound'}, 404);

    List<Map<String, Object?>> events(List<Map<String, Object?>> all) {
      final types = numbers('eventType');
      return [
        for (final event in all)
          if (types == null || types.contains(eventNumber(event['eventType'])))
            event,
      ];
    }

    switch (path) {
      case 'author':
        return _json(authors);
      case 'series':
        return _json([
          for (final item in series)
            if (number('authorId') == 1) item,
        ]);
      case 'command':
        return _json(commands);
      case 'config/naming':
        return _json(naming);
      case 'config/metadataprovider':
        return _json(metadataProvider);
      case 'rename':
        return _json(renamePreview);
      case 'retag':
        return _json(retagPreview);
      case 'book':
        final ids = numbers('bookIds');
        final authorId = number('authorId');
        if (authorId != null && !has(authors, authorId)) return missing;
        if (ids != null) {
          final held = ids.where((id) => has(books, id)).length;
          if (held != ids.length) {
            return _json({
              'message':
                  'Expected query to return ${ids.length} rows but '
                  'returned $held',
            }, 500);
          }
        }
        return _json([
          for (final book in books)
            if ((authorId == null || book['authorId'] == authorId) &&
                (ids == null || ids.contains(book['id'])))
              book,
        ]);
      case 'edition':
        return _json(editions[number('bookId')] ?? const []);
      case 'bookfile':
        final ids = numbers('bookFileIds');
        final bookId = number('bookId');
        final authorId = number('authorId');
        if (one('unmapped') == 'true') return _json(unmapped);
        if (bookId != null && !has(books, bookId)) return missing;
        if (authorId != null && !has(authors, authorId)) return missing;
        return _json([
          for (final file in bookFiles)
            if ((bookId == null || file['bookId'] == bookId) &&
                (authorId == null || file['authorId'] == authorId) &&
                (ids == null || ids.contains(file['id'])))
              file,
        ]);
      case 'search':
        return _search(one('term')!);
      case 'queue':
        return _page(
          asked(
            queue.where(
              (item) =>
                  one('includeUnknownAuthorItems') == 'true' ||
                  item['authorId'] != null,
            ),
          ),
          query,
        );
      case 'queue/details':
        final ids = numbers('bookIds');
        final authorId = number('authorId');
        return _json(
          asked(
            queue.where(
              (item) =>
                  (authorId == null || item['authorId'] == authorId) &&
                  (ids == null || ids.contains(item['bookId'])),
            ),
          ),
        );
      case 'history':
        final bookId = number('bookId');
        final matches = asked(
          events(history).where((e) => bookId == null || e['bookId'] == bookId),
        );
        return _page(
          one('sortDirection') == 'ascending'
              ? matches.reversed.toList()
              : matches,
          query,
        );
      case 'history/since':
        final since = DateTime.parse(one('date')!);
        return _json(
          asked(
            events(historySince).where(
              (e) => !DateTime.parse(e['date']! as String).isBefore(since),
            ),
          ),
        );
      case 'history/author':
        final authorId = number('authorId');
        final bookId = number('bookId');
        if (!has(authors, authorId)) return missing;
        return _json([
          for (final event in asked(
            history.where(
              (e) =>
                  e['authorId'] == authorId &&
                  (bookId == null || e['bookId'] == bookId),
            ),
          ))
            {
              for (final MapEntry(:key, :value) in event.entries)
                if (key != 'book' || bookId != null) key: value,
            },
        ]);
      case 'blocklist':
        return _page(blocklist, query);
      case 'calendar':
        return _json(
          asked(
            calendar.where(
              (b) =>
                  one('unmonitored') == 'true' ||
                  b['monitored'] == true &&
                      (b['author'] as Map<String, Object?>?)?['monitored'] !=
                          false,
            ),
          ),
        );
      case 'wanted/missing':
        return _page(asked(wantedMissing), query);
      case 'wanted/cutoff':
        return _page(asked(wantedCutoff), query);
      case 'release':
        return _json(
          records(
            query.containsKey('bookId')
                ? 'manage_releases_book'
                : 'manage_releases',
          ),
        );
      case 'manualimport':
        return _json(manualImport);
      case 'qualitydefinition':
        return _json(records('qualitydefinition'));
      case 'qualityprofile':
        return _json(qualityProfiles);
      case 'metadataprofile':
        return _json(metadataProfiles);
      case 'rootfolder':
        return _json(unmappedRoots ?? rootFolders);
      case 'tag':
        return _json(tags);
      case 'health':
        return _json(health);
      case 'diskspace':
        return _json(diskSpace);
      case 'system/status':
        return _json(record('system_status'));
    }
    if (path == 'command/${command['id']}') return _json(command);
    if (RegExp(r'^(author|book)/(\d+)$').firstMatch(path) case final match?) {
      final isAuthor = match[1] == 'author';
      final held = isAuthor ? authors : books;
      final matches = held.where((item) => item['id'] == int.parse(match[2]!));
      if (matches.isEmpty) return missing;
      final item = matches.single;
      return _json(
        isAuthor
            ? item
            : {...item, 'author': byId(authors, item['authorId']! as int)},
      );
    }
    return missing;
  }

  Result<ServiceResponse, HttpError> _search(String term) {
    if (term == searchTerm) return _json(search);
    return _json(
      [
        for (final result in [...searchById, ...search])
          if (result case {'author': {'foreignAuthorId': final Object? id}}
              when term == 'author:$id')
            result
          else if (result case {'book': {'foreignBookId': final Object? id}}
              when term == 'work:$id')
            result,
      ].take(1).toList(),
    );
  }

  Result<ServiceResponse, HttpError> _json(Object? json, [int status = 200]) =>
      _answer(status, jsonEncode(json));

  Result<ServiceResponse, HttpError> _page(
    List<Map<String, Object?>> all,
    Map<String, List<String>> query,
  ) {
    final page = int.parse(query['page']?.single ?? '1');
    final pageSize = int.parse(query['pageSize']?.single ?? '10');
    return _json({
      'page': page,
      'pageSize': pageSize,
      'totalRecords': all.length,
      'records': all.sublist(
        min((page - 1) * pageSize, all.length),
        min(page * pageSize, all.length),
      ),
    });
  }
}

int eventNumber(Object? word) => const {
  'unknown': 0,
  'grabbed': 1,
  'bookFileImported': 3,
  'downloadFailed': 4,
  'bookFileDeleted': 5,
  'bookFileRenamed': 6,
  'bookImportIncomplete': 7,
  'downloadImported': 8,
  'bookFileRetagged': 9,
  'downloadIgnored': 10,
}[word]!;

class FakeCache implements CacheScope {
  final _entries = <(MediaKind, int), CacheEntry>{};
  final _fetches = <(MediaKind, int?), DateTime>{};

  static const _children = {MediaKind.author: MediaKind.book};

  Duration age = Duration.zero;

  @override
  Future<CacheSnapshot?> read(MediaKind kind, {int? parentRemoteId}) async {
    final recorded = _fetches[(kind, parentRemoteId)];
    if (recorded == null) return null;
    final fetchedAt = recorded.subtract(age);
    final entries =
        [
          for (final entry in _entries.values)
            if (entry.kind == kind &&
                (parentRemoteId == null ||
                    entry.parentRemoteId == parentRemoteId))
              entry,
        ]..sort((a, b) {
          final byTitle = a.sortTitle.compareTo(b.sortTitle);
          return byTitle != 0 ? byTitle : a.remoteId.compareTo(b.remoteId);
        });
    return CacheSnapshot(entries: entries, fetchedAt: fetchedAt);
  }

  @override
  Future<CacheEntry?> entry(MediaKind kind, int remoteId) async {
    final held = _entries[(kind, remoteId)];
    if (held == null || age == Duration.zero) return held;
    return CacheEntry(
      instanceId: held.instanceId,
      kind: held.kind,
      remoteId: held.remoteId,
      parentRemoteId: held.parentRemoteId,
      sortTitle: held.sortTitle,
      state: held.state,
      monitored: held.monitored,
      qualityProfileId: held.qualityProfileId,
      tagIds: held.tagIds,
      addedAt: held.addedAt,
      rawJson: held.rawJson,
      fetchedAt: held.fetchedAt.subtract(age),
    );
  }

  @override
  Future<void> replace(
    MediaKind kind,
    List<CacheEntry> entries, {
    int? parentRemoteId,
  }) async {
    for (final entry in entries) {
      _check(entry);
      expect(entry.kind, kind);
      if (parentRemoteId != null) {
        expect(entry.parentRemoteId, parentRemoteId);
      }
    }
    final kept = {for (final entry in entries) entry.remoteId};
    final gone = [
      for (final entry in _entries.values)
        if (entry.kind == kind &&
            (parentRemoteId == null ||
                entry.parentRemoteId == parentRemoteId) &&
            !kept.contains(entry.remoteId))
          entry.remoteId,
    ];
    for (final id in gone) {
      _drop(kind, id);
    }
    for (final entry in entries) {
      _entries[(kind, entry.remoteId)] = entry;
    }
    final now = DateTime.now().toUtc();
    if (parentRemoteId == null) {
      _fetches.removeWhere((key, _) => key.$1 == kind);
    }
    _fetches[(kind, parentRemoteId)] = now;
  }

  @override
  Future<void> put(CacheEntry entry) async {
    _check(entry);
    final before = _entries[(entry.kind, entry.remoteId)];
    _entries[(entry.kind, entry.remoteId)] = entry;
    if (before == null ||
        before.rawJson != entry.rawJson ||
        before.state != entry.state ||
        before.monitored != entry.monitored) {
      _changes.add(
        ItemRef(
          instanceId: instanceId,
          kind: entry.kind,
          remoteId: entry.remoteId,
        ),
      );
    }
  }

  @override
  Future<void> remove(MediaKind kind, int remoteId) async {
    _drop(kind, remoteId);
    _removals.add(
      ItemRef(instanceId: instanceId, kind: kind, remoteId: remoteId),
    );
  }

  void _drop(MediaKind kind, int remoteId) {
    _entries.remove((kind, remoteId));
    final child = _children[kind];
    if (child == null) return;
    _fetches.remove((child, remoteId));
    final under = [
      for (final entry in _entries.values)
        if (entry.kind == child && entry.parentRemoteId == remoteId)
          entry.remoteId,
    ];
    for (final id in under) {
      _drop(child, id);
    }
  }

  final _removals = StreamController<ItemRef>.broadcast();
  final _changes = StreamController<ItemRef>.broadcast();

  @override
  Stream<ItemRef> get changes => _changes.stream;

  @override
  Stream<ItemRef> get removals => _removals.stream;

  Cached<List<ServerOption>>? _options;

  @override
  Future<Cached<List<ServerOption>>?> readOptions() async => _options;

  @override
  Future<void> replaceOptions(List<ServerOption> options) async =>
      _options = Cached(options, fetchedAt: DateTime.now().toUtc());

  final documents = <String, Cached<String>>{};

  @override
  Future<Cached<String>?> readDocument(String name) async => documents[name];

  @override
  Future<void> writeDocument(String name, String body) async =>
      documents[name] = Cached(body, fetchedAt: DateTime.now().toUtc());

  void _check(CacheEntry entry) => expect(entry.instanceId, instanceId);
}

class _FakeArtwork extends Fake implements ArtworkLoader {}

class _FakeNavigator extends Fake implements AppNavigator {}

class _FakeLogger implements Logger {
  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {}
}

class Harness {
  Harness({
    FakeReadarr? server,
    ArtworkLoader? artwork,
    AppNavigator? navigator,
    CoversLayoutScope? booksLayout,
  }) : server = server ?? FakeReadarr() {
    context = InstanceContext(
      instance: Instance(
        id: instanceId,
        profileId: 'p1',
        name: 'Home',
        serviceType: 'readarr',
        url: Uri.parse('http://server.test/readarr'),
        authKind: AuthKind.apiKey,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
      http: AllowListClient(allowList, this.server),
      artwork: artwork ?? _FakeArtwork(),
      navigator: navigator ?? _FakeNavigator(),
      cache: cache,
      logger: _FakeLogger(),
      booksLayout: booksLayout,
    );
  }

  final FakeReadarr server;
  final cache = FakeCache();

  late final InstanceContext context;

  LibraryProvider get library => _capability<LibraryProvider>();

  HistoryProvider get history => _capability<HistoryProvider>();

  LookupProvider get lookup => _capability<LookupProvider>();

  QueueProvider get queue => _capability<QueueProvider>();

  CalendarProvider get calendar => _capability<CalendarProvider>();

  WantedProvider get wanted => _capability<WantedProvider>();

  HealthProvider get health => _capability<HealthProvider>();

  CommandProvider get commands => _capability<CommandProvider>();

  ReleaseProvider get releases => _capability<ReleaseProvider>();

  List<String> get asked => [
    for (final request in server.requests)
      '${request.method.name} ${request.path}',
  ];

  T _capability<T extends Capability>() {
    final found = ReadarrModule().capability<T>(context);
    expect(found, isNotNull, reason: 'Readarr provides $T');
    return found!;
  }
}

String line(HttpMethod method, String path) => '${method.name} api/v1/$path';

Object? sentBody(ServiceRequest request) =>
    jsonDecode(jsonEncode((request.body! as JsonBody).value));

Future<T> ok<T>(ServiceResult<T> result) async => switch (await result) {
  Ok(:final value) => value,
  Err(:final error) => fail('failed with ${error.runtimeType}'),
};

Future<ServiceFailure> failureOf<T>(ServiceResult<T> result) async =>
    switch (await result) {
      Ok() => fail('succeeded'),
      Err(:final error) => error,
    };

Future<void> expectProgrammingError(Future<Object?> Function() call) =>
    expectLater(Future.sync(call), throwsArgumentError);

final writeFailures = <String, (Result<ServiceResponse, HttpError>, Type)>{
  'an unreachable server': (const Err(HttpError(Unreachable())), Unreachable),
  'a rejected key': (FakeReadarr.body('', status: 401), AuthFailed),
  'a refusal': (FakeReadarr.body('', status: 403), Forbidden),
  'a server error': (
    FakeReadarr.body('{"message":"Example"}', status: 500),
    ServerError,
  ),
  'an unknown outcome': (
    const Err(HttpError(OutcomeUnknown())),
    OutcomeUnknown,
  ),
};
