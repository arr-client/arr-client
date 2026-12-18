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

String? _posterUrl(List<MediaImage> images) => images
    .where((image) => image.type == MediaImageType.poster)
    .map((image) => image.remoteUrl?.toString())
    .firstOrNull;

String? _recordedPoster(Object? movie) => ((movie! as Map)['images'] as List)
    .cast<Map<String, Object?>>()
    .where((image) => image['coverType'] == 'poster')
    .map((image) => image['remoteUrl'] as String?)
    .firstOrNull;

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

  String missingFile = 'wanted_missing';
  String cutoffFile = 'wanted_cutoff';

  bool profilesDown = false;

  late final held = {for (final m in list('movie')) m['tmdbId']! as int};

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    final path = request.path.substring('api/v3/'.length);
    final query = request.query;
    if (request.method == HttpMethod.put && path == 'movie/editor') {
      return reply(
        jsonEncode(data('editor_unmonitor')),
        status: version.startsWith('5.') ? 202 : 200,
      );
    }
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
        final queue = page('queue');
        if (query['includeMovie']?.single != 'true') return jsonAnswer(queue);
        return jsonAnswer({
          ...queue,
          'records': [
            for (final record in pageRows('queue'))
              if (record['movieId'] case final int id when id > 0)
                {...record, 'movie': movieById(id)}
              else
                record,
          ],
        });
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
        return jsonAnswer(data(missingFile));
      case 'wanted/cutoff':
        return jsonAnswer(data(cutoffFile));
      case 'qualityprofile' when profilesDown:
        return failedAnswer(const NotFound(), status: 404);
      case 'system/status' ||
          'rootfolder' ||
          'qualityprofile' ||
          'tag' ||
          'language' ||
          'qualitydefinition' ||
          'health' ||
          'diskspace' ||
          'blocklist':
        return jsonAnswer(data(path.replaceAll('/', '_')));
      case 'calendar':
        return jsonAnswer(
          data(
            query['unmonitored']?.single == 'true'
                ? 'calendar_with_unmonitored'
                : 'calendar_monitored_only',
          ),
        );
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

