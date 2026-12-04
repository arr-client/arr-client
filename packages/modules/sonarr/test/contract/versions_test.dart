// The module's reads and an edit against what Sonarr 4.0.0.748 (the supported
// minimum, a stable build of December 2023) and 5.0.0.3041 (a develop build,
// best effort) answered, so that a difference in their shapes shows here.
//
// The recordings are in test/fixtures/<version>/, from throwaway servers of the
// dev stack's kind (lscr.io/linuxserver/sonarr:4.0.0.748-ls221 and
// develop-5.0.0.3041-ls213) with qBittorrent 4.4.5 as the download client and a
// made-up Torznab indexer, and passed tool/sanitize_fixture.dart. Five public
// series were added (a standard one, an anime, a daily show, one with a season
// 0, and one more standard one); made-up files were imported by hand into one.
// A release was pushed for each of two files that qBittorrent holds, so that a
// queue entry is blocked or pending import; another was grabbed from a search
// and marked failed, which gives the blocklist. wanted/missing is cut to the
// first three records, the calendar to eight and the lookup to four.
//
// What differs between the versions, and what the module reads of it:
//   4.0.0.748  no tmdbId or minUpgradeFormatScore (previousAiring is there when an aired episode is monitored); a series
//              statistics `percentOfEpisodes` that is an integer
//   5.0.0.3041 more fields on series and lookups (seasonTypes, translations,
//              language, originalTitle, folders) and sizes in the quality
//              profile items; the module reads none of them, and an edit must
//              send them back as they came.
// The queue here is the one the module asks for (`includeUnknownSeriesItems`),
// so its records have no series or episode.

import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/sonarr_module.dart';

import 'manage_support.dart';
import 'support.dart';

const _versions = ['4.0.0.748', '5.0.0.3041'];

/// The series with a file (Pioneer One), the anime, and the episode that was
/// searched for in the recordings.
const _fileSeries = 5;
const _animeSeries = 1;
const _searched = 4843;

Object? _read(String version, String name) =>
    jsonDecode(File('test/fixtures/$version/$name.json').readAsStringSync());

Result<ServiceResponse, HttpError> _json(Object? json, [int status = 200]) =>
    FakeSonarr.body(jsonEncode(json), status: status);

/// A Sonarr that answers what the recordings hold, and takes an edit.
class VersionServer extends FakeSonarr {
  VersionServer(this.version);

  final String version;

  /// Whether the reads of episode files fail (the others are as recorded).
  bool failFiles = false;

  /// What the reads of episode files answer, if not the recording.
  String? filesBody;

  /// What the reads of one series answer, if not the recording.
  String? seriesBody;

  /// The episode of the series with a file that has one (its id differs by
  /// version).
  int get withFile =>
      list('episode_5').singleWhere((e) => e['hasFile'] == true)['id']! as int;

  Object? data(String name) => _read(version, name);

  List<Map<String, Object?>> list(String name) =>
      (data(name)! as List<Object?>).cast<Map<String, Object?>>();

  Map<String, Object?> page(String name) => data(name)! as Map<String, Object?>;

  List<Map<String, Object?>> pageRows(String name) =>
      (page(name)['records']! as List<Object?>).cast<Map<String, Object?>>();

  Map<String, Object?> seriesById(int id) =>
      list('series').singleWhere((s) => s['id'] == id);

