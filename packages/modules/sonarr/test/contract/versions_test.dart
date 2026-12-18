import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/sonarr_module.dart';
import 'package:sonarr/src/screens/series_steps.dart';

import 'manage_support.dart';
import 'support.dart';

const _versions = ['4.0.0.748', '5.0.0.3041'];

const _fileSeries = 5;
const _animeSeries = 1;
const _searched = 4843;

Object? _read(String version, String name) =>
    jsonDecode(File('test/fixtures/$version/$name.json').readAsStringSync());

Result<ServiceResponse, HttpError> _json(Object? json, [int status = 200]) =>
    FakeSonarr.body(jsonEncode(json), status: status);

class VersionServer extends FakeSonarr {
  VersionServer(this.version);

  final String version;

  bool failFiles = false;

  String? filesBody;

  String? seriesBody;

  int get withFile =>
      list('episode_5').singleWhere((e) => e['hasFile'] == true)['id']! as int;

  Object? data(String name) => _read(version, name);

  String? searchedAt;

  Map<String, Object?> _withSearchTime(Map<String, Object?> wanted) => {
    ...wanted,
    'records': [
      for (final record in (wanted['records']! as List<Object?>))
        {...(record! as Map<String, Object?>), 'lastSearchTime': ?searchedAt},
    ],
  };

  List<Map<String, Object?>> list(String name) =>
      (data(name)! as List<Object?>).cast<Map<String, Object?>>();

  Map<String, Object?> page(String name) => data(name)! as Map<String, Object?>;

  List<Map<String, Object?>> pageRows(String name) =>
      (page(name)['records']! as List<Object?>).cast<Map<String, Object?>>();

  Map<String, Object?> seriesById(int id) =>
      list('series').singleWhere((s) => s['id'] == id);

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
        return _json(_withSearchTime(page('wanted_missing')));
      case 'wanted/cutoff':
        return _json(_withSearchTime(page('wanted_cutoff')));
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

      test(
        'the calendar carries the slot of each episode, as recorded',
        () async {
          final raw = server.list('calendar');

          final events = await ok(
            harness.calendar.events(DateTime.utc(2026), DateTime.utc(2100)),
          );

          expect(events, hasLength(raw.length));
          for (final event in events) {
            final record = raw.singleWhere(
              (record) => record['id'] == event.itemRef.remoteId,
            );
            final slot = event.slot!;
            expect(slot.hasFile, record['hasFile']);
            expect(slot.monitored, record['monitored']);
            expect(slot.runtime, Duration(minutes: record['runtime']! as int));
            expect(slot.daily, isTrue);
            expect(slot.markers, isEmpty);
            expect(
              event.status(DateTime.parse(record['airDateUtc']! as String)),
              CalendarStatus.unaired,
            );
            expect(
              event.status(
                DateTime.parse(record['airDateUtc']! as String)
                    .add(const Duration(minutes: 5)),
              ),
              CalendarStatus.onAir,
            );
          }
        },
      );

      test('the calendar is read for the files, and is a read', () async {
        await ok(
          harness.calendar.events(DateTime.utc(2026), DateTime.utc(2100)),
        );

        final request = server.requests.singleWhere(
          (request) => request.path == 'api/v3/calendar',
        );
        expect(request.query['includeSeries'], ['true']);
        expect(request.query['includeEpisodeFile'], ['true']);
        expect(request.query.containsKey('unmonitored'), isFalse);
        expect(server.writes, isEmpty);
      });

      test('the connection test reads the status', () async {
        final probe = await ok(SonarrModule().probe(harness.context));

        expect(probe.product, 'Sonarr');
        expect(probe.version, version);
        expect(probe.newerThanTested, version.startsWith('5'));
      });

      test(
        'the saved library steps through every series in title order',
        () async {
          await ok(harness.library.list());
          final saved = await ok(harness.library.cachedList());
          final ordered = [...saved!.value.cast<Series>()]
            ..sort((a, b) {
              final byTitle = a.sortTitle.compareTo(b.sortTitle);
              return byTitle != 0
                  ? byTitle
                  : a.ref.remoteId.compareTo(b.ref.remoteId);
            });

          expect(ordered, hasLength(server.list('series').length));
          for (var index = 0; index < ordered.length; index++) {
            final steps = seriesNeighbours(saved.value, ordered[index].ref);
            expect(
              steps.previous?.ref,
              index == 0 ? isNull : ordered[index - 1].ref,
            );
            expect(
              steps.next?.ref,
              index == ordered.length - 1 ? isNull : ordered[index + 1].ref,
            );
          }
        },
      );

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
          expect(
            item.episodeFileCount,
            (r['statistics']! as Map<String, Object?>)['episodeFileCount'],
          );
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

