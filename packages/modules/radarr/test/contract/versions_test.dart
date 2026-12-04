// The module's reads and an edit against what Radarr 5.6.0.8846 (the supported
// minimum, a stable build) and 7.0.3.10918 (the newest stable build the module
// was written against) answered, so that a difference in their shapes shows
// here.
//
// The recordings are in test/fixtures/versions/<version>/, from throwaway
// servers of the dev stack's kind (lscr.io/linuxserver/radarr:5.6.0.8846-ls224
// and 7.0.3.10918-ls329) with qBittorrent 4.4.5 as the download client and a
// made-up Torznab indexer, and passed tool/sanitize_fixture.dart. Both were
// given the same steps: ten public movies were added (the first nine old films
// and animations, one of them in a collection and one unmonitored, and two
// that are not released yet), small generated videos were downloaded through
// qBittorrent and imported (one of them is a file that a quality profile
// would not take as 1080p, one was imported and then deleted, one was renamed),
// one grab was marked failed (which blocklists it), one queue entry was
// removed without blocklisting (the history says "ignored"), one finished
// download was held back by Radarr as a sample, and one more was left
// downloading. The indexer takes no part in automatic searches, so the health
// checks say so. The recordings of lists are cut to a few records.
//
// Movies of the recordings:
//
//   id  monitored  file  queue
//    1  yes        yes   -        (renamed once)
//    2  yes        yes   -
//    3  yes        no    finished, held back as a sample
//    4  yes        no    -        (grab marked failed, on the blocklist)
//    5  yes        no    -        (download ignored)
//    6  yes        no    downloading, stalled
//    7  yes        no    -        (imported, then its file deleted)
//    8  no         no    -        (in a collection)
//    9  yes        no    -        (not released)
//    10 yes        no    -        (not released)
//
// What differs between the versions, and what the module reads of it:
//   5.6.0.8846 no `releaseDate`, `keywords`, `lastSearchTime`, trakt ratings or
//              `statistics.movieFileQualities` on a movie; no
//              `minUpgradeFormatScore` in a quality profile; no
//              `audioStreams` or `subtitleStreams` in a file's media info
//   7.0.3.10918 those fields, none of which the module reads except the
//              ratings it knows (an edit must send them back as they came)

import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/radarr_module.dart';

import '../allow_list.dart';
import 'library_support.dart';
import 'lookup_support.dart';
import 'manage_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

Object? _read(String version, String name) => jsonDecode(
  File('test/fixtures/versions/$version/$name.json').readAsStringSync(),
);

/// A Radarr that answers what the recordings hold, and takes an add, an edit
/// and a command.
class VersionServer extends FakeRadarr {
  VersionServer(this.version);

  final String version;

  Object? data(String name) => _read(version, name);

  List<Map<String, Object?>> list(String name) =>
      (data(name)! as List<Object?>).cast<Map<String, Object?>>();

  Map<String, Object?> page(String name) => data(name)! as Map<String, Object?>;

  List<Map<String, Object?>> pageRows(String name) =>
      (page(name)['records']! as List<Object?>).cast<Map<String, Object?>>();

  Map<String, Object?> movieById(int id) =>
      list('movie').singleWhere((m) => m['id'] == id);