class VersionHarness extends Harness {
  VersionHarness(VersionServer server) : super(server, server.version);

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

void _expectFacts(CandidateFacts facts, Map<String, Object?> wire) {
  expect(facts.movieStatus.name, wire['status']);
  expect(facts.genres, wire['genres']);
  expect(
    facts.runtimeMinutes,
    (wire['runtime']! as int) > 0 ? wire['runtime'] : isNull,
  );
  expect(
    facts.studio,
    (wire['studio']! as String).isNotEmpty ? wire['studio'] : isNull,
  );
  expect(facts.certification, wire['certification']);
  final ratings = (wire['ratings']! as Map<String, Object?>)
      .cast<String, Map<String, Object?>>();
  const names = {'imdb': 'IMDb', 'tmdb': 'TMDb'};
  final source = [
    'imdb',
    'tmdb',
    ...ratings.keys,
  ].firstWhere((key) => ((ratings[key]?['value'] ?? 0) as num) > 0);
  expect(facts.rating, (ratings[source]!['value']! as num).toDouble());
  expect(facts.ratingSource, names[source] ?? source);
  expect(facts.infoUrl?.host, 'www.themoviedb.org');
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
        expect(byId[6]!.state, ItemState.needsAttention);
        expect(byId[7]!.state, ItemState.missing);
        expect(byId[9]!.state, ItemState.unreleased);
        expect(byId[8]!.monitored, isFalse);
      });

      test(
        'the header facts of every movie are what the server says',
        () async {
          final items = (await succeed(harness.library.list())).cast<Movie>();

          for (final movie in items) {
            final r = server.movieById(movie.ref.remoteId);
            final language = r['originalLanguage'] as Map<String, Object?>?;
            final collection = r['collection'] as Map<String, Object?>?;
            expect(movie.status.name, r['status'], reason: '${r['id']}');
            expect(movie.originalLanguage, language?['name']);
            expect(movie.collection, collection?['title']);
            expect(movie.ids.tmdb, r['tmdbId']);
            expect(movie.ids.imdb, r['imdbId']);
            final trailer = r['youTubeTrailerId']! as String;
            expect(
              movie.ids.trailer,
              RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(trailer) ? trailer : null,
            );
            expect(movie.alternateTitles.map((title) => title.title), [
              for (final alternate in r['alternateTitles']! as List<Object?>)
                (alternate! as Map<String, Object?>)['title'],
            ]);
            expect(movie.tagIds, (r['tags']! as List<Object?>).toSet());
          }
          final byId = {for (final movie in items) movie.ref.remoteId: movie};
          expect(byId[1]!.status, MovieStatus.released);
          expect(byId[1]!.originalLanguage, 'German');
          expect(byId[1]!.collection, isNull);
          expect(byId[7]!.collection, isNotNull);
          expect(byId[7]!.tagIds, {1, 2});
          expect(byId[9]!.status, MovieStatus.announced);
          expect(byId[9]!.minimumAvailability, MinimumAvailability.released);
          expect(byId[10]!.minimumAvailability, MinimumAvailability.inCinemas);
        },
      );

      test(
        'a movie whose finished download is held back needs attention',
        () async {
          final movie =
              await succeed(harness.library.item(movieRef(3))) as Movie;

          expect(movie.state, ItemState.needsAttention);
        },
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

      test('a search reads the facts of every movie it finds', () async {
        final found = await succeed(harness.lookup.lookup('nosferatu'));
        final raw = server.list('lookup_term');

        expect(found, hasLength(raw.length));
        for (final (index, candidate) in found.indexed) {
          _expectFacts(candidate.facts, raw[index]);
        }
        expect(found.any((c) => c.facts.runtimeMinutes != null), isTrue);
        expect(found.any((c) => c.facts.certification != null), isTrue);
        expect(found.every((c) => c.facts.ratingSource != null), isTrue);
      });

      test('a search by id reads the facts of that movie', () async {
        final found = await succeed(harness.lookup.lookup('tmdb:653'));
        final raw = server.list('lookup_tmdb');

        expect(found, hasLength(1));
        _expectFacts(found.single.facts, raw.single);
        expect(found.single.facts.runtimeMinutes, raw.single['runtime']);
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

      test('the queue names each movie and carries its poster, indexer, languages and score', () async {
        final raw = server.pageRows('queue');

        final queue = await succeed(harness.queue.queue());

        expect(server.requests.last.query['includeMovie'], ['true']);
        for (final record in raw) {
          final movie = server.movieById(record['movieId']! as int);
          final item = queue.singleWhere((i) => i.id == record['id']);
          expect(item.movie?.title, movie['title']);
          expect(item.movie?.year, movie['year']);
          expect(item.movie?.images, isNotEmpty);
          expect(item.details?.seriesTitle, movie['title']);
          expect(item.details?.indexer, record['indexer']);
          expect(item.details?.customFormatScore, record['customFormatScore']);
          expect(item.details?.languages, [
            for (final language in record['languages']! as List<Object?>)
              (language! as Map)['name'],
          ]);
          expect(
            item.details?.added,
            DateTime.parse(record['added']! as String).toUtc(),
          );
        }
      });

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

      test('the history carries the poster of each movie, asked for no more '
          'than the page', () async {
        final raw = server.pageRows('history_imports');
        final controls = harness.history as HistoryControls;

        final page = await succeed(
          controls.historyFiltered(
            const HistoryFilter(eventType: HistoryEventType.imported),
          ),
        );

        expect(page.items, isNotEmpty);
        for (final (index, event) in page.items.indexed) {
          expect(
            _posterUrl(event.images),
            _recordedPoster(raw[index]['movie']),
          );
          expect(_posterUrl(event.images), isNotNull);
        }
        expect(
          server.requests.where((request) => request.path == 'api/v3/history'),
          hasLength(1),
        );
      });

      test('the blocklist carries the poster of its movie', () async {
        final raw = server.pageRows('blocklist');

        final blocked = await succeed(harness.history.blocklist());

        expect(blocked.items, isNotEmpty);
        for (final (index, entry) in blocked.items.indexed) {
          expect(
            _posterUrl(entry.images),
            _recordedPoster(raw[index]['movie']),
          );
          expect(_posterUrl(entry.images), isNotNull);
        }
        expect(
          server.requests.where(
            (request) => request.path == 'api/v3/blocklist',
          ),
          hasLength(1),
        );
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

      test(
        'the filtered history asks for the numbers of this version',
        () async {
          final controls = harness.history as HistoryControls;
          final imports = server.pageRows('history_imports');

          final page = await succeed(
            controls.historyFiltered(
              const HistoryFilter(
                eventType: HistoryEventType.imported,
                qualities: {3},
                languages: {1},
              ),
            ),
          );

          final query = server.requests.single.query;
          expect(query['eventType'], ['3']);
          expect(query['quality'], ['3']);
          expect(query['languages'], ['1']);
          expect(query['includeMovie'], ['true']);
          expect(page.items.map((e) => e.id), [
            for (final r in imports) r['id'],
          ]);
          expect(page.items.map((e) => e.eventType).toSet(), {
            HistoryEventType.imported,
          });
        },
      );

      test('every kind of event has its number on this version', () async {
        final controls = harness.history as HistoryControls;
        const numbers = {
          HistoryEventType.grabbed: '1',
          HistoryEventType.imported: '3',
          HistoryEventType.failed: '4',
          HistoryEventType.deleted: '6',
          HistoryEventType.renamed: '8',
          HistoryEventType.ignored: '9',
        };
        for (final MapEntry(key: type, value: number) in numbers.entries) {
          server.requests.clear();

          await succeed(
            controls.historyFiltered(HistoryFilter(eventType: type)),
          );

          expect(server.requests.single.query['eventType'], [number]);
        }
      });

      test('the filtered blocklist and the choices', () async {
        final controls = harness.history as HistoryControls;

        final blocked = await succeed(
          controls.blocklistFiltered(
            const BlocklistFilter(protocols: {DownloadProtocol.torrent}),
          ),
        );
        final choices = await succeed(controls.choices());

        expect(server.requests.first.query['protocols'], ['torrent']);
        expect(blocked.items.map((e) => e.protocol).toSet(), {
          DownloadProtocol.torrent,
        });
        expect(blocked.items.single.seriesTitle, isNotEmpty);
        expect(choices.qualities, isNotEmpty);
        expect(choices.languages.map((l) => l.name), contains('English'));
        expect(choices.series, isEmpty);
      });

      test('the calendar and the imports of a day', () async {
        final from = DateTime(2026, 12);
        final to = DateTime(2027, 1, 16);
        final events = await succeed(harness.calendar.events(from, to));

        expect(events.map((e) => e.itemRef.remoteId), [1]);
        expect(events.single.title, isNotEmpty);
        expect(events.single.state, ItemState.missing);

        final all = await succeed(
          harness.calendar.events(from, to, unmonitored: true),
        );

        expect(all.map((e) => e.itemRef.remoteId), [2, 1]);
        expect(all.map((e) => e.state), [
          ItemState.unmonitored,
          ItemState.missing,
        ]);
        expect(all.map((e) => e.tagIds), [
          <int>{},
          {1},
        ]);
        expect(
          [
            for (final request in harness.recorded.requests)
              if (request.path == 'api/v3/calendar')
                request.query['unmonitored']?.single,
          ],
          [null, 'true'],
        );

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

      test('a below-cutoff row names the profile cutoff, once', () async {
        final cutoff = await succeed(harness.wanted.cutoffUnmet());

        final profiles = {
          for (final profile in server.list('qualityprofile'))
            profile['id']: profile,
        };
        for (final movie in cutoff.items.cast<Movie>()) {
          final profile = profiles[movie.qualityProfileId]!;
          final target = [
            for (final item in profile['items']! as List<Object?>)
              if (item
                  case {
                    'quality': {'id': final int id, 'name': final String name},
                  }
                  when id == profile['cutoff'])
                name,
          ];
          expect(target, hasLength(1));
          expect(movie.qualityCutoff, target.single);
        }
        expect(
          cutoff.items.cast<Movie>().map((movie) => movie.qualityCutoff),
          everyElement(isNotNull),
        );
        expect([
          for (final request in server.requests)
            if (request.path == 'api/v3/qualityprofile') request,
        ], hasLength(1));
      });

      test('the current quality of a below-cutoff row is read where the '
          'server records it', () async {
        final cutoff = await succeed(harness.wanted.cutoffUnmet());

        final recorded = {
          for (final row in server.pageRows('wanted_cutoff'))
            row['id']: [
              for (final quality
                  in (row['statistics']! as Map)['movieFileQualities']
                          as List<Object?>? ??
                      const <Object?>[])
                (quality! as Map)['name'],
            ],
        };
        for (final movie in cutoff.items.cast<Movie>()) {
          final names = recorded[movie.ref.remoteId]!;
          expect(movie.fileQuality, names.isEmpty ? isNull : names.single);
        }
      });

      test('no target is guessed when the profiles cannot be read', () async {
        server.profilesDown = true;

        final cutoff = await succeed(harness.wanted.cutoffUnmet());

        expect(cutoff.items, isNotEmpty);
        expect(
          cutoff.items.cast<Movie>().map((movie) => movie.qualityCutoff),
          everyElement(isNull),
        );
      });

      group('the wanted controls', () {
        WantedControls controls() => harness.wanted as WantedControls;

        Future<List<Movie>> read(
          WantedQuery query, {
          String? missing,
          String? cutoff,
        }) async {
          if (missing != null) server.missingFile = missing;
          if (cutoff != null) server.cutoffFile = cutoff;
          final page = await succeed(
            cutoff == null
                ? controls().missingBy(query)
                : controls().cutoffUnmetBy(query),
          );
          return page.items.cast<Movie>();
        }

        Map<String, List<String>> asked(String path) =>
            server.requests.firstWhere((r) => r.path == 'api/v3/$path').query;

        final sevenOrLater = !version.startsWith('5.');

        test('offer the orders the version honours', () {
          expect(controls().sorts, [
            WantedSort.title,
            WantedSort.inCinemas,
            WantedSort.digitalRelease,
            WantedSort.physicalRelease,
            if (!sevenOrLater) WantedSort.added,
            if (sevenOrLater) WantedSort.lastSearch,
          ]);
        });

        for (final (sort, file) in <(WantedSort, String)>[
          (WantedSort.inCinemas, 'wanted_missing_in_cinemas'),
          (WantedSort.added, 'wanted_missing_added'),
          (WantedSort.lastSearch, 'wanted_missing_last_search'),
        ]) {
          test(
            'send the key the server echoed for ${sort.name} or not at all',
            () async {
              final echoed = server.page(file)['sortKey'];
              await read(WantedQuery(sort: sort), missing: file);

              final sent = asked('wanted/missing')['sortKey']!.single;
              if (controls().sorts.contains(sort)) {
                expect(sent, echoed);
              } else {
                expect(sent, 'movieMetadata.sortTitle');
              }
            },
          );
        }

        test('do not offer the order the server ignores', () {
          final echoed = server.page('wanted_missing_added')['sortKey'];

          expect(
            controls().sorts.contains(WantedSort.added),
            echoed == 'movies.added',
          );
        });

        test('read the unmonitored list', () async {
          final movies = await read(
            const WantedQuery(monitored: false),
            missing: 'wanted_missing_unmonitored',
          );

          expect(asked('wanted/missing')['monitored'], ['false']);
          expect(movies, isNotEmpty);
          for (final movie in movies) {
            expect(movie.monitored, isFalse);
          }
        });

        for (final (name, file, cutoff) in [
          ('missing', 'wanted_missing_last_search', false),
          ('cutoff unmet', 'wanted_cutoff_last_search', true),
        ]) {
          test(
            'read when $name was last searched, if the version says',
            () async {
              final movies = await read(
                const WantedQuery(sort: WantedSort.lastSearch),
                missing: cutoff ? null : file,
                cutoff: cutoff ? file : null,
              );

              final rows = server.pageRows(file);
              expect(movies.map((m) => m.ref.remoteId), [
                for (final row in rows) row['id'],
              ]);
              for (final (index, movie) in movies.indexed) {
                final wire = rows[index]['lastSearchTime'];
                expect(
                  movie.lastSearchTime,
                  wire == null ? isNull : DateTime.parse(wire as String),
                );
              }
              expect(movies.any((m) => m.lastSearchTime != null), sevenOrLater);
            },
          );
        }

        for (final monitored in [true, false]) {
          test(
            'turn movies ${monitored ? 'on' : 'off'} in one request',
            () async {
              await succeed(
                controls().setMonitored([movieRef(3), movieRef(5)], monitored),
              );

              final writes = [
                for (final r in server.requests)
                  if (r.method != HttpMethod.get) r,
              ];
              expect(writes, hasLength(1));
              expect(writes.single.path, 'api/v3/movie/editor');
              expect(writes.single.query, isEmpty);
              expect(
                jsonDecode(jsonEncode((writes.single.body! as JsonBody).value)),
                {
                  'movieIds': [3, 5],
                  'monitored': monitored,
                },
              );
            },
          );
        }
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