      test(
        'a queued entry is never flagged, a stalled one always is',
        () async {
          final queue = await ok(harness.queue.queue());

          for (final item in queue) {
            if (item.status == QueueStatus.queued) {
              expect(
                QueueEffect.of(item),
                isNot(QueueEffect.needsAttention),
                reason: '${item.id}',
              );
            }
            if (item.status == QueueStatus.warning &&
                item.trackedState == TrackedState.downloading) {
              expect(
                QueueEffect.of(item),
                QueueEffect.needsAttention,
                reason: '${item.id}',
              );
            }
          }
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

      test('the file of an episode is read from the episode list', () async {
        final episodes = (await ok(
          harness.library.children(seriesRef(_fileSeries)),
        )).cast<Episode>();

        expect(episodes.singleWhere((e) => e.hasFile).file?.size, 2097152);
      });

      test('the file of an episode says when it was imported', () async {
        final raw = server
            .list('episodefile_5')
            .singleWhere((file) => file['id'] != null);
        final episodes = (await ok(
          harness.library.children(seriesRef(_fileSeries)),
        )).cast<Episode>();

        expect(raw['dateAdded'], isA<String>());
        expect(
          episodes.singleWhere((e) => e.hasFile).file?.addedAt,
          DateTime.parse(raw['dateAdded']! as String),
        );
        expect(
          episodes.singleWhere((e) => e.hasFile).file!.addedAt!.isUtc,
          isTrue,
        );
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
        expect(reads('series/'), 1);
        expect(reads('episodefile'), old ? 1 : 0);

        await ok(harness.library.item(episodeRef(server.withFile)));
        expect(reads('series/'), old ? 2 : 1);
        expect(reads('episodefile'), old ? 2 : 0);
      });

      test('the file of an episode reads no series', () async {
        await ok(harness.library.files(episodeRef(server.withFile)));

        expect(reads('series/'), 0);
        expect(reads('episodefile'), version == '4.0.0.748' ? 1 : 0);
      });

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

      test('a search says what tells a series from another', () async {
        final found = await ok(harness.lookup.lookup('pioneer one'));

        for (final candidate in found) {
          expect(candidate.facts.seasonCount, isPositive);
          expect(candidate.facts.genres, isNotEmpty);
          expect(candidate.facts.status, isNot(SeriesStatus.unknown));
          expect(candidate.facts.infoUrl?.host, 'www.thetvdb.com');
        }
        expect(found.any((c) => c.facts.network != null), isTrue);
      });

      test('the add options of a series say what each choice does', () async {
        final options = await ok(harness.lookup.addOptions(MediaKind.series));

        expect(options.monitorNewItemsOptions, hasLength(2));
        expect(
          options.monitorOptions.every((o) => o.description != null),
          true,
        );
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

      test('the queue: the columns of the queue, as the server says', () async {
        final raw = server.pageRows('queue');

        final queue = await ok(harness.queue.queue());

        expect(queue.length, raw.length);
        for (final (item, record) in [
          for (var i = 0; i < raw.length; i++) (queue[i], raw[i]),
        ]) {
          final details = item.details!;
          expect(details.indexer, record['indexer']);
          expect(details.customFormatScore, record['customFormatScore']);
          expect(details.outputPath, record['outputPath']);
          expect(item.size, record['size']);
          expect(
            details.added,
            record['added'] == null
                ? isNull
                : DateTime.parse(record['added']! as String),
          );
          expect(
            details.estimatedCompletion,
            record['estimatedCompletionTime'] == null
                ? isNull
                : DateTime.parse(record['estimatedCompletionTime']! as String),
          );
          expect(details.languages, [
            for (final language in record['languages']! as List<Object?>)
              if ((language! as Map<String, Object?>)['name'] != 'Unknown')
                (language as Map<String, Object?>)['name'],
          ]);
        }
        expect(
          queue.any((item) => item.details?.estimatedCompletion != null),
          isTrue,
        );
      });

      test('the queue: sorted and filtered as the screen does', () async {
        final queue = await ok(harness.queue.queue());

        List<int> ids(QueueView view) => [
          for (final item in view.apply(queue, (item) => item)) item.id,
        ];

        for (final sort in QueueSort.values) {
          for (final ascending in [true, false]) {
            final once = ids(QueueView(sort: sort, ascending: ascending));
            expect(
              once,
              unorderedEquals([for (final item in queue) item.id]),
              reason: '$sort ascending $ascending',
            );
          }
        }
        expect(
          ids(
            const QueueView(
              filter: QueueFilter(protocols: {DownloadProtocol.usenet}),
            ),
          ),
          isEmpty,
        );
        expect(
          ids(
            const QueueView(
              filter: QueueFilter(protocols: {DownloadProtocol.torrent}),
            ),
          ),
          hasLength(queue.length),
        );
        expect(
          ids(
            const QueueView(
              filter: QueueFilter(statuses: {QueueStatusFilter.importPending}),
            ),
          ),
          [
            for (final item in queue)
              if (item.trackedState == TrackedState.importPending ||
                  item.trackedState == TrackedState.importBlocked)
                item.id,
          ],
        );
        expect(QueueAlerts.of(queue).count, greaterThan(0));
      });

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

      test('the blocklist carries the poster of its series, asked for no '
          'more than the page', () async {
        final raw = server.pageRows('blocklist');

        final blocked = await ok(harness.history.blocklist());

        expect(blocked.items, isNotEmpty);
        for (final (index, entry) in blocked.items.indexed) {
          final series = raw[index]['series']! as Map<String, Object?>;
          final recorded = (series['images']! as List)
              .cast<Map<String, Object?>>()
              .singleWhere((image) => image['coverType'] == 'poster');
          final poster = entry.images.singleWhere(
            (image) => image.type == MediaImageType.poster,
          );
          expect(poster.remoteUrl.toString(), recorded['remoteUrl']);
          expect(
            poster.instancePath,
            'api/v3/mediacover/${series['id']}/poster.jpg',
          );
        }
        expect(
          server.requests.where((r) => r.path == 'api/v3/blocklist'),
          hasLength(1),
        );
      });

      test(
        'the history, filtered: what the server recorded of each event',
        () async {
          final raw = server.pageRows('history_with_episodes');
          final controls = harness.history as HistoryControls;

          final page = await ok(
            controls.historyFiltered(
              HistoryFilter(
                series: {seriesRef(_fileSeries)},
                qualities: const {3, 7},
                languages: const {1},
              ),
            ),
          );

          final asked = server.requests.singleWhere(
            (r) => r.path == 'api/v3/history',
          );
          expect(asked.query['seriesIds'], ['$_fileSeries']);
          expect(asked.query['quality'], unorderedEquals(['3', '7']));
          expect(asked.query['languages'], ['1']);
          expect(asked.query, isNot(contains('eventType')));
          expect(page.items.map((event) => event.id), [
            for (final record in raw) record['id'],
          ]);
          for (final event in page.items) {
            final record = raw.singleWhere((r) => r['id'] == event.id);
            final quality = (record['quality']! as Map)['quality']! as Map;
            expect(event.quality?.id, quality['id']);
            expect(event.quality?.name, quality['name']);
            expect(event.languages, [
              for (final language in record['languages']! as List)
                if ((language as Map)['name'] != 'Unknown') language['name'],
            ]);
            expect(event.customFormatScore, record['customFormatScore']);
            expect(event.customFormats, [
              for (final format in record['customFormats']! as List)
                (format as Map)['name'],
            ]);
            expect(
              event.seriesTitle,
              (record['series']! as Map<String, Object?>)['title'],
            );
            expect(event.eventType, HistoryEventType.grabbed);
            expect(event.details, contains('releaseGroup'));
            expect(event.details, contains('downloadClientName'));
            expect(event.details, isNot(contains('downloadUrl')));
          }
        },
      );

      test('the history asks for one kind of event by its number', () async {
        final controls = harness.history as HistoryControls;

        await ok(
          controls.historyFiltered(
            const HistoryFilter(eventType: HistoryEventType.imported),
          ),
        );

        final asked = server.requests.singleWhere(
          (r) => r.path == 'api/v3/history',
        );
        expect(asked.query['eventType'], ['3']);
      });

      test('every kind of event the server recorded is a known kind', () async {
        const known = {
          'grabbed',
          'downloadFolderImported',
          'seriesFolderImported',
          'downloadFailed',
          'episodeFileDeleted',
          'episodeFileRenamed',
          'downloadIgnored',
        };
        final controls = harness.history as HistoryControls;
        final plain = await ok(controls.historyFiltered(const HistoryFilter()));
        final imported = await ok(
          controls.historyFiltered(
            const HistoryFilter(eventType: HistoryEventType.imported),
          ),
        );

        for (final (name, events) in [
          ('history_with_episodes', plain.items),
          ('history_imports', imported.items),
        ]) {
          final raw = server.pageRows(name);
          expect(
            [for (final record in raw) record['eventType']],
            everyElement(isIn(known)),
            reason: name,
          );
          expect(events, hasLength(raw.length), reason: name);
          expect(
            events.map((event) => event.eventType),
            isNot(contains(HistoryEventType.other)),
            reason: name,
          );
        }
      });

      test('the blocklist, filtered', () async {
        final controls = harness.history as HistoryControls;

        final page = await ok(
          controls.blocklistFiltered(
            BlocklistFilter(
              series: {seriesRef(_fileSeries)},
              protocols: const {DownloadProtocol.torrent},
            ),
          ),
        );

        final asked = server.requests.singleWhere(
          (r) => r.path == 'api/v3/blocklist',
        );
        expect(asked.query['seriesIds'], ['$_fileSeries']);
        expect(asked.query['protocols'], ['torrent']);
        final raw = server.pageRows('blocklist').single;
        final entry = page.items.single;
        expect(entry.protocol, DownloadProtocol.torrent);
        expect(entry.indexer, raw['indexer']);
        expect(
          entry.seriesTitle,
          (raw['series']! as Map<String, Object?>)['title'],
        );
      });

      test('the choices of the filters', () async {
        final controls = harness.history as HistoryControls;

        final choices = await ok(controls.choices());

        expect(choices.qualities, isNotEmpty);
        expect(
          choices.languages.map((language) => language.id),
          everyElement(isNonNegative),
        );
        expect(
          choices.series.map((series) => series.ref.remoteId),
          contains(_fileSeries),
        );
        expect(server.requests.map((r) => r.path).toSet(), {
          'api/v3/qualitydefinition',
          'api/v3/language',
          'api/v3/series',
        });
      });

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

      test('what is wanted, in the order asked for', () async {
        final wanted = harness.wanted as WantedControls;
        server.searchedAt = '2026-12-03T05:41:06Z';
        if (version == '5.0.0.3041') {
          expect(
            server.list('episode_5').map((e) => e['lastSearchTime']),
            contains(server.searchedAt),
          );
        }

        final missing = await ok(
          wanted.missingBy(
            const WantedQuery(
              sort: WantedSort.lastSearch,
              ascending: true,
              monitored: false,
            ),
          ),
        );

        final asked = server.requests.singleWhere(
          (r) => r.path == 'api/v3/wanted/missing',
        );
        expect(asked.query['sortKey'], ['episodes.lastSearchTime']);
        expect(asked.query['sortDirection'], ['ascending']);
        expect(asked.query['monitored'], ['false']);
        expect(missing.items, hasLength(3));
        expect(
          missing.items.cast<Episode>().map((e) => e.lastSearchTime),
          everyElement(DateTime.utc(2026, 12, 3, 5, 41, 6)),
        );
      });

      test('an episode never searched for has no last search', () async {
        final missing = await ok(harness.wanted.missing());

        expect(
          server.page('wanted_missing').toString(),
          isNot(contains('lastSearchTime')),
        );
        expect(
          missing.items.cast<Episode>().map((e) => e.lastSearchTime),
          everyElement(isNull),
        );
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

      test(
        'the releases carry peers, score, quality and the season pack',
        () async {
          final raw = server.list('releases');
          final releases = await ok(
            harness.releases.releases(episode(_searched)),
          );

          expect(releases.map((r) => r.seeders), raw.map((r) => r['seeders']));
          expect(
            releases.map((r) => r.leechers),
            raw.map((r) => r['leechers']),
          );
          expect(
            releases.map((r) => r.score),
            raw.map((r) => r['customFormatScore']),
          );
          expect(
            releases.map((r) => r.qualityWeight),
            raw.map((r) => r['qualityWeight']),
          );
          expect(
            releases.map((r) => r.fullSeason),
            raw.map((r) => r['fullSeason']),
          );
          expect(releases.where((r) => r.fullSeason), isNotEmpty);
          expect(releases.map((r) => r.protocol), everyElement(isNotNull));
        },
      );

      test('the flags are empty when the server sends none', () async {
        final raw = server.list('releases');
        final releases = await ok(
          harness.releases.releases(episode(_searched)),
        );

        expect(
          releases.map((r) => r.flags),
          everyElement(isEmpty),
          reason: 'the recorded releases carry no flag bit',
        );
        expect(
          raw.every((r) => r['indexerFlags'] == null || r['indexerFlags'] == 0),
          isTrue,
        );
        if (version == '4.0.0.748') {
          expect(raw.any((r) => r.containsKey('indexerFlags')), isFalse);
        } else {
          expect(raw.every((r) => r.containsKey('indexerFlags')), isTrue);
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
