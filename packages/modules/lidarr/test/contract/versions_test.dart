import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/lidarr_module.dart';
import 'package:lidarr/src/adapters/album_editor.dart';
import 'package:lidarr/src/api/lidarr_api.dart';

import '../allow_list.dart';
import 'support.dart';

const _versions = ['2.0.7.3849'];

typedef Wire = Map<String, Object?>;

class VersionServer extends FakeLidarr {
  VersionServer(this.version);

  final String version;

  Object? data(String name) =>
      jsonDecode(File('test/fixtures/$version/$name.json').readAsStringSync());

  List<Wire> list(String name) => (data(name)! as List<Object?>).cast<Wire>();

  Wire page(String name) => data(name)! as Wire;

  List<Wire> pageRows(String name) =>
      (page(name)['records']! as List<Object?>).cast<Wire>();

  late final heldArtists = {
    for (final record in list('artist_lookup_existing'))
      record['foreignArtistId']! as String,
  };

  late final heldAlbums = {
    for (final record in list('album_artist_1'))
      record['foreignAlbumId']! as String,
  };

  Result<ServiceResponse, HttpError> answer(
    String name, {
    int status = 200,
    bool write = false,
  }) => FakeLidarr.body(
    File('test/fixtures/$version/$name.json').readAsStringSync(),
    status: status,
    write: write,
  );

  static const _commands = {
    'AlbumSearch': 'manage_command_search_album',
    'ArtistSearch': 'manage_command_search_artist',
    'RefreshArtist': 'manage_command_refresh_artist',
    'RefreshAlbum': 'manage_command_refresh_album',
    'RescanFolders': 'manage_command_rescan',
    'ManualImport': 'activity_command_manualimport',
    'RssSync': 'library_command_rss_sync',
    'MissingAlbumSearch': 'library_command_missing_search',
    'RenameArtist': 'rename_command_artist',
  };

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    expect(request.path, startsWith('api/v1/'));
    final path = request.path.substring('api/v1/'.length);
    if (request.method != HttpMethod.get) return _write(request, path);
    return overrides[path] ?? _read(path, request.query);
  }

  Result<ServiceResponse, HttpError> _write(
    ServiceRequest request,
    String path,
  ) {
    if (writeAnswer case final forced?) return forced;
    final method = request.method;
    final body = request.body == null ? null : sentBody(request);
    switch ((method, path)) {
      case (HttpMethod.post, 'artist'):
        return heldArtists.add((body! as Wire)['foreignArtistId']! as String)
            ? answer('artist_add_none', status: 201, write: true)
            : answer('artist_add_exists', status: 400, write: true);
      case (HttpMethod.post, 'album'):
        return heldAlbums.add((body! as Wire)['foreignAlbumId']! as String)
            ? answer('album_add', status: 201, write: true)
            : answer('album_add_exists', status: 409, write: true);
      case (HttpMethod.post, 'command'):
        final sent = body! as Wire;
        final whole =
            sent['name'] == 'RefreshArtist' && !sent.containsKey('artistIds');
        return answer(
          whole ? 'library_command_refresh_all' : _commands[sent['name']]!,
          status: 201,
          write: true,
        );
      case (HttpMethod.post, 'release'):
        return answer('release_grab', write: true);
      case (HttpMethod.post, 'manualimport'):
        return answer('activity_manualimport_reprocess', status: 202);
      case (HttpMethod.post, 'albumstudio'):
        return answer('albumstudio_accepted', status: 202, write: true);
      case (HttpMethod.put, 'trackfile/editor'):
        return FakeLidarr.body('', status: 202, write: true);
      case (HttpMethod.put, 'artist/editor'):
        return answer('editor_accepted', status: 202, write: true);
      case (HttpMethod.put, 'album/monitor'):
        return answer('manage_album_monitor', status: 202, write: true);
      case (HttpMethod.delete, 'artist/editor'):
        return answer('delete_editor_accepted', write: true);
      case (HttpMethod.delete, 'queue/bulk' || 'blocklist/bulk'):
        return FakeLidarr.body('{}', write: true);
    }
    if (method == HttpMethod.put && path == 'artist/1') {
      return answer('artist_edit', status: 202, write: true);
    }
    if (method == HttpMethod.post && path.startsWith('history/failed/')) {
      return answer('history_failed', write: true);
    }
    final known = switch (method) {
      HttpMethod.put => RegExp(r'^(artist|album)/\d+$'),
      HttpMethod.delete => RegExp(
        r'^(artist|album|trackfile|queue|blocklist)/\d+$',
      ),
      HttpMethod.post => RegExp(r'^queue/grab/\d+$'),
      _ => null,
    };
    if (known == null || !known.hasMatch(path)) {
      fail('not a write of the module: ${method.name} $path');
    }
    return FakeLidarr.body('', status: method == HttpMethod.put ? 202 : 200);
  }

  Result<ServiceResponse, HttpError> _read(
    String path,
    Map<String, List<String>> query,
  ) {
    String? one(String name) => query[name]?.single;
    Result<ServiceResponse, HttpError> json(String name) => answer(name);
    final missing = FakeLidarr.body('{"message":"NotFound"}', status: 404);

    switch (path) {
      case 'config/naming':
        return json('naming_on');
      case 'artist':
        return json('artist');
      case 'album':
        if (query.isEmpty) return json('album_library');
        final ids = query['albumIds']?.expand((v) => v.split(',')).toSet();
        final foreign = one('foreignAlbumId');
        final artistId = one('artistId');
        final all = artistId == '1' || artistId == null
            ? list('album_artist_1')
            : <Wire>[];
        return FakeLidarr.body(
          jsonEncode([
            for (final album in all)
              if ((ids == null || ids.contains('${album['id']}')) &&
                  (foreign == null || album['foreignAlbumId'] == foreign))
                album,
          ]),
        );
      case 'track':
        return switch (one('albumId')) {
          '1' => json('track_album_1'),
          '2' => json('track_album_2'),
          _ => FakeLidarr.body('[]'),
        };
      case 'trackfile':
        return switch ((one('albumId'), one('artistId'))) {
          ('1', _) => json('trackfile_album_1'),
          ('2', _) => json('trackfile_album_2'),
          (null, '1') => json('trackfile_artist_1'),
          ('3', _) => FakeLidarr.body('[]'),
          _ => answer('trackfile_unknown_album', status: 404),
        };
      case 'artist/lookup':
        final term = one('term')!;
        if (term == FakeLidarr.searchTerm) return json('artist_lookup');
        return FakeLidarr.body(
          jsonEncode(
            [
              for (final record in [
                ...list('artist_lookup_existing'),
                ...list('artist_lookup_new'),
              ])
                if (term == 'lidarr:${record['foreignArtistId']}') record,
            ].take(1).toList(),
          ),
        );
      case 'album/lookup':
        final term = one('term')!;
        if (term == FakeLidarr.searchTerm) return json('album_lookup');
        return FakeLidarr.body(
          jsonEncode(
            [
              for (final record in [
                ...list('album_lookup_existing'),
                ...list('album_lookup_new'),
              ])
                if (term == 'lidarr:${record['foreignAlbumId']}') record,
            ].take(1).toList(),
          ),
        );
      case 'queue':
        return json('activity_queue');
      case 'queue/details':
        return json('queue_details');
      case 'history':
        if (query.containsKey('eventType')) {
          return json('overview_history_imports');
        }
        return json(
          one('albumId') == '2' ? 'history_album_2' : 'activity_history',
        );
      case 'history/since':
        return json('activity_history_since');
      case 'history/artist':
        return one('artistId') == '1'
            ? json('history_artist_1')
            : answer('history_artist_unknown', status: 404);
      case 'blocklist':
        return json('activity_blocklist');
      case 'calendar':
        return json(
          one('unmonitored') == 'true'
              ? 'overview_calendar_with_unmonitored'
              : 'overview_calendar_monitored_only',
        );
      case 'wanted/missing':
        return json(
          one('pageSize') == '1'
              ? 'library_missing_count'
              : 'overview_wanted_missing',
        );
      case 'wanted/cutoff':
        return json('overview_wanted_cutoff');
      case 'release':
        return json(
          query.containsKey('albumId')
              ? 'manage_releases_album'
              : 'manage_releases',
        );
      case 'manualimport':
        return json('activity_manualimport');
      case 'qualitydefinition' ||
          'qualityprofile' ||
          'metadataprofile' ||
          'rootfolder' ||
          'tag':
        return json(path);
      case 'health':
        return json('overview_health');
      case 'diskspace':
        return json('overview_diskspace');
      case 'system/status':
        return json('system_status');
      case 'command':
        return json('library_command_running');
    }
    if (RegExp(r'^command/\d+$').hasMatch(path)) {
      return path == 'command/9999' ? missing : json('manage_command_status');
    }
    if (RegExp(r'^artist/(\d+)$').firstMatch(path) case final match?) {
      final found = list('artist').where((a) => '${a['id']}' == match[1]);
      return found.isEmpty ? missing : json('artist_1');
    }
    if (RegExp(r'^album/(\d+)$').firstMatch(path) case final match?) {
      final found = list('album_artist_1')
          .where((a) => '${a['id']}' == match[1]);
      return found.isEmpty
          ? missing
          : FakeLidarr.body(jsonEncode(found.single));
    }
    return missing;
  }
}

