/// A Lidarr and a Readarr, which answer what the app asks of them for music and
/// books, keep what it changes and remember every change it sent.
///
/// Both have the same shape. A *parent* is an artist or an author, a *child*
/// one of its albums or books. Parent 1 has children 1 to 3, of which child 1
/// has a file and child 3 is released today; parent 2 has children 4 to 7,
/// which are in the queue.
library;

import 'dart:convert';

import 'fake_server.dart';
import 'fake_services.dart';

/// A change the server received: its method and path below `/api/v1/`, its
/// query and its body.
typedef Write = ({
  String line,
  Map<String, String> query,
  Map<String, Object?>? body,
});

class FakeCollection {
  FakeCollection.music({required this.apiKey}) : music = true {
    _seed();
  }

  FakeCollection.books({required this.apiKey}) : music = false {
    _seed();
  }

  final String apiKey;
  final bool music;

  String get product => music ? 'Lidarr' : 'Readarr';
  String get version => music ? '3.1.6.5079' : '0.4.18.2805';
  String get parent => music ? 'artist' : 'author';
  String get child => music ? 'album' : 'book';
  String get parentId => '${parent}Id';
  String get childId => '${child}Id';
  String get fileResource => music ? 'trackfile' : 'bookfile';
  String get _fileEvent => music ? 'trackFile' : 'bookFile';
  String get _importEvent => '${_fileEvent}Imported';
  String get rootPath => music ? '/fake/music' : '/fake/books';
  String get quality => music ? 'FLAC' : 'EPUB';
  String get betterQuality => music ? 'FLAC 24bit' : 'AZW3';

  List<String> get parentNames => music
      ? const ['Amber Choir', 'Brass Beacon']
      : const ['Ada Quill', 'Basil Reed'];

  List<String> get childNames => music
      ? const [
          'Cedar Songs',
          'Dusk Signals',
          'Ember Waves',
          'Fallow Fields',
          'Glass Garden',
          'Hollow Hill',
          'Iron Isle',
        ]
      : const [
          'Copper Almanac',
          'Distant Shore',
          'Evening Tide',
          'Fern Hollow',
          'Gilded Gate',
          'Hidden Harbor',
          'Ivory Inn',
        ];

  String parentName(int id) => parentNames[id - 1];
  String childName(int id) => childNames[id - 1];

  /// What the lists that name an album or book among others call it.
  String fullName(int id) => '${parentName(_parentOf(id))} - ${childName(id)}';

  static int _parentOf(int child) => child <= 3 ? 1 : 2;

  final parents = <Map<String, Object?>>[];
  final children = <Map<String, Object?>>[];
  final files = <Map<String, Object?>>[];
  final queue = <Map<String, Object?>>[];
  final history = <Map<String, Object?>>[];
  final blocklist = <Map<String, Object?>>[];

  /// Every change received, oldest first.
  final writes = <Write>[];

  /// If set, the next change is refused with this message and not made.
  String? refuseNext;

  var _command = 0;
  final _commands = <int, String>{};

  Map<String, Object?> parentRecord(int id) =>
      parents.singleWhere((record) => record['id'] == id);

  Map<String, Object?> childRecord(int id) =>
      children.singleWhere((record) => record['id'] == id);

  /// A further import, of child [ofChild] of parent 1, at [date]. The server
  /// gives it before those it had.
  void imported(int ofChild, DateTime date) => history.insert(0, {
    'id': 100 + ofChild,
    parentId: 1,
    childId: ofChild,
    'eventType': _importEvent,
    'date': date.toUtc().toIso8601String(),
    'sourceTitle': '${childName(ofChild)}.Imported',
    'quality': _quality(1, quality),
  });