  /// What the server does with includeSeries and includeEpisodeFile: 4.0.0.748
  /// ignores them (the recording is as it answered), the others embed both.
  Map<String, Object?> _embedded(Map<String, Object?> episode) {
    if (version == '4.0.0.748') return episode;
    return {
      ...episode,
      'series': seriesById(episode['seriesId']! as int),
      if (episode['hasFile'] == true)
        'episodeFile': list('episodefile_5')
            .singleWhere((f) => f['id'] == episode['episodeFileId']),
    };
  }

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    requests.add(request);
    final path = request.path.substring('api/v3/'.length);
    final query = request.query;
    if (request.method == HttpMethod.put && path.startsWith('series/')) {
      return FakeSonarr.body('{}', status: 202, write: true);
    }
    if (request.method == HttpMethod.post && path == 'command') {
      return FakeSonarr.body(
        jsonEncode(data('command_search_episode')),
        status: 201,
        write: true,
      );
    }
    if (request.method != HttpMethod.get) {
      fail('unexpected write: ${request.method.name} $path');
    }
    final seriesId = query['seriesId']?.single;
    switch (path) {
      case 'system/status':
        return _json(data('system_status'));
      case 'series':
        return _json(data('series'));
      case 'series/lookup':
        return _json(
          query['term']!.single.startsWith('tvdb:')
              ? data('series_lookup_tvdb')
              : data('series_lookup'),
        );
      case 'episode':
        if (query.containsKey('episodeIds')) {
          final id = query['episodeIds']!.single;
          return _json(
            [
              for (final name in ['episode_5', 'episode_4840', 'episode_1'])
                ...list(name).where((e) => '${e['id']}' == id),
            ].map(_embedded).toList(),
          );
        }
        return _json(switch (seriesId) {
          '$_fileSeries' => data('episode_5'),
          '$_animeSeries' => data('episode_1'),
          _ => const <Object>[],
        });
      case 'episodefile':
        if (failFiles) return _json({'message': 'down'}, 500);
        if (filesBody case final body?) return FakeSonarr.body(body);
        if (query.containsKey('episodeFileIds')) {
          return _json([
            for (final file in list('episodefile_5'))
              if ('${file['id']}' == query['episodeFileIds']!.single) file,
          ]);
        }
        return _json(
          seriesId == '$_fileSeries' ? data('episodefile_5') : const <Object>[],
        );
      case 'queue':
        return _json(data('queue'));
      case 'history':
        // Both servers embed the episode and series only when asked for
        // (history_with_episodes is the same read with both flags).
        final withEpisodes =
            query['includeEpisode']?.single == 'true' &&
            query['includeSeries']?.single == 'true';
        return _json(
          query.containsKey('eventType')
              ? data('history_imports')
              : withEpisodes
              ? data('history_with_episodes')
              : data('history'),
        );
      case 'history/series':
        return _json(data('history_series'));
      case 'history/since':
        return _json(data('history_since'));
      case 'wanted/missing':
        return _json(data('wanted_missing'));
      case 'wanted/cutoff':
        return _json(data('wanted_cutoff'));
      case 'language':
      case 'qualitydefinition':
      case 'blocklist':
      case 'calendar':
      case 'release':
      case 'health':
      case 'diskspace':
      case 'manualimport':
      case 'rootfolder':
      case 'qualityprofile':
      case 'tag':
        return _json(switch (path) {
          'release' => data('releases'),
          'manualimport' => data('manualimport'),
          _ => data(path),
        });
    }
    final one = RegExp(r'^series/(\d+)$').firstMatch(path);
    if (one != null && seriesBody != null) {
      return FakeSonarr.body(seriesBody!);
    }
    if (one != null) return _json(seriesById(int.parse(one[1]!)));
    return _json({'message': 'NotFound'}, 404);
  }
}