class VersionHarness extends Harness {
  VersionHarness(VersionServer server)
    : super(server: server, version: server.version);

  VersionServer get recorded => server as VersionServer;
}

Wire _wire(Object? value) => (value! as Map).cast<String, Object?>();

List<Wire> _embeddedImages(Wire record) => [
  for (final image in _wire(record['album'])['images']! as List<Object?>)
    _wire(image),
];

void main() {
  for (final version in _versions) {
    group('Lidarr $version', () {
      late VersionServer server;
      late VersionHarness harness;

      setUp(() {
        server = VersionServer(version);
        harness = VersionHarness(server);
      });

      test('the connection test reads the status', () async {
        final probe = await ok(LidarrModule().probe(harness.context));

        expect(probe.product, 'Lidarr');
        expect(probe.version, version);
        expect(probe.newerThanTested, isFalse);
      });

      group('reads', () {
        test('the library holds every artist, as the server says', () async {
          final raw = server.list('artist');

          final items = await ok(harness.library.list());

          expect(items.map((item) => item.ref.remoteId), [
            for (final record in raw) record['id'],
          ]);
          for (final artist in items.cast<Artist>()) {
            final record = raw.singleWhere(
              (r) => r['id'] == artist.ref.remoteId,
            );
            final stats = _wire(record['statistics']);
            expect(artist.title, record['artistName']);
            expect(artist.monitored, record['monitored']);
            expect(artist.qualityProfileId, record['qualityProfileId']);
            expect(artist.metadataProfileId, record['metadataProfileId']);
            expect(artist.tagIds, (record['tags']! as List<Object?>).toSet());
            expect(artist.sizeOnDisk, stats['sizeOnDisk']);
            expect(artist.trackFileCount, stats['trackFileCount']);
            expect(artist.trackCount, stats['trackCount']);
            expect(artist.albumCount, stats['albumCount']);
          }
        });

        test(
          'an artist without lastAlbum and nextAlbum reads as having none',
          () async {
            final raw = server.list('artist');
            expect(raw.any((r) => r.containsKey('lastAlbum')), isFalse);
            expect(raw.any((r) => r.containsKey('nextAlbum')), isFalse);

            final items = (await ok(harness.library.list())).cast<Artist>();

            for (final artist in items) {
              expect(artist.lastAlbum, isNull);
              expect(artist.nextAlbum, isNull);
              expect(artist.lastAlbumTitle, isNull);
              expect(artist.nextAlbumTitle, isNull);
            }
          },
        );

        test(
          'an artist that lists no image has the poster the server holds',
          () async {
            final raw = server.list('artist');
            expect(raw.every((r) => (r['images']! as List).isEmpty), isTrue);

            final items = await ok(harness.library.list());

            for (final item in items) {
              final poster = item.images.single;
              expect(poster.type, MediaImageType.poster);
              expect(
                poster.instancePath,
                'api/v1/mediacover/artist/${item.ref.remoteId}/poster.jpg',
              );
              expect(poster.remoteUrl, isNull);
              expect(
                allowList.permits(
                  ServiceRequest(HttpMethod.get, poster.instancePath!),
                ),
                isTrue,
              );
            }
            expect(items, hasLength(raw.length));
            expect(
              server.requests.where((r) => r.path.contains('mediacover')),
              isEmpty,
            );
          },
        );

        test('the states follow the statistics and the queue', () async {
          final items = {
            for (final item in await ok(harness.library.list()))
              item.ref.remoteId: item.state,
          };

          expect(items[1], ItemState.needsAttention);
          expect(items[2], ItemState.missing);
        });

        test('counts the albums of the library by type', () async {
          final raw = server.list('album_library');

          final counts = await ok(
            (harness.library as AlbumTypeStatistics).albumTypeCounts(),
          );

          final expected = <String, int>{};
          for (final record in raw) {
            expected.update(
              record['albumType']! as String,
              (count) => count + 1,
              ifAbsent: () => 1,
            );
          }
          expect({for (final c in counts) c.type: c.count}, expected);
          expect(raw, isNotEmpty);
          expect(server.writes, isEmpty);
        });

        test('the albums of an artist, as the server says', () async {
          final raw = server.list('album_artist_1');

          final albums = (await ok(harness.library.children(artistRef(1))))
              .cast<Album>();

          expect(albums.map((a) => a.ref.remoteId), [
            for (final record in raw) record['id'],
          ]);
          for (final album in albums) {
            final record = raw.singleWhere(
              (r) => r['id'] == album.ref.remoteId,
            );
            final stats = _wire(record['statistics']);
            expect(album.title, record['title']);
            expect(album.monitored, record['monitored']);
            expect(album.albumType, record['albumType']);
            expect(
              album.releaseDate,
              DateTime.parse(record['releaseDate']! as String),
            );
            expect(album.trackFileCount, stats['trackFileCount']);
            expect(album.trackCount, stats['trackCount']);
            expect(album.totalTrackCount, stats['totalTrackCount']);
            expect(album.lastSearchTime, isNull);
            expect(album.parent, artistRef(1));
          }
        });

        test('an album page has its facts and editions', () async {
          for (final record in server.list('album_artist_1')) {
            final album = (await ok(
              harness.library.item(albumRef(record['id']! as int)),
            )) as Album;
            final releases = (record['releases']! as List<Object?>)
                .cast<Wire>();

            expect(album.genres, record['genres']);
            expect(
              album.duration?.inMilliseconds ?? 0,
              record['duration'] ?? 0,
            );
            expect(album.switchesEditions, record['anyReleaseOk']);
            expect(album.editions.map((edition) => edition.id), [
              for (final release in releases) release['id'],
            ]);
            expect(album.editions.map((edition) => edition.monitored), [
              for (final release in releases) release['monitored'],
            ]);
          }
        });

        test('a track file has its facts', () async {
          final raw = server.list('trackfile_album_2');

          final files = await ok(harness.library.files(albumRef(2)));

          expect(files, hasLength(raw.length));
          for (final (index, file) in files.indexed) {
            final media = _wire(raw[index]['mediaInfo']);
            expect(file.audioCodec, media['audioCodec']);
            expect(file.audioBitRate, media['audioBitRate']);
            expect(file.audioSampleRate, media['audioSampleRate']);
            expect(file.audioBitDepth, isNull);
            expect(file.qualityCutoffNotMet, raw[index]['qualityCutoffNotMet']);
            expect(
              file.addedAt,
              DateTime.parse(raw[index]['dateAdded']! as String),
            );
          }
        });

        test('the track files count those below the quality cutoff', () async {
          final raw = server.list('trackfile_album_2');

          final files = await ok(harness.library.files(albumRef(2)));

          final flagged = raw.where(
            (record) => record['qualityCutoffNotMet'] == true,
          );
          expect(files.belowCutoff, flagged.length);
          expect(files.belowCutoff, version == '2.0.7.3849' ? 0 : 5);
          expect(
            files.where((file) => file.qualityCutoffNotMet).map((f) => f.id),
            flagged.map((record) => record['id']),
          );
        });

        test('a stored album cover is read from the API', () async {
          final albums = (await ok(harness.library.children(artistRef(1))))
              .cast<Album>();

          final paths = [
            for (final album in albums)
              for (final image in album.images) ?image.instancePath,
          ];
          expect(paths, isNotEmpty);
          for (final path in paths) {
            expect(path, startsWith('api/v1/mediacover/album/'));
            final uri = Uri.parse(path);
            expect(
              allowList.permits(
                ServiceRequest(
                  HttpMethod.get,
                  uri.path,
                  query: uri.queryParametersAll,
                ),
              ),
              isTrue,
              reason: path,
            );
          }
        });

        test('the tracks of an album with their files', () async {
          final raw = server.list('track_album_2');
          final files = server.list('trackfile_album_2');

          final tracks = (await ok(harness.library.children(albumRef(2))))
              .cast<Track>();

          expect(tracks, hasLength(raw.length));
          expect(
            tracks.where((track) => track.hasFile),
            hasLength(raw.where((track) => track['hasFile'] == true).length),
          );
          for (final track in tracks.where((track) => track.hasFile)) {
            final record = raw.singleWhere(
              (r) => r['id'] == track.ref.remoteId,
            );
            final file = files.singleWhere(
              (f) => f['id'] == record['trackFileId'],
            );
            expect(track.file?.size, file['size']);
            expect(track.file?.path, file['path']);
          }
        });

        test('the files of an album and of an artist', () async {
          final raw = server.list('trackfile_album_2');

          final files = await ok(harness.library.files(albumRef(2)));

          expect(files.map((f) => f.id), [for (final r in raw) r['id']]);
          expect(files.map((f) => f.size), [for (final r in raw) r['size']]);
          expect(files.map((f) => f.quality?.name), everyElement('MP3-128'));
        });

        test('an album without files reads as having none', () async {
          expect(await ok(harness.library.files(albumRef(1))), isEmpty);
        });

        test('one artist and one album', () async {
          final artist = await ok(harness.library.item(artistRef(1)));
          final album = await ok(harness.library.item(albumRef(2)));

          expect(artist.title, server.list('artist').first['artistName']);
          expect(album.title, server.list('album_artist_1')[1]['title']);
        });

        test('the root folders, profiles and tags', () async {
          final options = await ok(harness.library.options());

          expect(
            options.where((o) => o.kind == ServerOptionKind.qualityProfile),
            hasLength(server.list('qualityprofile').length),
          );
          expect(
            options.where((o) => o.kind == ServerOptionKind.metadataProfile),
            hasLength(server.list('metadataprofile').length),
          );
          expect(
            options.where((o) => o.kind == ServerOptionKind.tag),
            hasLength(server.list('tag').length),
          );
          expect(
            options.where((o) => o.kind == ServerOptionKind.rootFolder),
            hasLength(server.list('rootfolder').length),
          );
        });

        test('a search finds the artists and the albums', () async {
          final found = await ok(harness.lookup.lookup('portishead'));

          final artists = server.list('artist_lookup');
          final albums = server.list('album_lookup');
          expect(found, hasLength(artists.length + albums.length));
          expect(
            found.where((c) => c.kind == MediaKind.artist),
            hasLength(artists.length),
          );
          expect(found.every((c) => c.existingRefs.isEmpty), isTrue);
        });

        test('a search by MusicBrainz id finds the one', () async {
          final id = server.list('artist_lookup_new').single['foreignArtistId'];

          final found = await ok(harness.lookup.lookup('lidarr:$id'));

          expect(found, hasLength(1));
          expect(found.single.externalIds.musicBrainzId, id);
          expect(found.single.existingRefs, isEmpty);
        });

        test(
          'a search finds the artist and the album the server has',
          () async {
            final artistRecord = server.list('artist_lookup_existing').single;
            final albumRecord = server.list('album_lookup_existing').single;

            final artists = await ok(
              harness.lookup.lookup(
                'lidarr:${artistRecord['foreignArtistId']}',
              ),
            );
            final albums = await ok(
              harness.lookup.lookup('lidarr:${albumRecord['foreignAlbumId']}'),
            );

            expect(
              artists
                  .singleWhere((c) => c.kind == MediaKind.artist)
                  .existingRefs,
              [artistRef(artistRecord['id']! as int)],
            );
            expect(
              albums.singleWhere((c) => c.kind == MediaKind.album).existingRefs,
              [albumRef(albumRecord['id']! as int)],
            );
          },
        );

        test(
          'the queue names the album and the artist of each download',
          () async {
            final raw = server.pageRows('activity_queue');

            final items = await ok(harness.queue.queue());

            expect(items.map((item) => item.id), [
              for (final r in raw) r['id'],
            ]);
            for (final item in items) {
              final record = raw.singleWhere((r) => r['id'] == item.id);
              expect(item.title, record['title']);
              expect(item.itemRef, albumRef(record['albumId']! as int));
              expect(item.parent, artistRef(record['artistId']! as int));
              expect(item.downloadId, record['downloadId']);
              expect(item.album?.title, _wire(record['album'])['title']);
              expect(item.details?.added, isNull);
            }
          },
        );

        test(
          'a stalled download warns and a refused import needs a manual one',
          () async {
            final raw = server.pageRows('activity_queue');
            final stalled = raw.singleWhere(
              (r) => r['trackedDownloadState'] == 'downloading',
            );
            final refused = raw.singleWhere(
              (r) => r['trackedDownloadState'] == 'importFailed',
            );

            final items = {
              for (final item in await ok(harness.queue.queue())) item.id: item,
            };

            expect(items[stalled['id']]!.status, QueueStatus.warning);
            expect(items[stalled['id']]!.severity, QueueSeverity.ok);
            expect(items[stalled['id']]!.needsManualImport, isFalse);
            expect(
              items[refused['id']]!.trackedState,
              TrackedState.importBlocked,
            );
            expect(items[refused['id']]!.needsManualImport, isTrue);
          },
        );

        test('the manual import candidates of a refused download', () async {
          final raw = server
              .pageRows('activity_queue')
              .singleWhere((r) => r['trackedDownloadState'] == 'importFailed');
          final item = (await ok(harness.queue.queue()))
              .singleWhere((item) => item.id == raw['id']);
          final candidates = server.list('activity_manualimport');

          final found = await ok(harness.queue.importCandidates(item));

          expect(found, hasLength(candidates.length));
          expect(found.first.path, candidates.first['path']);
          expect(found.first.size, candidates.first['size']);
          expect(found.first.downloadId, candidates.first['downloadId']);
          expect(
            found.first.matchedRef,
            artistRef(_wire(candidates.first['artist'])['id']! as int),
          );
          expect(found.first.rejections, isNotEmpty);
        });

        test(
          'the choices of a manual import are the quality definitions',
          () async {
            final choices = await ok(harness.queue.importChoices());

            expect(choices.qualities.map((quality) => quality.id), [
              for (final definition in server.list('qualitydefinition'))
                _wire(definition['quality'])['id'],
            ]);
          },
        );

        test('the history, all of it and of an artist and an album', () async {
          final all = await ok(harness.history.history());
          final ofArtist = await ok(harness.history.history(target: artist(1)));
          final ofAlbum = await ok(harness.history.history(target: album(2)));

          expect(all.items.map((e) => e.id), [
            for (final r in server.pageRows('activity_history')) r['id'],
          ]);
          expect(ofArtist.items.map((e) => e.id), [
            for (final r in server.list('history_artist_1')) r['id'],
          ]);
          expect(ofAlbum.items.map((e) => e.id), [
            for (final r in server.pageRows('history_album_2')) r['id'],
          ]);
          final kinds = all.items.map((e) => e.eventType).toSet();
          expect(
            kinds,
            containsAll({HistoryEventType.grabbed, HistoryEventType.imported}),
          );
        });

        test('the history of everything and of an album read the images of '
            'the embedded album', () async {
          final all = await ok(harness.history.history());
          final ofAlbum = await ok(harness.history.history(target: album(2)));

          for (final (page, name) in [
            (all, 'activity_history'),
            (ofAlbum, 'history_album_2'),
          ]) {
            final raws = server.pageRows(name);
            expect(raws, isNotEmpty);
            for (final raw in raws) {
              final wire = ((raw['album']! as Wire)['images']! as List<Object?>)
                  .cast<Wire>();
              final images = page.items
                  .singleWhere((event) => event.id == raw['id'])
                  .images;
              expect(images.map((image) => image.remoteUrl.toString()), [
                for (final image in wire) image['url'],
              ]);
              expect(
                images.where((image) => image.type == MediaImageType.cover),
                hasLength(1),
              );
            }
          }
        });

        test('the history since a date', () async {
          final events = await ok(
            harness.history.eventsSince(DateTime.utc(2020)),
          );

          expect(
            events.map((e) => e.id),
            unorderedEquals([
              for (final r in server.list('activity_history_since')) r['id'],
            ]),
          );
        });

        test('the history of an artist the server does not know', () async {
          expect(
            await failureOf(harness.history.history(target: artist(999))),
            isA<NotFound>(),
          );
        });

        test('the blocklist', () async {
          final page = await ok(harness.history.blocklist());

          expect(page.items.map((e) => e.id), [
            for (final r in server.pageRows('activity_blocklist')) r['id'],
          ]);
          expect(page.items, hasLength(2));
        });

        test('the calendar, with and without unmonitored albums', () async {
          final from = DateTime.utc(1980);
          final to = DateTime.utc(2030);

          final monitored = await ok(harness.calendar.events(from, to));
          final every = await ok(
            harness.calendar.events(from, to, unmonitored: true),
          );

          expect(monitored.map((e) => e.itemRef), [albumRef(1), albumRef(3)]);
          expect(every.map((e) => e.itemRef), [
            for (final id in [5, 4, 2, 1, 3]) albumRef(id),
          ]);
          expect(
            [
              for (final event in every)
                if (event.state == ItemState.unmonitored) event.itemRef,
            ],
            [albumRef(5), albumRef(4)],
          );
        });

        test('what was added lately', () async {
          final added = await ok(harness.calendar.recentlyAdded());

          expect(added, isNotEmpty);
          expect(added.map((item) => item.itemRef), contains(albumRef(2)));
        });

        test('an album in the queue shows the cover sent as its url', () async {
          final raw = server.pageRows('activity_queue');
          for (final image in _embeddedImages(raw.first)) {
            expect(image, contains('url'));
            expect(image, isNot(contains('remoteUrl')));
          }

          final items = await ok(harness.queue.queue());

          final withAlbum = items.where((item) => item.album != null);
          expect(withAlbum, isNotEmpty);
          for (final item in withAlbum) {
            final record = raw.singleWhere((r) => r['id'] == item.id);
            expect(
              [
                for (final image in item.album!.images)
                  (image.type, image.instancePath, '${image.remoteUrl}'),
              ],
              [
                for (final image in _embeddedImages(record))
                  (
                    image['coverType'] == 'cover'
                        ? MediaImageType.cover
                        : MediaImageType.other,
                    null,
                    image['url'],
                  ),
              ],
            );
          }
        });

        test(
          'Recently added and Downloaded today show the cover too',
          () async {
            final raw = server.pageRows('overview_history_imports');
            final covers = [
              for (final image in _embeddedImages(raw.first))
                Uri.parse(image['url']! as String),
            ];
            final day = DateTime.parse(raw.first['date']! as String).toLocal();

            for (final items in [
              await ok(harness.calendar.recentlyAdded()),
              await ok(harness.calendar.importedOn(day)),
            ]) {
              expect(items, isNotEmpty);
              for (final item in items) {
                expect(item.images.map((image) => image.remoteUrl), covers);
              }
            }
          },
        );

        test('Wanted does not offer the order by last search', () async {
          final controls = harness.wanted as WantedControls;

          expect(controls.sorts, [
            WantedSort.releaseDate,
            WantedSort.title,
            WantedSort.artist,
          ]);
          await ok(
            controls.missingBy(
              const WantedQuery(sort: WantedSort.lastSearch, ascending: true),
            ),
          );
          final asked = server.requests.last.query;
          expect(asked['sortKey'], ['releaseDate']);
          expect(asked['sortDirection'], ['descending']);
        });

        test(
          'an artist waiting only for an unreleased album reads unreleased',
          () async {
            final raw = server.list('artist_waiting_unreleased').single;
            expect(_wire(raw['statistics'])['trackCount'], 0);
            expect(_wire(raw['lastAlbum'])['monitored'], isFalse);
            expect(_wire(raw['nextAlbum'])['monitored'], isTrue);
            server.overrides['artist'] = server.answer(
              'artist_waiting_unreleased',
            );
            server.overrides['queue'] = FakeLidarr.body(
              '{"page":1,"pageSize":10,"totalRecords":0,"records":[]}',
            );

            final artist = (await ok(harness.library.list())).single;

            expect(artist.state, ItemState.unreleased);
          },
        );

        test('Wanted, missing and cutoff unmet', () async {
          final missing = await ok(harness.wanted.missing());
          final cutoff = await ok(harness.wanted.cutoffUnmet());

          expect(missing.items.map((a) => a.ref.remoteId), [
            for (final r in server.pageRows('overview_wanted_missing')) r['id'],
          ]);
          expect(missing.items, everyElement(isA<Album>()));
          expect(
            missing.total,
            server.pageRows('overview_wanted_missing').length,
          );
          expect((missing.items.first as Album).lastSearchTime, isNull);
          expect(cutoff.items, isEmpty);
        });

        test('the health and the disk space', () async {
          final issues = await ok(harness.health.health());
          final disks = await ok(harness.health.diskSpace());

          expect(issues.map((i) => i.source), [
            for (final r in server.list('overview_health')) r['source'],
          ]);
          expect(issues.single.level, HealthLevel.warning);
          expect(disks.map((d) => d.free), [
            for (final r in server.list('overview_diskspace')) r['freeSpace'],
          ]);
        });

        test('the releases of an album', () async {
          final raw = server.list('manage_releases_album');

          final found = await ok(harness.releases.releases(album(3)));

          expect(found.map((r) => r.guid), [for (final r in raw) r['guid']]);
          expect(found, isNotEmpty);
          expect(found.every((r) => r.indexerId > 0), isTrue);
        });

        test('the releases of an artist', () async {
          final raw = server.list('manage_releases');

          final found = await ok(harness.releases.releases(artist(1)));

          expect(found.map((r) => r.guid), [for (final r in raw) r['guid']]);
          expect(harness.asked, [line(HttpMethod.get, 'release')]);
          expect(server.requests.single.query, {
            'artistId': ['1'],
          });
        });

        test('the status of a command', () async {
          final raw = server.data('manage_command_status')! as Wire;

          final command = await ok(
            harness.commands.commandStatus(raw['id']! as int),
          );

          expect(command.id, raw['id']);
          expect(command.status, CommandStatus.completed);
        });

        test('the running library commands', () async {
          final running = await ok(
            (harness.commands as LibraryCommands).runningLibraryCommands(),
          );

          expect(running, isEmpty);
        });
      });

      group('writes, with the bodies the 3.1.6.5079 tests expect', () {
        const choices = AddChoices(
          rootFolderId: 1,
          qualityProfileId: 1,
          metadataProfileId: 1,
          monitorOptionId: 'none',
          monitorNewItemsId: 'new',
          searchNow: false,
          tagIds: {1},
        );

        AddCandidate candidate(MediaKind kind, Wire source) => AddCandidate(
          kind: kind,
          title: 'New',
          externalIds: ExternalIds(
            musicBrainzId:
                source[kind == MediaKind.artist
                        ? 'foreignArtistId'
                        : 'foreignAlbumId']
                    as String?,
          ),
          sourceByInstance: {instanceId: source},
        );

        Wire posted() => sentBody(server.writes.single)! as Wire;

        test('an artist is added with the choices', () async {
          final source = server.list('artist_lookup_new').single;

          final added = await ok(
            harness.lookup.add(candidate(MediaKind.artist, source), choices),
          );

          expect(
            added,
            artistRef(_wire(server.data('artist_add_none'))['id']! as int),
          );
          final write = server.writes.single;
          expect(write.method, HttpMethod.post);
          expect(write.path, 'api/v1/artist');
          final body = posted();
          expect(body['foreignArtistId'], source['foreignArtistId']);
          expect(
            body['rootFolderPath'],
            server.list('rootfolder').single['path'],
          );
          expect(body['qualityProfileId'], 1);
          expect(body['metadataProfileId'], 1);
          expect(body['tags'], [1]);
          expect(body['monitorNewItems'], 'new');
          expect(body['monitored'], isTrue);
          expect(body['addOptions'], {
            'monitor': 'none',
            'searchForMissingAlbums': false,
          });
        });

        test('an artist added twice is refused as already added', () async {
          final source = server.list('artist_lookup_new').single;
          await ok(
            harness.lookup.add(candidate(MediaKind.artist, source), choices),
          );

          final failure = await failureOf(
            harness.lookup.add(candidate(MediaKind.artist, source), choices),
          );

          expect(failure, isA<Conflict>());
          expect(server.writes, hasLength(2));
        });

        test('an artist the server holds is not sent', () async {
          final source = server.list('artist_lookup_existing').single;

          final failure = await failureOf(
            harness.lookup.add(candidate(MediaKind.artist, source), choices),
          );

          expect(failure, isA<Conflict>());
          expect(server.writes, isEmpty);
        });

        test('the refusal of an unknown quality profile is kept', () async {
          server.writeAnswer = server.answer(
            'artist_add_bad_profile',
            status: 400,
            write: true,
          );
          final source = server.list('artist_lookup_new').single;

          final failure = await failureOf(
            harness.lookup.add(candidate(MediaKind.artist, source), choices),
          );

          expect(
            failure,
            isA<Validation>().having((f) => f.messages, 'messages', [
              for (final refusal in server.list('artist_add_bad_profile'))
                refusal['errorMessage'],
            ]),
          );
        });

        test('a refusal in the problem details form is a refusal', () async {
          server.writeAnswer = server.answer(
            'artist_add_bad_monitor',
            status: 400,
            write: true,
          );
          final source = server.list('artist_lookup_new').single;

          final failure = await failureOf(
            harness.lookup.add(candidate(MediaKind.artist, source), choices),
          );

          expect(failure, isA<Validation>());
        });

        test('a monitor option the server refuses is a refusal', () async {
          server.writeAnswer = server.answer(
            'albumstudio_refused_option',
            status: 400,
            write: true,
          );

          final failure = await failureOf(
            (harness.library as LibraryBulk).bulkMonitoring([
              artistRef(1),
              artistRef(2),
            ], 'all'),
          );

          expect(failure, isA<Validation>());
        });

        test('an album of a new artist is added with the artist', () async {
          final source = server.list('album_lookup_new').first;

          final added = await ok(
            harness.lookup.add(candidate(MediaKind.album, source), choices),
          );

          expect(
            added,
            albumRef(_wire(server.data('album_add'))['id']! as int),
          );
          final write = server.writes.single;
          expect(write.path, 'api/v1/album');
          final body = posted();
          expect(body['foreignAlbumId'], source['foreignAlbumId']);
          expect(body['monitored'], isTrue);
          expect(body['addOptions'], {'searchForNewAlbum': false});
          final artist = _wire(body['artist']);
          expect(
            artist['rootFolderPath'],
            server.list('rootfolder').single['path'],
          );
          expect(artist['monitorNewItems'], 'new');
          expect(artist['addOptions'], {
            'monitor': 'future',
            'searchForMissingAlbums': false,
            'albumsToMonitor': [source['foreignAlbumId']],
          });
        });

        const searching = AddChoices(
          rootFolderId: 1,
          qualityProfileId: 1,
          metadataProfileId: 1,
          monitorOptionId: 'none',
          searchNow: true,
        );

        test('a searched album of a new artist asks the scan for it', () async {
          final source = server.list('album_lookup_new').first;

          await ok(
            harness.lookup.add(candidate(MediaKind.album, source), searching),
          );

          final body = posted();
          expect(body['addOptions'], {'searchForNewAlbum': false});
          expect(_wire(_wire(body['artist'])['addOptions']), {
            'monitor': 'future',
            'searchForMissingAlbums': true,
            'albumsToMonitor': [source['foreignAlbumId']],
          });
        });

        for (final since in [false, true]) {
          final when = since ? 'added since the search' : 'the server has';
          test('a searched album of an artist $when is commanded', () async {
            final held = server.list('artist').first;
            final source = {...server.list('album_lookup_new').first};
            source['artist'] = {
              ..._wire(source['artist']),
              'foreignArtistId': held['foreignArtistId'],
              if (!since) 'id': held['id'],
            };

            await ok(
              harness.lookup.add(candidate(MediaKind.album, source), searching),
            );

            final writes = server.writes.toList();
            expect(
              [for (final write in writes) write.path],
              ['api/v1/album', 'api/v1/command'],
            );
            expect((sentBody(writes.first)! as Wire)['addOptions'], {
              'searchForNewAlbum': false,
            });
            expect(sentBody(writes.last), {
              'name': 'AlbumSearch',
              'albumIds': [_wire(server.data('album_add'))['id']],
            });
          });
        }

        test('an album refused with a 409 is a conflict', () async {
          final source = server.list('album_lookup_new').first;
          await ok(
            harness.lookup.add(candidate(MediaKind.album, source), choices),
          );

          final failure = await failureOf(
            harness.lookup.add(candidate(MediaKind.album, source), choices),
          );

          expect(failure, isA<Conflict>());
        });

        test('an artist is set monitored, keeping every other field', () async {
          final before = _wire(server.data('artist_1'));

          await ok(harness.library.setMonitored(artist(1), false));

          expect(harness.asked, [
            line(HttpMethod.get, 'command'),
            line(HttpMethod.get, 'artist/1'),
            line(HttpMethod.put, 'artist/1'),
          ]);
          expect(sentBody(server.writes.single), {
            ...before,
            'monitored': false,
          });
        });

        test('an album is set monitored', () async {
          await ok(harness.library.setMonitored(album(2), true));

          expect(harness.asked, [
            line(HttpMethod.get, 'command'),
            line(HttpMethod.put, 'album/monitor'),
          ]);
          expect(sentBody(server.writes.single), {
            'albumIds': [2],
            'monitored': true,
          });
        });

        test('the quality of a track file is changed', () async {
          final editor = LidarrAlbumEditor(LidarrApi(harness.context));
          final file = (await ok(harness.library.files(albumRef(2)))).first;
          final choice = (await ok(editor.qualities()))
              .singleWhere((choice) => choice.quality.name == 'FLAC');

          await ok(editor.setQuality(albumRef(2), file, choice));

          expect(sentBody(server.writes.single), {
            'trackFileIds': [file.id],
            'quality': {
              'quality': choice.definition,
              'revision': {'version': 1, 'real': 0, 'isRepack': false},
            },
          });
        });

        test('the edition of an album is changed', () async {
          final before = server
              .list('album_artist_1')
              .firstWhere(
                (album) => (album['releases']! as List<Object?>).length > 1,
              );
          final releases = (before['releases']! as List<Object?>).cast<Wire>();
          final current = releases.singleWhere((r) => r['monitored'] == true);
          final other = releases.firstWhere((r) => r['monitored'] != true);

          await ok(
            LidarrAlbumEditor(LidarrApi(harness.context)).setEdition(
              albumRef(before['id']! as int),
              editionId: other['id']! as int,
              currentId: current['id']! as int,
              switchesEditions: false,
            ),
          );

          expect(sentBody(server.writes.single), {
            ...before,
            'anyReleaseOk': false,
            'releases': [
              for (final release in releases)
                {...release, 'monitored': release['id'] == other['id']},
            ],
          });
        });

        test('an artist is edited, keeping every other field', () async {
          final before = _wire(server.data('artist_1'));

          await ok(
            harness.library.edit(
              artistRef(1),
              const ItemEdit(
                monitored: true,
                qualityProfileId: 1,
                metadataProfileId: 1,
                tagIds: {1},
                monitorNewItems: MonitorNewItems.none,
              ),
            ),
          );

          expect(sentBody(server.writes.single), {
            ...before,
            'monitored': true,
            'qualityProfileId': 1,
            'metadataProfileId': 1,
            'tags': [1],
            'monitorNewItems': 'none',
          });
        });

        test('several artists are changed by the editor', () async {
          await ok(
            harness.library.bulkEdit(
              [artistRef(1), artistRef(2)],
              const BulkEdit(
                monitored: true,
                qualityProfileId: 1,
                tagIds: {1},
                tagChange: TagChange.add,
              ),
            ),
          );

          expect(harness.asked, [
            line(HttpMethod.get, 'command'),
            line(HttpMethod.put, 'artist/editor'),
          ]);
          expect(sentBody(server.writes.single), {
            'artistIds': [1, 2],
            'monitored': true,
            'qualityProfileId': 1,
            'tags': [1],
            'applyTags': 'add',
          });
        });

        for (final option in [
          'all',
          'future',
          'missing',
          'existing',
          'first',
          'latest',
          'none',
        ]) {
          test(
            'the monitor option $option is sent as the studio takes it',
            () async {
              await ok(
                harness.library.applyMonitorOption(artistRef(1), option),
              );

              expect(harness.asked, [
                line(HttpMethod.get, 'command'),
                line(HttpMethod.post, 'albumstudio'),
              ]);
              expect(sentBody(server.writes.single), {
                'artist': [
                  {'id': 1, if (option != 'none') 'monitored': true},
                ],
                'monitoringOptions': {'monitor': option},
              });
            },
          );
        }

        test('bulk monitoring, rename and delete', () async {
          final bulk = harness.library as LibraryBulk;
          final refs = [artistRef(1), artistRef(2)];

          await ok(bulk.bulkMonitoring(refs, 'all'));
          await ok(bulk.bulkRename(refs));
          await ok(
            bulk.bulkDelete(refs, deleteFiles: true, addImportExclusion: false),
          );

          expect(harness.asked, [
            line(HttpMethod.get, 'command'),
            line(HttpMethod.post, 'albumstudio'),
            line(HttpMethod.get, 'config/naming'),
            line(HttpMethod.post, 'command'),
            line(HttpMethod.delete, 'artist/editor'),
          ]);
          expect(sentBody(server.writes.first), {
            'artist': [
              {'id': 1, 'monitored': true},
              {'id': 2, 'monitored': true},
            ],
            'monitoringOptions': {'monitor': 'all'},
          });
          expect(sentBody(server.writes.elementAt(1)), {
            'name': 'RenameArtist',
            'artistIds': [1, 2],
          });
          expect(sentBody(server.writes.last), {
            'artistIds': [1, 2],
            'deleteFiles': true,
            'addImportListExclusion': false,
          });
        });

        for (final (path, ref) in [
          ('artist/1', artistRef(1)),
          ('album/2', albumRef(2)),
        ]) {
          for (final (files, exclusion) in [(false, false), (true, true)]) {
            test('deletes $path, files $files, exclusion $exclusion', () async {
              await ok(
                harness.library.delete(
                  ref,
                  deleteFiles: files,
                  addImportExclusion: exclusion,
                ),
              );

              expect(harness.asked, [line(HttpMethod.delete, path)]);
              expect(server.requests.single.query, {
                'deleteFiles': ['$files'],
                'addImportListExclusion': ['$exclusion'],
              });
            });
          }
        }

        test('a track file is deleted by its id', () async {
          final file = server.list('trackfile_album_2').first;

          await ok(
            harness.library.deleteFile(
              MediaFile(
                id: file['id']! as int,
                path: file['path']! as String,
                size: file['size']! as int,
              ),
            ),
          );

          expect(harness.asked, [
            line(HttpMethod.delete, 'trackfile/${file['id']}'),
          ]);
        });

        test('a download is removed, kept in the client or not', () async {
          await ok(
            harness.queue.remove(
              7,
              const RemoveOptions(removeFromClient: true, blocklist: false),
            ),
          );
          await ok(
            harness.queue.removeMany([
              7,
              9,
            ], const RemoveOptions(removeFromClient: false, blocklist: true)),
          );
          await ok(harness.queue.grabNow(7));

          expect(harness.asked, [
            line(HttpMethod.delete, 'queue/7'),
            line(HttpMethod.delete, 'queue/bulk'),
            line(HttpMethod.post, 'queue/grab/7'),
          ]);
          expect(server.writes.first.query, {
            'removeFromClient': ['true'],
            'blocklist': ['false'],
          });
          expect(sentBody(server.writes.elementAt(1)), {
            'ids': [7, 9],
          });
        });

        test(
          'a history event is marked failed and the blocklist is cut',
          () async {
            await ok(harness.history.markFailed(1));
            await ok(harness.history.unblock([3]));
            await ok(harness.history.unblock([3, 4]));

            expect(harness.asked, [
              line(HttpMethod.post, 'history/failed/1'),
              line(HttpMethod.delete, 'blocklist/3'),
              line(HttpMethod.delete, 'blocklist/bulk'),
            ]);
            expect(sentBody(server.writes.last), {
              'ids': [3, 4],
            });
          },
        );

        test('a release is grabbed by its guid and indexer', () async {
          final release = (await ok(harness.releases.releases(album(3))))
              .firstWhere((release) => release.downloadAllowed);
          server.requests.clear();

          await ok(harness.releases.grab(release));

          expect(harness.asked, [line(HttpMethod.post, 'release')]);
          expect(sentBody(server.writes.single), {
            'guid': release.guid,
            'indexerId': release.indexerId,
          });
        });

        for (final (name, start, body)
            in <
              (String, ServiceResult<Command> Function(CommandProvider), Wire)
            >[
              (
                'an album search',
                (c) => c.search([album(2)]),
                {
                  'name': 'AlbumSearch',
                  'albumIds': [2],
                },
              ),
              (
                'an artist search',
                (c) => c.search([artist(1)]),
                {'name': 'ArtistSearch', 'artistId': 1},
              ),
              (
                'an artist refresh',
                (c) => c.refresh(artist(1)),
                {
                  'name': 'RefreshArtist',
                  'artistIds': [1],
                },
              ),
              (
                'an album refresh',
                (c) => c.refresh(album(2)),
                {'name': 'RefreshAlbum', 'albumId': 2},
              ),
            ]) {
          test('$name starts its command with exactly its body', () async {
            final command = await ok(start(harness.commands));

            final write = server.writes.single;
            expect(write.path, 'api/v1/command');
            expect(sentBody(write), body);
            expect(command.id, isPositive);
          });
        }

        test('a rescan reads the artist folder first', () async {
          final command = await ok(harness.commands.rescan(artist(1)));

          expect(harness.asked, [
            line(HttpMethod.get, 'artist/1'),
            line(HttpMethod.post, 'command'),
          ]);
          expect(sentBody(server.writes.single), {
            'name': 'RescanFolders',
            'folders': [_wire(server.data('artist_1'))['path']],
            'artistIds': [1],
            'addNewArtists': false,
          });
          expect(command.id, isPositive);
        });

        for (final (command, body) in <(LibraryCommand, Wire)>[
          (LibraryCommand.refreshAll, {'name': 'RefreshArtist'}),
          (LibraryCommand.rssSync, {'name': 'RssSync'}),
          (
            LibraryCommand.searchMissing,
            {'name': 'MissingAlbumSearch', 'monitored': true},
          ),
        ]) {
          test('${command.name} starts with exactly its body', () async {
            final started = await ok(
              (harness.commands as LibraryCommands).startLibraryCommand(
                command,
              ),
            );

            expect(sentBody(server.writes.single), body);
            expect(started.id, isPositive);
          });
        }

        test('the manual import is reprocessed and then imported', () async {
          final raw = server
              .pageRows('activity_queue')
              .singleWhere((r) => r['trackedDownloadState'] == 'importFailed');
          final item = (await ok(harness.queue.queue()))
              .singleWhere((item) => item.id == raw['id']);
          final candidates = await ok(harness.queue.importCandidates(item));
          server.requests.clear();
          final chosen = [
            for (final candidate in candidates)
              ManualImportCandidate(
                path: candidate.path,
                size: candidate.size,
                rawJson: candidate.rawJson,
                downloadId: candidate.downloadId,
                matchedRef: candidate.matchedRef,
                albumId: 2,
                trackIds: const [1],
                quality: candidate.quality,
                selected: true,
              ),
          ];

          final answer = await ok(harness.queue.reprocess(chosen));
          final command = await ok(harness.queue.importFiles(answer));

          expect(answer, hasLength(candidates.length));
          expect(server.writes.first.path, 'api/v1/manualimport');
          expect(server.writes.last.path, 'api/v1/command');
          final body = sentBody(server.writes.last)! as Wire;
          expect(body['name'], 'ManualImport');
          expect(body['importMode'], 'auto');
          expect(body['files'], hasLength(candidates.length));
          expect(
            command.id,
            _wire(server.data('activity_command_manualimport'))['id'],
          );
        });
      });
    });
  }
}