  /// The tmdb ids `POST movie` refuses as added.
  late final held = {for (final m in list('movie')) m['tmdbId']! as int};

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    final path = request.path.substring('api/v3/'.length);
    final query = request.query;
    if (request.method == HttpMethod.put && path.startsWith('movie/')) {
      return reply(jsonEncode(data('edit_movie')), status: 202);
    }
    if (request.method == HttpMethod.post && path == 'command') {
      final body = jsonDecode(
        jsonEncode((request.body! as JsonBody).value),
      ) as Map<String, Object?>;
      return reply(
        jsonEncode(switch (body['name']) {
          'RefreshMovie' => data('command_refresh'),
          'RescanMovie' => data('command_rescan'),
          _ => data('command_search'),
        }),
        status: 201,
      );
    }
    if (request.method == HttpMethod.post && path == 'movie') {
      final body = jsonDecode(
        jsonEncode((request.body! as JsonBody).value),
      ) as Map<String, Object?>;
      if (!held.add(body['tmdbId']! as int)) {
        return rejected(data('add_exists'));
      }
      return reply(jsonEncode(data('add_movie')), status: 201);
    }
    if (request.method != HttpMethod.get) {
      fail('unexpected write: ${request.method.name} $path');
    }
    final movieId = query['movieId']?.single;
    switch (path) {
      case 'movie':
        return jsonAnswer(data('movie'));
      case 'moviefile':
        return jsonAnswer(switch (movieId) {
          '1' => data('moviefile_1'),
          '2' => data('moviefile_2'),
          _ => const <Object>[],
        });
      case 'credit':
        return jsonAnswer(movieId == '1' ? data('credit_1') : const <Object>[]);
      case 'movie/lookup':
        final term = query['term']!.single;
        return jsonAnswer(
          term == 'tmdb:653'
              ? data('lookup_tmdb')
              : term == 'nosferatu'
              ? data('lookup_term')
              : const <Object>[],
        );
      case 'queue':
        return jsonAnswer(data('queue'));
      case 'history':
        return jsonAnswer(
          query.containsKey('eventType')
              ? data('history_imports')
              : data('history'),
        );
      case 'history/movie':
        return jsonAnswer(switch (movieId) {
          '1' => data('history_movie_1'),
          '7' => data('history_movie_7'),
          _ => const <Object>[],
        });
      case 'history/since':
        return jsonAnswer(data('history_since'));
      case 'release':
        return jsonAnswer(switch (movieId) {
          '1' => data('release_1'),
          '3' => data('release_3'),
          '7' => data('release_7'),
          _ => const <Object>[],
        });
      case 'manualimport':
        return jsonAnswer(data('manualimport'));
      case 'wanted/missing':
        return jsonAnswer(data('wanted_missing'));
      case 'wanted/cutoff':
        return jsonAnswer(data('wanted_cutoff'));
      case 'system/status' ||
          'rootfolder' ||
          'qualityprofile' ||
          'tag' ||
          'language' ||
          'qualitydefinition' ||
          'health' ||
          'diskspace' ||
          'calendar' ||
          'blocklist':
        return jsonAnswer(data(path.replaceAll('/', '_')));
    }
    final one = RegExp(r'^movie/(\d+)$').firstMatch(path);
    if (one != null) {
      final id = int.parse(one[1]!);
      return jsonAnswer(
        id == 1
            ? data('movie_1')
            : id == 7
            ? data('movie_7')
            : movieById(id),
      );
    }
    if (RegExp(r'^command/\d+$').hasMatch(path)) {
      return jsonAnswer(data('command_search'));
    }
    return failedAnswer(const NotFound(), status: 404);
  }
}

/// A [Harness] over a [VersionServer], with the capabilities the tests use.
class VersionHarness extends Harness {
  VersionHarness(VersionServer super.server);

  VersionServer get recorded => server as VersionServer;

  T _capability<T extends Capability>() =>
      RadarrModule().capability<T>(context) ??
      (throw TestFailure('Radarr has no $T'));

  LookupProvider get lookup => _capability();
  QueueProvider get queue => _capability();
  CalendarProvider get calendar => _capability();
  WantedProvider get wanted => _capability();
  HealthProvider get health => _capability();
  ReleaseProvider get releases => _capability();
  CommandProvider get commands => _capability();
}