  void _seed() {
    final now = DateTime.now();
    String two(int number) => '$number'.padLeft(2, '0');
    // The day where the device is, as the calendar takes a release date.
    final today = '${now.year}-${two(now.month)}-${two(now.day)}T00:00:00Z';

    for (var id = 1; id <= parentNames.length; id++) {
      parents.add({
        'id': id,
        '${parent}Name': parentName(id),
        'sortName': parentName(id).toLowerCase(),
        'foreign${_capital(parent)}Id': 'own-$parent-$id',
        'monitored': true,
        'overview': 'An overview of ${parentName(id)}.',
        'path': '$rootPath/${parentName(id)}',
        'qualityProfileId': 1,
        'metadataProfileId': 1,
        'tags': [1],
        'images': [_image('poster', '/MediaCover/$id/poster.jpg')],
        // A field the app knows nothing about, which an edit must keep.
        'discogsNote': 'kept',
        'statistics': _statistics(
          wanted: id == 1 ? 3 : 4,
          present: id == 1 ? 1 : 0,
          size: id == 1 ? 3000000 : 0,
        ),
      });
    }

    const types = ['Album', 'EP', 'Single', 'Album', 'Album', 'Album', 'Album'];
    for (var id = 1; id <= childNames.length; id++) {
      final owner = _parentOf(id);
      final folder = music ? '/MediaCover/Albums' : '/MediaCover/Books';
      children.add({
        'id': id,
        parentId: owner,
        'title': childName(id),
        'foreign${_capital(child)}Id': 'own-$child-$id',
        'monitored': true,
        'overview': 'An overview of ${childName(id)}.',
        'releaseDate': switch (id) {
          3 => today,
          _ => '${2010 + id}-03-04T00:00:00Z',
        },
        if (music) 'albumType': types[id - 1],
        if (!music && id <= 2) 'seriesTitle': 'Tidewater #$id',
        'images': [_image('cover', '$folder/$id/cover.jpg')],
        'statistics': music
            // The first album has one of its two tracks.
            ? _statistics(
                wanted: 2,
                present: id == 1 ? 1 : 0,
                size: id == 1 ? 3000000 : 0,
              )
            : {
                'bookCount': 1,
                'bookFileCount': id == 1 ? 1 : 0,
                'sizeOnDisk': id == 1 ? 3000000 : 0,
              },
        'artist': ?(music ? _embedded(owner) : null),
        'author': ?(music ? null : _embedded(owner)),
        if (music)
          'releases': [
            {
              'id': id * 10,
              'title': 'Pressing ${id * 10}',
              'format': 'CD',
              'trackCount': 2,
              'monitored': true,
            },
          ],
      });
    }

    files.add({
      'id': 1,
      parentId: 1,
      childId: 1,
      'path': music
          ? '$rootPath/Amber Choir/Cedar Songs/01 Opening.flac'
          : '$rootPath/Ada Quill/Copper Almanac.epub',
      'size': 3000000,
      'quality': _quality(1, quality),
      if (music) 'mediaInfo': {'audioCodec': 'FLAC', 'audioChannels': 2},
    });

    Map<String, Object?> queued(
      int id,
      String title, {
      required int ofChild,
      String status = 'downloading',
      String severity = 'ok',
      String tracked = 'downloading',
      String? downloadId,
      Map<String, Object?> more = const {},
    }) => {
      'id': id,
      parentId: _parentOf(ofChild),
      childId: ofChild,
      'title': title,
      'status': status,
      'trackedDownloadStatus': severity,
      'trackedDownloadState': tracked,
      'size': 2000000000,
      'sizeleft': 1000000000,
      'protocol': 'torrent',
      'quality': _quality(1, quality),
      'downloadClient': 'qBittorrent',
      'downloadId': ?downloadId,
      ...more,
    };
    queue.addAll([
      queued(
        1,
        'Active.Download',
        ofChild: 4,
        downloadId: 'dl-1',
        more: {'timeleft': '00:10:00'},
      ),
      queued(
        2,
        'Stuck.Download',
        ofChild: 5,
        status: 'completed',
        severity: 'warning',
        tracked: 'importBlocked',
        downloadId: 'dl-2',
        more: {
          'sizeleft': 0,
          'statusMessages': [
            {
              'title': 'Stuck.Download',
              'messages': [
                'No files found are eligible for import in /fake/downloads',
                'The release was matched by its id, so it needs a manual import',
              ],
            },
          ],
        },
      ),
      queued(
        3,
        'Failing.Download',
        ofChild: 6,
        status: 'warning',
        severity: 'error',
        downloadId: 'dl-3',
        more: {'errorMessage': 'The download is stalled with no connections'},
      ),
      queued(4, 'Delayed.Release', ofChild: 7, status: 'delay'),
    ]);

    // Imported just now, and today also where that was before midnight: then
    // just after it, so that it stays newer than an import at midnight.
    var imported = now.subtract(const Duration(minutes: 1));
    final first = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(seconds: 1));
    if (imported.isBefore(first)) imported = first;
    Map<String, Object?> event(
      int id,
      String type,
      String title,
      DateTime date,
    ) => {
      'id': id,
      parentId: 1,
      childId: 1,
      'eventType': type,
      'date': date.toUtc().toIso8601String(),
      'sourceTitle': title,
      'quality': _quality(1, quality),
      'downloadId': 'old-$id',
      'data': {if (type == 'grabbed') 'indexer': 'Fake Indexer'},
    };
    DateTime ago(int days) => now.subtract(Duration(days: days));
    history.addAll([
      event(1, _importEvent, 'Cedar.Imported', imported),
      event(2, 'grabbed', 'Cedar.Grabbed', ago(2)),
      event(3, 'downloadFailed', 'Cedar.Failed', ago(3)),
      event(4, '${_fileEvent}Renamed', 'Cedar.Renamed', ago(4)),
      event(5, '${_fileEvent}Deleted', 'Cedar.Deleted', ago(5)),
      event(6, 'grabbed', 'Cedar.First.Grab', ago(6)),
    ]);

