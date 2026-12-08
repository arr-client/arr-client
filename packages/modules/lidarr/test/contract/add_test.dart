import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/l10n/generated/lidarr_localizations.dart';

import 'support.dart';

AddChoices _choices({
  int rootFolderId = 1,
  String monitor = 'all',
  bool searchNow = false,
  Set<int> tags = const {1},
}) => AddChoices(
  rootFolderId: rootFolderId,
  qualityProfileId: 4,
  metadataProfileId: 2,
  monitorOptionId: monitor,
  searchNow: searchNow,
  tagIds: tags,
);

AddCandidate _candidate(MediaKind kind, Map<String, Object?> source) =>
    AddCandidate(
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

Map<String, Object?> _newArtist() => records('artist_lookup_new').single;

Map<String, Object?> _newAlbum() => records('album_lookup_new').single;

Harness _withoutIt() {
  final album = _newAlbum();
  final artist = album['artist']! as Map<String, Object?>;
  return Harness()
    ..server.artists.removeWhere(
      (held) => held['foreignArtistId'] == artist['foreignArtistId'],
    )
    ..server.albums.removeWhere(
      (held) => held['foreignAlbumId'] == album['foreignAlbumId'],
    );
}

Map<String, Object?> _posted(Harness harness) =>
    sentBody(harness.server.writes.single)! as Map<String, Object?>;

void main() {
  group('an artist', () {
    test('is posted as found, with the choices', () async {
      final harness = Harness();
      final source = _newArtist();

      final added = await ok(
        harness.lookup.add(
          _candidate(MediaKind.artist, source),
          _choices(monitor: 'future', searchNow: true),
        ),
      );

      expect(added, artistRef(FakeLidarr.addedId));
      final write = harness.server.writes.single;
      expect(write.method, HttpMethod.post);
      expect(write.path, 'api/v1/artist');
      expect(write.query, isEmpty);
      final body = _posted(harness);
      expect(body['foreignArtistId'], source['foreignArtistId']);
      expect(body['artistName'], source['artistName']);
      expect(body['images'], source['images']);
      expect(body['rootFolderPath'], records('rootfolder').single['path']);
      expect(body['qualityProfileId'], 4);
      expect(body['metadataProfileId'], 2);
      expect(body['tags'], [1]);
      expect(body['monitored'], isTrue);
      expect(body['addOptions'], {
        'monitor': 'future',
        'searchForMissingAlbums': true,
      });
    });

    test('added with None is posted with None', () async {
      final harness = Harness();
      final source = _newArtist();

      await ok(
        harness.lookup.add(
          _candidate(MediaKind.artist, source),
          _choices(monitor: 'none'),
        ),
      );

      expect(_posted(harness)['addOptions'], {
        'monitor': 'none',
        'searchForMissingAlbums': false,
      });
      expect(_posted(harness)['monitorNewItems'], source['monitorNewItems']);
    });

    test('is posted with what it does with new albums', () async {
      for (final wire in ['all', 'none', 'new']) {
        final harness = Harness();

        await ok(
          harness.lookup.add(
            _candidate(MediaKind.artist, _newArtist()),
            AddChoices(
              rootFolderId: 1,
              qualityProfileId: 4,
              metadataProfileId: 2,
              monitorOptionId: 'all',
              monitorNewItemsId: wire,
              searchNow: false,
            ),
          ),
        );

        expect(_posted(harness)['monitorNewItems'], wire, reason: wire);
      }
    });

    test('offers all, none and new for the new albums', () async {
      final options = await ok(Harness().lookup.addOptions(MediaKind.artist));

      expect(
        [for (final option in options.monitorNewItemsOptions) option.id],
        ['all', 'none', 'new'],
      );
    });

    test('keeps the server\'s own choice when none is made', () async {
      final harness = Harness();
      final source = _newArtist();

      await ok(
        harness.lookup.add(_candidate(MediaKind.artist, source), _choices()),
      );

      expect(_posted(harness)['monitorNewItems'], source['monitorNewItems']);
    });

    test('does not change the candidate', () async {
      final source = _newArtist();
      final before = jsonEncode(source);

      await ok(
        Harness().lookup.add(_candidate(MediaKind.artist, source), _choices()),
      );

      expect(jsonEncode(source), before);
    });

    test('from another instance is first looked up here', () async {
      final harness = Harness();
      final source = _newArtist();
      final id = source['foreignArtistId']! as String;

      await ok(
        harness.lookup.add(
          AddCandidate(
            kind: MediaKind.artist,
            title: 'New',
            externalIds: ExternalIds(musicBrainzId: id),
            sourceByInstance: const {
              'i2': {'foreignArtistId': 'theirs', 'id': 9},
            },
          ),
          _choices(),
        ),
      );

      expect(harness.asked, contains(line(HttpMethod.get, 'artist/lookup')));
      expect(_posted(harness)['foreignArtistId'], id);
    });

    test('that the server has is a conflict, with nothing sent', () async {
      final harness = Harness();

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(
              MediaKind.artist,
              records('artist_lookup_existing').single,
            ),
            _choices(),
          ),
        ),
        isA<Conflict>(),
      );
      expect(harness.server.writes, isEmpty);
    });

    test('refused as already added is a conflict', () async {
      final harness = Harness();
      final source = _newArtist();
      harness.server.artists.add({...source, 'id': 7});

      expect(
        await failureOf(
          harness.lookup.add(_candidate(MediaKind.artist, source), _choices()),
        ),
        isA<Conflict>(),
      );
      expect(harness.server.writes, hasLength(1));
    });

    for (final fixture in ['artist_add_bad_root', 'artist_add_bad_profile']) {
      test('keeps the server\'s refusal, as $fixture', () async {
        final harness = Harness()
          ..server.writeAnswer = FakeLidarr.body(
            jsonEncode(records(fixture)),
            status: 400,
            write: true,
          );

        expect(
          await failureOf(
            harness.lookup.add(
              _candidate(MediaKind.artist, _newArtist()),
              _choices(),
            ),
          ),
          isA<Validation>().having((failure) => failure.messages, 'messages', [
            for (final refusal in records(fixture)) refusal['errorMessage'],
          ]),
        );
      });
    }

    test('without its root folder is refused, with nothing sent', () async {
      final harness = Harness();

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.artist, _newArtist()),
            _choices(rootFolderId: 99),
          ),
        ),
        isA<Validation>(),
      );
      expect(harness.server.writes, isEmpty);
    });
  });

  group('an album', () {
    test('of a new artist makes the artist with the choices', () async {
      final harness = _withoutIt();
      final source = _newAlbum();
      final artist = source['artist']! as Map<String, Object?>;

      final added = await ok(
        harness.lookup.add(
          _candidate(MediaKind.album, source),
          _choices(monitor: 'latest', searchNow: true),
        ),
      );

      expect(added, albumRef(FakeLidarr.addedId));
      final write = harness.server.writes.single;
      expect(write.method, HttpMethod.post);
      expect(write.path, 'api/v1/album');
      final body = _posted(harness);
      expect(body['foreignAlbumId'], source['foreignAlbumId']);
      expect(body['releases'], source['releases']);
      expect(body['monitored'], isTrue);
      expect(body['addOptions'], {'searchForNewAlbum': false});
      final sent = body['artist']! as Map<String, Object?>;
      expect(sent['foreignArtistId'], artist['foreignArtistId']);
      expect(sent['rootFolderPath'], records('rootfolder').single['path']);
      expect(sent['qualityProfileId'], 4);
      expect(sent['metadataProfileId'], 2);
      expect(sent['tags'], [1]);
      expect(sent['monitored'], isTrue);
      expect(sent['monitorNewItems'], artist['monitorNewItems']);
      expect(sent['addOptions'], {
        'monitor': 'future',
        'searchForMissingAlbums': true,
        'albumsToMonitor': [source['foreignAlbumId']],
      });
    });

    test(
      'of a new artist is posted with what it does with new albums',
      () async {
        for (final wire in ['all', 'none', 'new']) {
          final harness = _withoutIt();
          final source = _newAlbum();

          await ok(
            harness.lookup.add(
              _candidate(MediaKind.album, source),
              AddChoices(
                rootFolderId: 1,
                qualityProfileId: 4,
                metadataProfileId: 2,
                monitorOptionId: 'none',
                monitorNewItemsId: wire,
                searchNow: false,
              ),
            ),
          );

          final sent = _posted(harness)['artist']! as Map<String, Object?>;
          expect(sent['monitorNewItems'], wire, reason: wire);
          expect(sent['monitored'], isTrue, reason: wire);
          expect(sent['addOptions'], {
            'monitor': 'future',
            'searchForMissingAlbums': false,
            'albumsToMonitor': [source['foreignAlbumId']],
          }, reason: wire);
        }
      },
    );

    test('of a new artist is not searched when not asked', () async {
      final harness = _withoutIt();
      final source = _newAlbum();

      await ok(
        harness.lookup.add(_candidate(MediaKind.album, source), _choices()),
      );

      final body = _posted(harness);
      expect(body['addOptions'], {'searchForNewAlbum': false});
      final sent = body['artist']! as Map<String, Object?>;
      expect((sent['addOptions']! as Map)['searchForMissingAlbums'], isFalse);
      expect(harness.asked, isNot(contains(line(HttpMethod.get, 'command'))));
    });

    test('of a new artist asks whether the artist is there by now', () async {
      final harness = _withoutIt();
      final source = _newAlbum();
      final artist = source['artist']! as Map<String, Object?>;

      await ok(
        harness.lookup.add(
          _candidate(MediaKind.album, source),
          _choices(searchNow: true),
        ),
      );

      final read = harness.server.requests.singleWhere(
        (request) => request.path == 'api/v1/artist',
      );
      expect(read.query, {
        'mbId': [artist['foreignArtistId']],
      });
      expect(harness.server.writes, hasLength(1));
    });

    test('of an artist added since the search is searched once', () async {
      final harness = _withoutIt();
      final source = _newAlbum();
      final artist = source['artist']! as Map<String, Object?>;
      final held = {
        ...records('artist').first,
        'foreignArtistId': artist['foreignArtistId'],
      };
      harness.server.artists.add(held);

      await ok(
        harness.lookup.add(
          _candidate(MediaKind.album, source),
          _choices(searchNow: true),
        ),
      );

      final writes = harness.server.writes.toList();
      expect(
        [for (final write in writes) write.path],
        ['api/v1/album', 'api/v1/command'],
      );
      final body = sentBody(writes.first)! as Map<String, Object?>;
      expect(body['artist'], held);
      expect(body['addOptions'], {'searchForNewAlbum': false});
      expect(sentBody(writes.last), {
        'name': 'AlbumSearch',
        'albumIds': [FakeLidarr.addedId],
      });
    });

    for (final field in ['foreignAlbumId', 'foreignArtistId']) {
      test('without $field is not added with a search', () async {
        final harness = _withoutIt();
        final source = _newAlbum();
        final named = _candidate(MediaKind.album, source);
        if (field == 'foreignAlbumId') {
          source.remove(field);
        } else {
          (source['artist']! as Map<String, Object?>).remove(field);
        }

        expect(
          await failureOf(harness.lookup.add(named, _choices(searchNow: true))),
          isA<MalformedResponse>(),
        );
        expect(harness.server.writes, isEmpty);
      });
    }

    test('is not added when the artist cannot be read', () async {
      final harness = _withoutIt()
        ..server.overrides['artist'] = FakeLidarr.body('', status: 500);

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.album, _newAlbum()),
            _choices(searchNow: true),
          ),
        ),
        isA<ServerError>(),
      );
      expect(harness.server.writes, isEmpty);
    });

    for (final monitor in ['all', 'missing', 'first', 'none']) {
      test('of a new artist ignores a Monitor option of $monitor', () async {
        final harness = _withoutIt();
        final source = _newAlbum();
        final artist = source['artist']! as Map<String, Object?>;

        await ok(
          harness.lookup.add(
            _candidate(MediaKind.album, source),
            _choices(monitor: monitor),
          ),
        );

        final sent = _posted(harness)['artist']! as Map<String, Object?>;
        expect((sent['addOptions']! as Map)['monitor'], 'future');
        expect(sent['monitorNewItems'], artist['monitorNewItems']);
      });
    }

    test('that cannot be named names no album to monitor', () async {
      final harness = _withoutIt();
      final source = _newAlbum()..remove('foreignAlbumId');
      final artist = source['artist']! as Map<String, Object?>;

      await ok(
        harness.lookup.add(
          _candidate(MediaKind.album, source),
          _choices(monitor: 'none'),
        ),
      );

      final sent = _posted(harness)['artist']! as Map<String, Object?>;
      expect(sent['addOptions'], {
        'monitor': 'future',
        'searchForMissingAlbums': false,
      });
      expect(sent['monitorNewItems'], artist['monitorNewItems']);
    });

    test('of an artist the server has leaves the artist as it is', () async {
      final harness = _withoutIt();
      final source = _newAlbum();
      final artist = {
        ...source['artist']! as Map<String, Object?>,
        'id': 2,
        'qualityProfileId': 1,
        'metadataProfileId': 1,
        'path': '/redacted/held',
      };
      source['artist'] = artist;

      await ok(
        harness.lookup.add(_candidate(MediaKind.album, source), _choices()),
      );

      expect(_posted(harness)['artist'], artist);
      expect(_posted(harness)['addOptions'], {'searchForNewAlbum': false});
      expect(harness.server.writes, hasLength(1));
    });

    Map<String, Object?> ofHeldArtist() {
      final source = _newAlbum();
      source['artist'] = {
        ...source['artist']! as Map<String, Object?>,
        'id': 2,
      };
      return source;
    }

    for (final version in ['2.0.7.3849', recordedVersion]) {
      List<Map<String, Object?>> recorded(String name) => (jsonDecode(
        File('test/fixtures/$version/$name.json').readAsStringSync(),
      ) as List<Object?>).cast<Map<String, Object?>>();

      group('of an artist as Lidarr $version reports it while scanning', () {
        Map<String, Object?> scanned(Map<String, Object?> source) => {
          ...recorded('artist_scanning').single,
          'foreignArtistId':
              (source['artist']! as Map<String, Object?>)['foreignArtistId'],
        };

        Map<String, Object?> running() =>
            recorded('command_artist_scanning').single;

        Harness scanning(
          Map<String, Object?> source, {
          List<Map<String, Object?>>? commands,
        }) => _withoutIt()
          ..server.artists.add(scanned(source))
          ..server.commandList = commands ?? [running()];

        for (final searchNow in [false, true]) {
          for (final held in [false, true]) {
            test('sends nothing, search $searchNow, held $held', () async {
              final source = held ? ofHeldArtist() : _newAlbum();
              final harness = scanning(source);

              expect(
                await failureOf(
                  harness.lookup.add(
                    _candidate(MediaKind.album, source),
                    _choices(searchNow: searchNow),
                  ),
                ),
                isA<NotReady>(),
              );
              expect(harness.server.writes, isEmpty);
            });
          }
        }

        testWidgets('says why, naming the artist', (tester) async {
          final source = _newAlbum();
          final failure = await failureOf(
            scanning(source).lookup
                .add(_candidate(MediaKind.album, source), _choices()),
          );
          late String said;

          await tester.pumpWidget(
            Localizations(
              locale: const Locale('en'),
              delegates: const [
                LidarrLocalizations.delegate,
                DefaultWidgetsLocalizations.delegate,
              ],
              child: Builder(
                builder: (context) {
                  said = (failure as NotReady).reason(context);
                  return const SizedBox();
                },
              ),
            ),
          );

          final name = recorded('artist_scanning').single['artistName'];
          expect(said, startsWith('Lidarr is still scanning $name.'));
          expect(said, contains('may stop monitoring'));
          expect(said, contains('nothing was sent'));
        });

        test('is refused while it is refreshed with others', () async {
          final source = _newAlbum();
          final command = recorded('command_bulk_refresh').single;
          final ids =
              (command['body']! as Map<String, Object?>)['artistIds']!
                  as List<Object?>;
          final harness = scanning(source, commands: [command]);
          harness.server.artists.last['id'] = ids.last;

          expect(
            await failureOf(
              harness.lookup.add(
                _candidate(MediaKind.album, source),
                _choices(),
              ),
            ),
            isA<NotReady>(),
          );
          expect(harness.server.writes, isEmpty);
        });

        for (final (cause, change) in <(String, Map<String, Object?>)>[
          ('its scan is queued', {'status': 'queued'}),
          ('its folder is scanned', {'name': 'RescanFolders'}),
          (
            'every artist is refreshed',
            {
              'body': {'artistIds': <int>[]},
            },
          ),
          ('every folder is scanned', {'name': 'RescanFolders', 'body': {}}),
        ]) {
          test('is refused when $cause', () async {
            final source = _newAlbum();
            final harness = scanning(
              source,
              commands: [
                {...running(), ...change},
              ],
            );

            expect(
              await failureOf(
                harness.lookup.add(
                  _candidate(MediaKind.album, source),
                  _choices(),
                ),
              ),
              isA<NotReady>(),
            );
            expect(harness.server.writes, isEmpty);
          });
        }

        for (final (cause, change) in <(String, Map<String, Object?>?)>[
          ('no command runs', null),
          ('the scan has completed', {'status': 'completed'}),
          ('the scan failed', {'status': 'failed'}),
          ('another command runs', {'name': 'MissingAlbumSearch'}),
          (
            'another artist is scanned',
            {
              'body': {
                'artistIds': [999],
              },
            },
          ),
        ]) {
          test('is added when $cause', () async {
            final source = _newAlbum();
            final harness = scanning(
              source,
              commands: [
                if (change != null) {...running(), ...change},
              ],
            );

            await ok(
              harness.lookup.add(
                _candidate(MediaKind.album, source),
                _choices(),
              ),
            );

            expect(_posted(harness)['artist'], scanned(source));
          });
        }

        test('is added once the scan has taken its options', () async {
          final source = _newAlbum();
          final harness = scanning(source);
          harness.server.artists.last.remove('addOptions');

          await ok(
            harness.lookup.add(_candidate(MediaKind.album, source), _choices()),
          );

          expect(harness.server.writes, hasLength(1));
          expect(
            harness.asked,
            isNot(contains(line(HttpMethod.get, 'command'))),
          );
        });

        test('sends nothing when the commands cannot be read', () async {
          final source = _newAlbum();
          final harness = scanning(source)
            ..server.overrides['command'] = FakeLidarr.body('', status: 500);

          expect(
            await failureOf(
              harness.lookup.add(
                _candidate(MediaKind.album, source),
                _choices(),
              ),
            ),
            isA<ServerError>(),
          );
          expect(harness.server.writes, isEmpty);
        });
      });
    }

    test('of an artist the server has is not added unread', () async {
      final harness = _withoutIt()
        ..server.overrides['artist'] = FakeLidarr.body('', status: 500);

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.album, ofHeldArtist()),
            _choices(),
          ),
        ),
        isA<ServerError>(),
      );
      expect(harness.server.writes, isEmpty);
    });

    test('of an artist the server has is searched by command', () async {
      final harness = _withoutIt();
      final source = ofHeldArtist();

      final added = await ok(
        (harness.lookup as SearchAfterAdd).addThenSearch(
          _candidate(MediaKind.album, source),
          _choices(searchNow: true),
        ),
      );

      expect(added.item, albumRef(FakeLidarr.addedId));
      expect(added.searchFailure, isNull);
      final writes = harness.server.writes.toList();
      expect(
        [for (final write in writes) write.path],
        ['api/v1/album', 'api/v1/command'],
      );
      final body = sentBody(writes.first)! as Map<String, Object?>;
      expect(body['artist'], source['artist']);
      expect(body['addOptions'], {'searchForNewAlbum': false});
      expect(sentBody(writes.last), {
        'name': 'AlbumSearch',
        'albumIds': [FakeLidarr.addedId],
      });
      expect(harness.asked, isNot(contains(line(HttpMethod.get, 'command'))));
    });

    for (final MapEntry(key: cause, value: (answer, expected))
        in writeFailures.entries) {
      test('stays added when the search meets $cause', () async {
        final harness = _withoutIt()..server.commandAnswer = answer;

        final added = await ok(
          (harness.lookup as SearchAfterAdd).addThenSearch(
            _candidate(MediaKind.album, ofHeldArtist()),
            _choices(searchNow: true),
          ),
        );

        expect(added.item, albumRef(FakeLidarr.addedId));
        expect(added.searchFailure.runtimeType, expected);
        expect(harness.server.writes, hasLength(2));
      });
    }

    Harness lostAnswer() => _withoutIt()
      ..server.writeAnswer = const Err(HttpError(OutcomeUnknown()))
      ..server.commandAnswer = FakeLidarr.body(
        jsonEncode(record('manage_command_search_album')),
        status: 201,
      );

    Map<String, Object?> listed(Map<String, Object?> source) => {
      ...records('album_artist_1').first,
      'id': 77,
      'foreignAlbumId': source['foreignAlbumId'],
    };

    test('whose answer was lost is searched once when it is there', () async {
      final harness = lostAnswer();
      final source = ofHeldArtist();
      harness.server.albums.add(listed(source));

      final added = await ok(
        (harness.lookup as SearchAfterAdd).addThenSearch(
          _candidate(MediaKind.album, source),
          _choices(searchNow: true),
        ),
      );

      expect(added.item, albumRef(77));
      expect(added.searchFailure, isNull);
      final read = harness.server.requests.singleWhere(
        (request) =>
            request.method == HttpMethod.get && request.path == 'api/v1/album',
      );
      expect(read.query, {
        'foreignAlbumId': [source['foreignAlbumId']],
      });
      final writes = harness.server.writes.toList();
      expect(
        [for (final write in writes) write.path],
        ['api/v1/album', 'api/v1/command'],
      );
      expect(sentBody(writes.last), {
        'name': 'AlbumSearch',
        'albumIds': [77],
      });
    });

    for (final (cause, answer) in [
      ('it is not there', null),
      ('it cannot be read', FakeLidarr.body('', status: 500)),
    ]) {
      test(
        'whose answer was lost says no search was sent when $cause',
        () async {
          final harness = lostAnswer();
          if (answer != null) harness.server.overrides['album'] = answer;

          final failure = await failureOf(
            harness.lookup.add(
              _candidate(MediaKind.album, ofHeldArtist()),
              _choices(searchNow: true),
            ),
          );

          expect(
            failure,
            isA<OutcomeUnknown>().having(
              (f) => f.searchNotSent,
              'unsent',
              true,
            ),
          );
          expect(harness.server.writes, hasLength(1));
        },
      );
    }

    for (final (cause, held, searchNow) in [
      ('no search was asked', true, false),
      ('the scan of a new artist searches', false, true),
    ]) {
      test('whose answer was lost sends nothing more when $cause', () async {
        final harness = lostAnswer();
        final source = held ? ofHeldArtist() : _newAlbum();
        harness.server.albums.add(listed(source));

        final failure = await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.album, source),
            _choices(searchNow: searchNow),
          ),
        );

        expect(
          failure,
          isA<OutcomeUnknown>().having((f) => f.searchNotSent, 'unsent', false),
        );
        expect(harness.server.writes, hasLength(1));
      });
    }

    test('that is refused starts no search', () async {
      final harness = Harness();

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.album, ofHeldArtist()),
            _choices(searchNow: true),
          ),
        ),
        isA<Conflict>(),
      );
      expect(harness.server.writes, hasLength(1));
    });

    test('that the server has is a conflict, with nothing sent', () async {
      final harness = Harness();

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.album, {..._newAlbum(), 'id': 4}),
            _choices(),
          ),
        ),
        isA<Conflict>(),
      );
      expect(harness.server.writes, isEmpty);
    });

    test('refused as already added is a conflict', () async {
      final harness = Harness();

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.album, _newAlbum()),
            _choices(),
          ),
        ),
        isA<Conflict>(),
      );
      expect(harness.server.writes, hasLength(1));
    });
  });

  group('failures', () {
    for (final MapEntry(key: cause, value: (answer, expected))
        in writeFailures.entries) {
      test('$cause is reported and the add is sent once', () async {
        final harness = Harness()..server.writeAnswer = answer;

        final failure = await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.artist, _newArtist()),
            _choices(),
          ),
        );

        expect(failure.runtimeType, expected);
        expect(harness.server.writes, hasLength(1));
      });
    }

    test('an accepted add that names nothing has an unknown outcome', () async {
      final harness = Harness()
        ..server.writeAnswer = FakeLidarr.body('{', status: 201);

      expect(
        await failureOf(
          harness.lookup.add(
            _candidate(MediaKind.artist, _newArtist()),
            _choices(),
          ),
        ),
        isA<OutcomeUnknown>(),
      );
    });

    test('nothing else can be added', () async {
      final harness = Harness();

      await expectProgrammingError(
        () => harness.lookup.add(
          _candidate(MediaKind.movie, _newArtist()),
          _choices(),
        ),
      );

      expect(harness.server.requests, isEmpty);
    });
  });
}