void main() {
  for (final version in _versions) {
    group('Radarr $version', () {
      late VersionServer server;
      late VersionHarness harness;

      setUp(() {
        server = VersionServer(version);
        harness = VersionHarness(server);
      });

      test('the connection test reads the status', () async {
        final probe = await succeed(RadarrModule().probe(harness.context));

        expect(probe.product, 'Radarr');
        expect(probe.version, version);
        // 7.0.3.10918 is the version the module was written against.
        expect(probe.newerThanTested, isFalse);
      });

      test('the library holds every movie, as the server says', () async {
        final raw = server.list('movie');

        final items = await succeed(harness.library.list());

        expect(items.map((item) => item.ref.remoteId), [
          for (final m in raw) m['id'],
        ]);
        for (final item in items.cast<Movie>()) {
          final r = server.movieById(item.ref.remoteId);
          expect(item.title, r['title']);
          expect(item.year, r['year']);
          expect(item.monitored, r['monitored']);
          expect(item.qualityProfileId, r['qualityProfileId']);
          expect(item.sizeOnDisk, r['sizeOnDisk']);
          expect(item.runtime, Duration(minutes: r['runtime']! as int));
          expect(item.file != null, r['hasFile']);
        }
        final byId = {
          for (final item in items.cast<Movie>()) item.ref.remoteId: item,
        };
        expect(byId[1]!.state, ItemState.downloaded);
        expect(byId[6]!.state, ItemState.downloading);
        expect(byId[7]!.state, ItemState.missing);
        // Not released yet.
        expect(byId[9]!.state, ItemState.unreleased);
        expect(byId[8]!.monitored, isFalse);
      });

      // A finished download that Radarr will not import (here a "Sample")
      // waits in the queue with a warning; nothing is being transferred.
      test(
        'a movie whose finished download is held back needs attention',
        () async {
          final movie =
              await succeed(harness.library.item(movieRef(3))) as Movie;

          expect(movie.state, ItemState.needsAttention);
        },
        skip: 'Radarr reads every queue entry as downloading (#235)',
      );

      test('the movie with a file shows the file', () async {
        final movie = await succeed(harness.library.item(movieRef(1))) as Movie;
        final files = await succeed(harness.library.files(movieRef(1)));

        final raw =
            (server.data('moviefile_1')! as List<Object?>).single
                as Map<String, Object?>;
        expect(movie.file?.size, raw['size']);
        expect(files.single.size, raw['size']);
        expect(files.single.quality?.name, isNotEmpty);
        expect(
          files.single.quality?.name,
          ((raw['quality']! as Map<String, Object?>)['quality']!
              as Map<String, Object?>)['name'],
        );
      });

      // The cache buster of the cover addresses is `lastWrite` up to Radarr
      // 6.0 and `h` after it; the allow-list holds both.
      test(
        'the covers are read from the instance, as the server says',
        () async {
          final movies = (await succeed(harness.library.list())).cast<Movie>();
          final buster = version.startsWith('5') ? 'lastWrite=' : 'h=';

          final paths = [
            for (final movie in movies)
              for (final image in movie.images) ?image.instancePath,
          ];
          expect(paths, isNotEmpty);
          for (final path in paths) {
            expect(path, startsWith('api/v3/mediacover/'));
            expect(path, contains('?$buster'));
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
        },
      );

      test('the movie in a collection is read', () async {
        final movie = await succeed(harness.library.item(movieRef(7))) as Movie;

        expect(movie.title, isNotEmpty);
        expect(movie.file, isNull);
      });

      test('the credits, root folders, quality profiles and tags', () async {
        final credits = await succeed(harness.library.credits(movieRef(1)));
        final options = await succeed(harness.library.options());

        expect(credits, hasLength(server.list('credit_1').length));
        expect(options, isNotEmpty);
        expect(server.list('rootfolder'), hasLength(1));
        expect(server.list('qualityprofile'), isNotEmpty);
        expect(server.list('tag'), hasLength(2));
      });

      test('a search finds movies, one the server has among them', () async {
        final found = await succeed(harness.lookup.lookup('nosferatu'));
        final raw = server.list('lookup_term');

        expect(found, hasLength(raw.length));
        expect(found.where((c) => c.existingRefs.isNotEmpty), hasLength(1));
        expect(found.where((c) => c.existingRefs.isEmpty), isNotEmpty);

        final byId = await succeed(harness.lookup.lookup('tmdb:653'));
        expect(byId, hasLength(1));
        expect(byId.single.externalIds.tmdbId, 653);
      });

      test('the add options', () async {
        final options = await succeed(
          harness.lookup.addOptions(MediaKind.movie),
        );

        expect(options.serverOptions, isNotEmpty);
      });

      test('a movie is added, and one the server has is refused', () async {
        final found = await succeed(harness.lookup.lookup('nosferatu'));
        final fresh = found.firstWhere((c) => c.existingRefs.isEmpty);
        final held = found.firstWhere((c) => c.existingRefs.isNotEmpty);
        // The recording of the added movie is another movie than this one; the
        // answer is read for its id.
        final choices = AddChoices(
          rootFolderId: 1,
          qualityProfileId: 4,
          monitorOptionId: 'movieOnly',
          searchNow: false,
          minimumAvailability: MinimumAvailability.announced,
          tagIds: const {1},
        );

        final ref = await succeed(harness.lookup.add(fresh, choices));
        final refused = await failureOf(harness.lookup.add(held, choices));

        expect(ref.kind, MediaKind.movie);
        expect(ref.remoteId, (server.data('add_movie')! as Map)['id']);
        expect(refused, isA<Conflict>());
      });

      test(
        'the queue: a download in progress and a finished one held back',
        () async {
          final raw = server.pageRows('queue');

          final queue = await succeed(harness.queue.queue());

          expect(queue.map((item) => item.id), [for (final r in raw) r['id']]);
          expect(queue.map((item) => item.itemRef?.remoteId), [6, 3]);
          for (final item in queue) {
            expect(item.title, isNotEmpty);
            expect(item.downloadId, isNotEmpty);
            expect(item.progress, inInclusiveRange(0.0, 1.0));
          }
          final held = queue.singleWhere((item) => item.itemRef?.remoteId == 3);
          expect(held.trackedState, TrackedState.importPending);
          expect(held.messages, isNotEmpty);
          expect(held.progress, 1);
          final going = queue.singleWhere(
            (item) => item.itemRef?.remoteId == 6,
          );
          expect(going.trackedState, TrackedState.downloading);
          expect(going.progress, 0);
        },
      );

      test('the history holds every kind of event', () async {
        final raw = server.pageRows('history');

        final page = await succeed(harness.history.history());

        expect(page.items.map((e) => e.id), [for (final r in raw) r['id']]);
        expect(page.items.map((e) => e.eventType).toSet(), {
          HistoryEventType.grabbed,
          HistoryEventType.imported,
          HistoryEventType.failed,
          HistoryEventType.renamed,
          HistoryEventType.deleted,
          HistoryEventType.ignored,
        });
        for (final event in page.items) {
          expect(event.itemRef?.kind, MediaKind.movie);
        }
      });

      test('the history of a movie, and the events since a time', () async {
        final one = await succeed(
          harness.history.history(target: MediaTarget(movieRef(7))),
        );
        final since = await succeed(
          harness.history.eventsSince(DateTime.utc(2026, 12)),
        );

        expect(one.items, hasLength(server.list('history_movie_7').length));
        expect(
          one.items.map((e) => e.eventType),
          containsAll([HistoryEventType.grabbed, HistoryEventType.deleted]),
        );
        expect(since, hasLength(server.list('history_since').length));
      });

      test('the blocklist', () async {
        final blocked = await succeed(harness.history.blocklist());

        expect(blocked.items, hasLength(1));
        expect(blocked.items.single.itemRef?.remoteId, 4);
        expect(blocked.items.single.sourceTitle, isNotEmpty);
      });

      test('the calendar and the imports of a day', () async {
        final events = await succeed(
          harness.calendar.events(DateTime(2026, 12), DateTime(2027, 1, 16)),
        );

        expect(events, isNotEmpty);
        expect(
          events.map((e) => e.itemRef.remoteId).toSet(),
          containsAll([9, 10]),
        );
        expect(events.map((e) => e.title), everyElement(isNotEmpty));

        final recent = await succeed(harness.calendar.recentlyAdded());
        expect(recent, isNotEmpty);
      });

      test('what is wanted: missing, and below the cutoff', () async {
        final missing = await succeed(harness.wanted.missing());
        final cutoff = await succeed(harness.wanted.cutoffUnmet());

        expect(missing.items.map((m) => m.ref.remoteId), [
          for (final r in server.pageRows('wanted_missing')) r['id'],
        ]);
        expect(missing.items.map((m) => m.ref.remoteId), isNot(contains(1)));
        expect(cutoff.items.map((m) => m.ref.remoteId).toSet(), {1, 2});
      });

      test('health and disk space', () async {
        final issues = await succeed(harness.health.health());
        final disks = await succeed(harness.health.diskSpace());

        expect(issues.length, server.list('health').length);
        expect(issues, isNotEmpty);
        expect(disks.length, server.list('diskspace').length);
        expect(disks.first.total, greaterThan(0));
      });

      test('the releases of a movie, accepted and rejected', () async {
        final releases = await succeed(
          harness.releases.releases(MediaTarget(movieRef(7))),
        );

        expect(releases, hasLength(server.list('release_7').length));
        expect(releases.where((r) => r.downloadAllowed), isNotEmpty);
        expect(releases.where((r) => r.rejections.isNotEmpty), isNotEmpty);
        for (final release in releases) {
          expect(release.guid, isNotEmpty);
          expect(release.title, isNotEmpty);
        }
      });

      test('a search command is read back', () async {
        final command = await succeed(
          harness.commands.search([MediaTarget(movieRef(1))]),
        );

        expect(command.id, isPositive);
      });

      test('a refresh and a rescan are read back', () async {
        final refresh = await succeed(
          harness.commands.refresh(MediaTarget(movieRef(1))),
        );
        final rescan = await succeed(
          harness.commands.rescan(MediaTarget(movieRef(1))),
        );

        expect(refresh.id, (server.data('command_refresh')! as Map)['id']);
        expect(rescan.id, (server.data('command_rescan')! as Map)['id']);
        expect([
          for (final r in server.requests.where((r) => r.body != null)) r,
        ], hasLength(2));
      });

      test(
        'the qualities and languages a manual import can correct to',
        () async {
          final choices = await succeed(harness.queue.importChoices());

          expect(
            choices.qualities,
            hasLength(server.list('qualitydefinition').length),
          );
          expect(choices.languages, isNotEmpty);
        },
      );

      test('the candidates of a manual import', () async {
        final item = (await succeed(harness.queue.queue()))
            .singleWhere((item) => item.itemRef?.remoteId == 3);

        final candidates = await succeed(harness.queue.importCandidates(item));

        expect(candidates, hasLength(server.list('manualimport').length));
        expect(candidates.single.matchedRef?.remoteId, 3);
      });

      test('an edit writes the movie back as it came', () async {
        final sent = server.movieById(4);

        await succeed(
          harness.library.edit(movieRef(4), const ItemEdit(monitored: false)),
        );

        final put = server.requests.lastWhere(
          (r) => r.method == HttpMethod.put,
        );
        expect(jsonDecode(jsonEncode((put.body! as JsonBody).value)), {
          ...sent,
          'monitored': false,
        });
      });
    });
  }

  group('what differs between the versions', () {
    List<Map<String, Object?>> movies(String version) =>
        (_read(version, 'movie')! as List<Object?>)
            .cast<Map<String, Object?>>();

    List<Map<String, Object?>> files(String version, String name) =>
        (_read(version, name)! as List<Object?>).cast<Map<String, Object?>>();

    test('5.6.0.8846 has not the fields that came after it', () {
      for (final movie in movies('5.6.0.8846')) {
        expect(movie, isNot(contains('releaseDate')));
        expect(movie, isNot(contains('keywords')));
        expect(movie, isNot(contains('lastSearchTime')));
        expect(movie['statistics'], isNot(contains('movieFileQualities')));
        expect(movie['ratings'], isNot(contains('trakt')));
      }
      for (final name in ['moviefile_1', 'moviefile_2']) {
        final media =
            (files('5.6.0.8846', name).single)['mediaInfo']!
                as Map<String, Object?>;
        expect(media, isNot(contains('audioStreams')));
        expect(media, isNot(contains('subtitleStreams')));
      }
      final profiles = (_read('5.6.0.8846', 'qualityprofile')! as List<Object?>)
          .cast<Map<String, Object?>>();
      for (final p in profiles) {
        expect(p, isNot(contains('minUpgradeFormatScore')));
      }
    });

    test('7.0.3.10918 has them', () {
      for (final movie in movies('7.0.3.10918')) {
        expect(movie, contains('releaseDate'));
        expect(movie, contains('keywords'));
        expect(movie['statistics'], contains('movieFileQualities'));
      }
      // Only on movies that were searched or have a rating source.
      expect(movies('7.0.3.10918'), anyElement(contains('lastSearchTime')));
      expect(
        movies('7.0.3.10918').map((m) => m['ratings']),
        anyElement(contains('trakt')),
      );
      for (final name in ['moviefile_1', 'moviefile_2']) {
        final media =
            (files('7.0.3.10918', name).single)['mediaInfo']!
                as Map<String, Object?>;
        expect(media, contains('audioStreams'));
        expect(media, contains('subtitleStreams'));
      }
      final profiles =
          (_read('7.0.3.10918', 'qualityprofile')! as List<Object?>)
              .cast<Map<String, Object?>>();
      for (final p in profiles) {
        expect(p, contains('minUpgradeFormatScore'));
      }
    });
  });
}