void main() {
  for (final version in _versions) {
    group('Sonarr $version', () {
      late VersionServer server;
      late Harness harness;

      setUp(() {
        server = VersionServer(version);
        harness = Harness(server: server);
      });

      test('the connection test reads the status', () async {
        final probe = await ok(SonarrModule().probe(harness.context));

        expect(probe.product, 'Sonarr');
        expect(probe.version, version);
        // 4.0.20.3014 is the version the module was written against.
        expect(probe.newerThanTested, version.startsWith('5'));
      });

      test('the library holds every series, as the server says', () async {
        final raw = server.list('series');

        final items = await ok(harness.library.list());

        expect(items.map((item) => item.ref.remoteId), [
          for (final s in raw) s['id'],
        ]);
        for (final item in items.cast<Series>()) {
          final r = server.seriesById(item.ref.remoteId);
          expect(item.title, isNotEmpty);
          expect(item.monitored, r['monitored']);
          expect(item.seriesType.name, r['seriesType']);
          expect(item.status.name, r['status']);
          expect(item.qualityProfileId, r['qualityProfileId']);
          expect(item.seasons.length, (r['seasons']! as List<Object?>).length);
          expect(item.state, isNot(ItemState.downloaded));
        }
        expect(
          items.cast<Series>().map((s) => s.seriesType),
          containsAll([
            SeriesType.standard,
            SeriesType.anime,
            SeriesType.daily,
          ]),
        );
      });

      // Real records. 4.0.0.748 queues three transfers and a finished
      // importPending entry for the series; 5.0.0.3041 only an importBlocked
      // one (#206).
      test(
        'the series with a file reads its downloads by what they do',
        () async {
          final item =
              await ok(harness.library.item(seriesRef(_fileSeries))) as Series;

          expect(item.sizeOnDisk, greaterThan(0));
          expect(
            item.state,
            version == '5.0.0.3041'
                ? ItemState.needsAttention
                : ItemState.downloading,
          );
        },
      );

      test('episodes of a series, with the file of one', () async {
        final raw = server.list('episode_5');

        final episodes = (await ok(
          harness.library.children(seriesRef(_fileSeries)),
        )).cast<Episode>();

        expect(episodes.length, raw.length);
        for (final (index, episode) in episodes.indexed) {
          expect(episode.seasonNumber, raw[index]['seasonNumber']);
          expect(episode.episodeNumber, raw[index]['episodeNumber']);
          expect(episode.hasFile, raw[index]['hasFile']);
          expect(episode.airDateUtc, isNotNull);
        }
        expect(episodes.where((e) => e.hasFile), hasLength(1));
      });

      // Sonarr 4.0.0.748 ignores includeEpisodeFile on GET episode (issue 196).
      test('the file of an episode is read from the episode list', () async {
        final episodes = (await ok(
          harness.library.children(seriesRef(_fileSeries)),
        )).cast<Episode>();

        expect(episodes.singleWhere((e) => e.hasFile).file?.size, 2097152);
      });

      test('the episode with a file shows the file and its series', () async {
        final item = await ok(
          harness.library.item(episodeRef(server.withFile)),
        ) as Episode;
        final files = await ok(
          harness.library.files(episodeRef(server.withFile)),
        );

        expect(item.file?.size, 2097152);
        expect(item.parentTitle, isNotEmpty);
        expect(files.single.size, 2097152);
      });

      int reads(String prefix) => server.requests
          .where((r) => r.path.startsWith('api/v3/$prefix'))
          .length;

      test('what is embedded is not read again', () async {
        final old = version == '4.0.0.748';

        await ok(harness.library.children(seriesRef(_fileSeries)));
        // The series itself, and the files of it where they are not embedded.
        expect(reads('series/'), 1);
        expect(reads('episodefile'), old ? 1 : 0);

        await ok(harness.library.item(episodeRef(server.withFile)));
        // One read of the file and one of the series, only where missing.
        expect(reads('series/'), old ? 2 : 1);
        expect(reads('episodefile'), old ? 2 : 0);
      });

      test('the file of an episode reads no series', () async {
        await ok(harness.library.files(episodeRef(server.withFile)));

        expect(reads('series/'), 0);
        expect(reads('episodefile'), version == '4.0.0.748' ? 1 : 0);
      });

      // Where the file or the series cannot be read, the screens get the
      // failure (and their retry), never an episode that says it has no file.
      group('when the file cannot be read', () {
        setUp(() => server.failFiles = true);

        test('the episode is the failure', () async {
          final result = await harness.library.item(
            episodeRef(server.withFile),
          );

          expect(
            result,
            version == '4.0.0.748'
                ? isA<Err<Object?, Object?>>()
                : isA<Ok<Object?, Object?>>(),
          );
        });

        test('the episodes of a season are the failure', () async {
          final result = await harness.library.children(seriesRef(_fileSeries));

          expect(
            result,
            version == '4.0.0.748'
                ? isA<Err<Object?, Object?>>()
                : isA<Ok<Object?, Object?>>(),
          );
        });

        test('the files of the episode are the failure', () async {
          final result = await harness.library.files(
            episodeRef(server.withFile),
          );

          expect(
            result,
            version == '4.0.0.748'
                ? isA<Err<Object?, Object?>>()
                : isA<Ok<Object?, Object?>>(),
          );
        });
      });

      // What is not a list of files (an object, or no JSON at all) is a
      // malformed answer, not an exception nobody catches.
      group('when the files are not a list', () {
        for (final body in ['{"id": 1}', '[1, 2]', 'not json']) {
          group(body, () {
            setUp(() => server.filesBody = body);

            test('the episode is malformed', () async {
              if (version != '4.0.0.748') return;
              expect(
                await failureOf(
                  harness.library.item(episodeRef(server.withFile)),
                ),
                isA<MalformedResponse>(),
              );
            });

            test('the episodes of a season are malformed', () async {
              if (version != '4.0.0.748') return;
              expect(
                await failureOf(
                  harness.library.children(seriesRef(_fileSeries)),
                ),
                isA<MalformedResponse>(),
              );
            });

            test('the files of the episode are malformed', () async {
              if (version != '4.0.0.748') return;
              expect(
                await failureOf(
                  harness.library.files(episodeRef(server.withFile)),
                ),
                isA<MalformedResponse>(),
              );
            });
          });
        }
      });

      test(
        'a series that is not an object makes the episode malformed',
        () async {
          if (version != '4.0.0.748') return;
          server.seriesBody = '[1]';

          expect(
            await failureOf(harness.library.item(episodeRef(server.withFile))),
            isA<MalformedResponse>(),
          );
        },
      );

      test('4.0.0.748 sends no episodeFile where 5.0.0.3041 does', () {
        final withFile = server
            .list('episode_5')
            .singleWhere((e) => e['hasFile'] == true);

        expect(withFile.containsKey('episodeFile'), version != '4.0.0.748');
      });

      test('episodes of an anime, whose numbers are absolute too', () async {
        final raw = server.list('episode_1');
        expect(raw.first, contains('absoluteEpisodeNumber'));

        final episodes = (await ok(
          harness.library.children(seriesRef(_animeSeries)),
        )).cast<Episode>();

        expect(episodes.length, raw.length);
        // The module reads the absolute number and the type of the series.
        for (final (index, episode) in episodes.indexed) {
          expect(episode.seriesType, SeriesType.anime);
          expect(
            episode.absoluteEpisodeNumber,
            raw[index]['absoluteEpisodeNumber'],
          );
        }
        expect(
          episodes.map((e) => e.absoluteEpisodeNumber).nonNulls,
          isNotEmpty,
        );
      });

      test('the files of a series', () async {
        final files = await ok(harness.library.files(seriesRef(_fileSeries)));

        expect(files, hasLength(1));
        expect(files.single.quality?.name, isNotEmpty);
      });

      test('the root folders, quality profiles and tags', () async {
        final options = await ok(harness.library.options());

        expect(options, isNotEmpty);
        expect(server.list('qualityprofile').length, greaterThanOrEqualTo(6));
        expect(server.list('rootfolder').length, 2);
      });

      test('a search finds series, one the server has among them', () async {
        final found = await ok(harness.lookup.lookup('pioneer one'));
        expect(found, hasLength(4));

        final byId = await ok(harness.lookup.lookup('tvdb:76885'));
        expect(byId, hasLength(1));
        expect(byId.single.externalIds.tvdbId, 76885);
      });

      test('the add options', () async {
        final options = await ok(harness.lookup.addOptions(MediaKind.series));

        expect(options.serverOptions, isNotEmpty);
      });

      test(
        'the queue: pending and blocked imports with their messages',
        () async {
          final raw = (server.page('queue')['records']! as List<Object?>)
              .cast<Map<String, Object?>>();

          final queue = await ok(harness.queue.queue());

          expect(queue.length, raw.length);
          // These recordings were made before the module asked for the
          // episode and series of queue entries, so they name none: an entry
          // of a server that sends none is as it was. 4.0.20.3014's queue
          // recording has them (queue_test.dart). Neither 4.0.0.748 nor
          // 5.0.0.3041 has been asked with the includes.
          expect(queue.map((item) => item.episode), everyElement(isNull));
          expect(queue.map((item) => item.id), [for (final r in raw) r['id']]);
          for (final item in queue) {
            expect(item.title, isNotEmpty);
            expect(item.downloadId, isNotEmpty);
            expect(item.progress, inInclusiveRange(0.0, 1.0));
          }
          expect(
            queue.where((item) => item.messages.isNotEmpty),
            isNotEmpty,
            reason: 'a completed download that cannot be imported says why',
          );
        },
      );

      test('the history, the events since a time and the blocklist', () async {
        final events = await ok(harness.history.history());
        final rawEvents = server.pageRows('history');
        expect(events.items.length, rawEvents.length);
        expect(events.items.map((e) => e.eventType.name), contains('grabbed'));

        final since = await ok(
          harness.history.eventsSince(DateTime.utc(2026, 12)),
        );
        expect(since.length, server.list('history_since').length);

        final blocked = await ok(harness.history.blocklist());
        expect(blocked.items, hasLength(1));
        expect(blocked.items.single.itemRef?.remoteId, _fileSeries);
        expect(blocked.items.single.sourceTitle, isNotEmpty);
      });

      // Real records of two anime grabs (Cowboy Bebop, absolute 5 and 6 of
      // season 1 episodes 15 and 16) and, for a release holding two episodes,
      // one record per episode under the one title.
      test('the history with episodes names each event\'s episode', () async {
        final raw = server.pageRows('history_with_episodes');

        final page = await ok(harness.history.history(withEpisodes: true));

        final asked = server.requests.where((r) => r.path == 'api/v3/history');
        expect(asked, hasLength(1));
        expect(asked.single.query['includeEpisode'], ['true']);
        expect(asked.single.query['includeSeries'], ['true']);
        expect(page.items.map((event) => event.id), [
          for (final record in raw) record['id'],
        ]);
        for (final event in page.items) {
          final record = raw.singleWhere((r) => r['id'] == event.id);
          final episode = record['episode']! as Map<String, Object?>;
          final series = record['series']! as Map<String, Object?>;
          expect(event.episode, isNotNull);
          expect(event.episode!.seasonNumber, episode['seasonNumber']);
          expect(event.episode!.episodeNumber, episode['episodeNumber']);
          expect(event.episode!.seriesType.name, series['seriesType']);
          expect(
            event.episode!.absoluteEpisodeNumber,
            episode['absoluteEpisodeNumber'],
          );
        }
        final anime = page.items
            .where((e) => e.episode!.seriesType == SeriesType.anime)
            .toList();
        expect(anime.map((e) => e.episode!.absoluteEpisodeNumber), [6, 5]);
        // The pack's two episodes are two events of one release.
        final pack = page.items
            .where((e) => e.episode!.seriesType == SeriesType.standard)
            .toList();
        expect(pack.length, greaterThanOrEqualTo(2));
        expect(
          pack.map((e) => e.sourceTitle).toSet().length,
          lessThan(pack.length),
        );
        expect(
          pack.map((e) => e.episode!.absoluteEpisodeNumber),
          everyElement(isNull),
        );
      });

      test('the history without episodes is lean and names none', () async {
        final page = await ok(harness.history.history());

        final asked = server.requests.where((r) => r.path == 'api/v3/history');
        expect(asked.single.query.containsKey('includeEpisode'), isFalse);
        expect(asked.single.query.containsKey('includeSeries'), isFalse);
        expect(page.items.map((event) => event.episode), everyElement(isNull));
      });

      test('the history of an episode', () async {
        final events = await ok(
          harness.history.history(target: episode(_searched)),
        );

        expect(events.items, isNotEmpty);
      });

      test('the calendar and the imports of a day', () async {
        final events = await ok(
          harness.calendar.events(
            DateTime.utc(2026, 11, 30),
            DateTime.utc(2026, 12, 10),
          ),
        );
        expect(events, isNotEmpty);
        // The show is a daily one: its episodes are named by the day.
        for (final event in events) {
          expect(event.title, matches(RegExp(r' - 20\d\d-\d\d-\d\d - ')));
          expect(event.title, isNot(matches(RegExp(r'S\d+E\d+'))));
        }

        final recent = await ok(harness.calendar.recentlyAdded());
        expect(recent, isNotEmpty);
      });

      test('what is wanted', () async {
        final missing = await ok(harness.wanted.missing());
        expect(missing.items, hasLength(3));
        expect(missing.hasMore, isTrue);
        for (final episode in missing.items.cast<Episode>()) {
          expect(episode.seriesType, SeriesType.daily);
          expect(episode.airDay, isNotNull);
        }

        final cutoff = await ok(harness.wanted.cutoffUnmet());
        expect(cutoff.items, isEmpty);
      });

      test('health and disk space', () async {
        final issues = await ok(harness.health.health());
        expect(issues.length, server.list('health').length);
        expect(issues, isNotEmpty);

        final disks = await ok(harness.health.diskSpace());
        expect(disks.length, server.list('diskspace').length);
        expect(disks.first.total, greaterThan(0));
      });

      test('the releases of an episode, accepted and rejected', () async {
        final releases = await ok(
          harness.releases.releases(episode(_searched)),
        );

        expect(releases, hasLength(server.list('releases').length));
        expect(releases.where((r) => r.downloadAllowed), isNotEmpty);
        expect(releases.where((r) => r.rejections.isNotEmpty), isNotEmpty);
        for (final release in releases) {
          expect(release.guid, isNotEmpty);
          expect(release.title, isNotEmpty);
        }
      });

      test('a search command is read back', () async {
        final command = await ok(harness.commands.search([episode(_searched)]));

        expect(command.id, isPositive);
      });

      test('the candidates of a manual import', () async {
        final item = (await ok(harness.queue.queue())).first;

        final candidates = await ok(harness.queue.importCandidates(item));

        expect(candidates, hasLength(server.list('manualimport').length));
        expect(candidates.single.matchedRef?.remoteId, _fileSeries);
        expect(candidates.single.episodeIds, isNotEmpty);
      });

      test('an edit writes the series back as it came', () async {
        final sent = server.seriesById(_fileSeries);

        await ok(
          harness.library.edit(
            seriesRef(_fileSeries),
            const ItemEdit(seriesType: SeriesType.daily),
          ),
        );

        final put = server.requests.lastWhere(
          (r) => r.method == HttpMethod.put,
        );
        expect(jsonDecode(jsonEncode((put.body! as JsonBody).value)), {
          ...sent,
          'seriesType': 'daily',
        });
      });
    });
  }

  group('what differs between the versions', () {
    test('4.0.0.748 has no tmdbId or minUpgradeFormatScore', () {
      final series = (_read('4.0.0.748', 'series')! as List<Object?>)
          .cast<Map<String, Object?>>();
      final profiles = (_read('4.0.0.748', 'qualityprofile')! as List<Object?>)
          .cast<Map<String, Object?>>();

      for (final s in series) {
        expect(s, isNot(contains('tmdbId')));
      }
      for (final p in profiles) {
        expect(p, isNot(contains('minUpgradeFormatScore')));
      }
    });

    test('5.0.0.3041 has the fields that came after 4.0', () {
      final series = (_read('5.0.0.3041', 'series')! as List<Object?>)
          .cast<Map<String, Object?>>();

      for (final s in series) {
        expect(s, contains('tmdbId'));
        expect(s, contains('seasonTypes'));
        expect(s, contains('translations'));
        expect(s, contains('originalTitle'));
      }
    });
  });
}