    for (final (id, title) in [
      (1, 'Blocked.One'),
      (2, 'Blocked.Two'),
      (3, 'Blocked.Three'),
    ]) {
      blocklist.add({
        'id': id,
        parentId: 1,
        '${child}Ids': [1],
        'sourceTitle': title,
        'date': ago(id).toUtc().toIso8601String(),
        'message': 'Reason of $title',
        'quality': _quality(1, quality),
        'protocol': 'torrent',
      });
    }
  }

  static String _capital(String word) =>
      '${word[0].toUpperCase()}${word.substring(1)}';

  static Map<String, Object?> _image(String type, String url) => {
    'coverType': type,
    'url': url,
  };

  static Map<String, Object?> _statistics({
    required int wanted,
    required int present,
    required int size,
  }) => {
    'trackCount': wanted,
    'trackFileCount': present,
    'bookCount': wanted,
    'bookFileCount': present,
    'sizeOnDisk': size,
  };

  static Map<String, Object?> _quality(int id, String name) => {
    'quality': {'id': id, 'name': name},
  };

  Map<String, Object?> _embedded(int id) => {
    'id': id,
    '${parent}Name': parentName(id),
  };

  List<Map<String, Object?>> _tracks(int album) => [
    for (final (index, title) in ['Opening', 'Closing'].indexed)
      {
        'id': album * 10 + index + 1,
        'artistId': _parentOf(album),
        'albumId': album,
        'title': title,
        'trackNumber': '${index + 1}',
        'absoluteTrackNumber': index + 1,
        'mediumNumber': 1,
        'duration': 200000,
        'hasFile': album == 1 && index == 0 && files.any((f) => f['id'] == 1),
        if (album == 1 && index == 0) 'trackFileId': 1,
      },
  ];

  // What a search finds, none of which the server has.
  List<Map<String, Object?>> _newParents() => [
    for (final (id, name) in [(1, 'Night Parade'), (2, 'Night Signal')])
      {
        '${parent}Name': name,
        'foreign${_capital(parent)}Id': 'new-$parent-$id',
        'overview': 'An overview of $name.',
        'images': const <Object?>[],
      },
  ];

  Map<String, Object?> _newChild() => {
    'title': 'Night Chorus',
    'foreign${_capital(child)}Id': 'new-$child-1',
    'releaseDate': '2024-01-02T00:00:00Z',
    'overview': 'An overview of Night Chorus.',
    'images': const <Object?>[],
    parent: {
      '${parent}Name': 'Night Walker',
      'foreign${_capital(parent)}Id': 'new-$parent-3',
    },
  };

  Reply call(ReceivedRequest request) {
    const base = '/api/v1/';
    if (!request.path.startsWith(base)) return const Reply(404);
    final path = request.path.substring(base.length);
    if (path.startsWith('mediacover/')) {
      return Reply.bytes(_picture, contentType: 'image/png');
    }
    if (request.headers['x-api-key'] != apiKey) return const Reply(401);
    final query = {
      for (final MapEntry(:key, :value) in request.query.entries)
        key: value.join(','),
    };
    if (request.method == 'GET') return _read(path, query);

    final Object? body = request.body.isEmpty ? null : jsonDecode(request.body);
    writes.add((
      line: '${request.method} $path',
      query: query,
      // Only the reprocessing of files sends a list.
      body: switch (body) {
        final Map<String, Object?> map => map,
        final List<Object?> list => {'files': list},
        _ => null,
      },
    ));
    if (refuseNext case final message?) {
      refuseNext = null;
      return Reply.json([
        {'errorMessage': message},
      ], status: 400);
    }
    return _write(request.method, path, query, body);
  }

  Reply _read(String path, Map<String, String> query) {
    int? number(String name) =>
        query[name] == null ? null : int.parse(query[name]!);
    bool of(Map<String, Object?> record) =>
        (number(parentId) == null || record[parentId] == number(parentId)) &&
        (number(childId) == null || record[childId] == number(childId));
    // Events and queue entries with the item they name, as both are asked.
    Map<String, Object?> named(Map<String, Object?> record) => {
      ...record,
      parent: _embedded(record[parentId]! as int),
      child: {
        'id': record[childId],
        'title': childName(record[childId]! as int),
      },
    };
    final wanted = [
      for (final record in children)
        if ((record['statistics']! as Map)[music
                ? 'trackFileCount'
                : 'bookFileCount'] ==
            0)
          record,
    ];

    if (path == 'system/status') {
      return Reply.json({'appName': product, 'version': version});
    }
    if (path == parent) return Reply.json(parents);
    if (path == 'history/$parent') {
      return Reply.json(history.where(of).map(named).toList());
    }
    if (path == child) {
      return Reply.json([
        for (final record in children)
          if (number(parentId) == null || record[parentId] == number(parentId))
            record,
      ]);
    }
    if (RegExp('^($parent|$child)/(\\d+)\$').firstMatch(path)
        case final match?) {
      final held = match[1] == parent ? parents : children;
      final found = held.where((r) => r['id'] == int.parse(match[2]!));
      return found.isEmpty ? const Reply(404) : Reply.json(found.single);
    }
    switch (path) {
      case 'track' when music:
        final release = number('albumReleaseId');
        return Reply.json(
          _tracks(release == null ? number('albumId')! : release ~/ 10),
        );
      case 'edition' when !music:
        final book = number('bookId')!;
        return Reply.json([
          {
            'bookId': book,
            'title': '${childName(book)}, first edition',
            'format': 'Hardcover',
            'isbn13': '9780000000011',
            'pageCount': 321,
            'monitored': true,
            'releaseDate': '2011-03-04T00:00:00Z',
          },
          {
            'bookId': book,
            'title': '${childName(book)}, pocket edition',
            'format': 'Paperback',
            'monitored': false,
          },
        ]);
      case 'queue':
        return Reply.json(page(queue));
      case 'queue/details':
        return Reply.json(queue.where(of).toList());
      case 'history':
        final events = [
          for (final event in history)
            if (of(event) &&
                (query['eventType'] != '3' ||
                    event['eventType'] == _importEvent))
              named(event),
        ];
        return Reply.json(page(events));
      case 'history/since':
        final since = DateTime.parse(query['date']!);
        return Reply.json([
          for (final event in history)
            if (!DateTime.parse(event['date']! as String).isBefore(since) &&
                (query['eventType'] != '3' ||
                    event['eventType'] == _importEvent))
              named(event),
        ]);
      case 'blocklist':
        return Reply.json(page(blocklist));
      case 'calendar':
        return Reply.json(children);
      case 'wanted/missing':
        return Reply.json(page(wanted));
      case 'wanted/cutoff':
        return Reply.json(page([childRecord(1)]));
      case 'qualityprofile':
        return Reply.json([
          {'id': 1, 'name': 'Standard Quality'},
          {'id': 2, 'name': 'High Quality'},
        ]);
      case 'metadataprofile':
        return Reply.json([
          {'id': 1, 'name': 'Standard Metadata'},
          {'id': 2, 'name': 'Extended Metadata'},
        ]);
      case 'rootfolder':
        return Reply.json([
          {'id': 1, 'path': rootPath, 'accessible': true},
          {'id': 2, 'path': '$rootPath-two', 'accessible': true},
        ]);
      case 'tag':
        return Reply.json([
          {'id': 1, 'label': 'family'},
          {'id': 2, 'label': 'travel'},
        ]);
      case 'qualitydefinition':
        return Reply.json([_quality(1, quality), _quality(2, betterQuality)]);
      case 'health' || 'diskspace':
        return Reply.json(const <Object?>[]);
      case 'artist/lookup' when music:
        return Reply.json(_newParents());
      case 'album/lookup' when music:
        return Reply.json([_newChild()]);
      case 'search' when !music:
        return Reply.json([
          for (final author in _newParents()) {'author': author},
          {'book': _newChild()},
        ]);
      case 'release':
        return Reply.json(_releases);
      case 'manualimport':
        return Reply.json(_importFiles());
    }
    if (path == fileResource) return Reply.json(files.where(of).toList());
    if (RegExp(r'^command/(\d+)$').firstMatch(path) case final match?) {
      final id = int.parse(match[1]!);
      return Reply.json({
        'id': id,
        'name': _commands[id],
        'status': 'completed',
        'result': 'successful',
      });
    }
    return const Reply(404);
  }

  List<Map<String, Object?>> get _releases => [
    {
      'guid': 'good',
      'indexerId': 1,
      'indexer': 'Fake Indexer',
      'title': 'Good.Release',
      'protocol': 'torrent',
      'size': 500000000,
      'ageHours': 48,
      'quality': _quality(1, quality),
      'languages': [
        {'id': 1, 'name': 'English'},
      ],
      'seeders': 12,
      'leechers': 3,
      'customFormatScore': 10,
      'rejections': const <Object?>[],
      'downloadAllowed': true,
    },
    {
      'guid': 'poor',
      'indexerId': 2,
      'indexer': 'Other Indexer',
      'title': 'Poor.Release',
      'protocol': 'usenet',
      'size': 900000000,
      'ageHours': 240,
      'quality': _quality(2, betterQuality),
      'customFormatScore': 0,
      'rejections': ['Not enough free space', 'Quality is not wanted'],
      'downloadAllowed': true,
    },
  ];

  /// The files of the stuck download: one matched to child 1, which has a
  /// file, one the server could not match, and one to leave.
  List<Map<String, Object?>> _importFiles() {
    final extension = music ? 'flac' : 'epub';
    Map<String, Object?> file(
      int id,
      String name, {
      int? ofChild,
      List<String> rejections = const [],
    }) => {
      'id': id,
      'path': '/fake/downloads/stuck/$name.$extension',
      'name': name,
      'folderName': 'stuck',
      'size': 1000000,
      'downloadId': 'dl-2',
      'quality': {
        ..._quality(1, quality),
        'revision': {'version': 1},
      },
      if (ofChild != null) ...{
        parent: _embedded(_parentOf(ofChild)),
        ..._matched(ofChild, ofChild == 1 ? 1 : 2),
      },
      'rejections': [
        for (final reason in rejections) {'reason': reason},
      ],
    };
    return [
      file(1, 'matched', ofChild: 1),
      file(2, 'unmatched', rejections: ['Unknown $parent']),
      file(3, 'spare', ofChild: 2),
    ];
  }

  /// What the server says of a file it matched to [ofChild]; [track] is which
  /// of an album's two.
  Map<String, Object?> _matched(int ofChild, int track) => {
    child: {'id': ofChild, 'title': childName(ofChild)},
    if (music) ...{
      'albumReleaseId': ofChild * 10,
      'tracks': [
        {'id': ofChild * 10 + track},
      ],
    } else
      'foreignEditionId': 'edition-$ofChild',
  };

  /// As the server evaluates corrected files again.
  List<Map<String, Object?>> _reprocess(List<Object?> sent) => [
    for (final file in sent.cast<Map<String, Object?>>())
      {
        'id': file['id'],
        'path': file['path'],
        'quality': file['quality'],
        parent: _embedded(file[parentId]! as int),
        if (file[childId] case final int ofChild) ...{
          ..._matched(ofChild, 2),
          // The tracks sent stay; without any the server picks one.
          if (file['trackIds'] case final List<Object?> ids when ids.isNotEmpty)
            'tracks': [
              for (final id in ids) {'id': id},
            ],
        } else
          child: null,
        'rejections': const <Object?>[],
      },
  ];

  Reply _write(
    String method,
    String path,
    Map<String, String> query,
    Object? body,
  ) {
    final map = body is Map<String, Object?> ? body : const <String, Object?>{};
    final id = int.tryParse(path.split('/').last);
    Reply ok([Object? json = const <String, Object?>{}]) => Reply.json(json);

    switch ((method, path)) {
      case ('POST', 'command'):
        _commands[++_command] = map['name']! as String;
        return Reply.json({
          'id': _command,
          'name': map['name'],
          'status': 'queued',
        }, status: 201);
      case ('POST', 'release'):
        return ok(map);
      case ('POST', 'manualimport'):
        return Reply.json(_reprocess(body! as List<Object?>), status: 202);
      case ('POST', final added) when added == parent || added == child:
        return Reply.json({...map, 'id': 100 + writes.length}, status: 201);
      case ('PUT', final changed) when changed == '$child/monitor':
        for (final one in (map['${child}Ids']! as List).cast<int>()) {
          childRecord(one)['monitored'] = map['monitored'];
        }
        return ok(const <Object?>[]);
      case ('PUT', final changed) when changed == '$parent/editor':
        for (final one in (map['${parent}Ids']! as List).cast<int>()) {
          final record = parentRecord(one);
          for (final field in ['monitored', 'qualityProfileId']) {
            if (map.containsKey(field)) record[field] = map[field];
          }
        }
        return ok(const <Object?>[]);
      case ('PUT', final changed) when changed == '$parent/$id':
        parentRecord(id!)
          ..clear()
          ..addAll(map);
        return ok(map);
      case ('POST', 'albumstudio') || ('POST', 'bookshelf'):
        return ok();
      case ('POST', _) when path.startsWith('queue/grab/'):
        queue.singleWhere((entry) => entry['id'] == id)['status'] =
            'downloading';
        return ok();
      case ('DELETE', 'queue/bulk'):
        final ids = (map['ids']! as List).cast<int>();
        queue.removeWhere((entry) => ids.contains(entry['id']));
        return ok();
      case ('DELETE', _) when path == 'queue/$id':
        queue.removeWhere((entry) => entry['id'] == id);
        return ok();
      case ('POST', _) when path.startsWith('history/failed/'):
        return ok();
      case ('DELETE', 'blocklist/bulk'):
        final ids = (map['ids']! as List).cast<int>();
        blocklist.removeWhere((entry) => ids.contains(entry['id']));
        return ok();
      case ('DELETE', _) when path == 'blocklist/$id':
        blocklist.removeWhere((entry) => entry['id'] == id);
        return ok();
      case ('DELETE', _) when path == '$fileResource/$id':
        files.removeWhere((file) => file['id'] == id);
        return ok();
      case ('DELETE', _) when path == '$parent/$id':
        parents.removeWhere((record) => record['id'] == id);
        children.removeWhere((record) => record[parentId] == id);
        return ok();
      case ('DELETE', _) when path == '$child/$id':
        children.removeWhere((record) => record['id'] == id);
        return ok();
    }
    return const Reply(404);
  }
}

/// A picture of one pixel, for every cover.
final _picture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);
