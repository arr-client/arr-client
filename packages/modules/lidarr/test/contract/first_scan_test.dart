import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/adapters/album_editor.dart';
import 'package:lidarr/src/api/lidarr_api.dart';
import 'package:lidarr/src/l10n/generated/lidarr_localizations.dart';

import 'support.dart';

typedef _Change = ServiceResult<void> Function(Harness harness);

LibraryBulk _bulk(Harness harness) => harness.library as LibraryBulk;

WantedControls _wanted(Harness harness) => harness.wanted as WantedControls;

final _two = [artistRef(1), artistRef(2)];

final _changes = <(String, _Change, String)>[
  (
    'the artist switch',
    (h) => h.library.setMonitored(artist(), false),
    'put artist/1',
  ),
  (
    'the album switch',
    (h) => h.library.setMonitored(album(), true),
    'put album/monitor',
  ),
  (
    'monitoring wanted albums',
    (h) => _wanted(h).setMonitored([albumRef(1), albumRef(2)], false),
    'put album/monitor',
  ),
  (
    'a monitor option',
    (h) => h.library.applyMonitorOption(artistRef(1), 'all'),
    'post albumstudio',
  ),
  (
    'a monitor option for a selection',
    (h) => _bulk(h).bulkMonitoring(_two, 'none'),
    'post albumstudio',
  ),
  (
    'editing whether the artist is monitored',
    (h) => h.library.edit(artistRef(1), const ItemEdit(monitored: false)),
    'put artist/1',
  ),
  (
    'editing what the artist does with new albums',
    (h) => h.library.edit(
      artistRef(1),
      const ItemEdit(monitorNewItems: MonitorNewItems.none),
    ),
    'put artist/1',
  ),
  (
    'editing whether the album is monitored',
    (h) => h.library.edit(albumRef(1), const ItemEdit(monitored: true)),
    'put album/1',
  ),
  (
    'editing whether a selection is monitored',
    (h) => h.library.bulkEdit(_two, const BulkEdit(monitored: true)),
    'put artist/editor',
  ),
  (
    'editing what a selection does with new albums',
    (h) => h.library.bulkEdit(
      _two,
      const BulkEdit(monitorNewItems: MonitorNewItems.all),
    ),
    'put artist/editor',
  ),
  (
    'editing the quality profile of the artist',
    (h) => h.library.edit(artistRef(1), const ItemEdit(qualityProfileId: 2)),
    'put artist/1',
  ),
  (
    'editing the metadata profile of the artist',
    (h) => h.library.edit(artistRef(1), const ItemEdit(metadataProfileId: 2)),
    'put artist/1',
  ),
  (
    'editing the tags of the artist',
    (h) => h.library.edit(artistRef(1), const ItemEdit(tagIds: {1})),
    'put artist/1',
  ),
  (
    'removing every tag of the artist',
    (h) => h.library.edit(artistRef(1), const ItemEdit(tagIds: {})),
    'put artist/1',
  ),
  (
    'editing the quality profile of a selection',
    (h) => h.library.bulkEdit(_two, const BulkEdit(qualityProfileId: 2)),
    'put artist/editor',
  ),
  (
    'adding a tag to a selection',
    (h) => h.library.bulkEdit(_two, const BulkEdit(tagIds: {1})),
    'put artist/editor',
  ),
  (
    'removing a tag from a selection',
    (h) => h.library.bulkEdit(
      _two,
      const BulkEdit(tagIds: {1}, tagChange: TagChange.remove),
    ),
    'put artist/editor',
  ),
  (
    'clearing the tags of a selection',
    (h) => h.library.bulkEdit(
      _two,
      const BulkEdit(tagIds: {}, tagChange: TagChange.replace),
    ),
    'put artist/editor',
  ),
  (
    'choosing an edition',
    (h) => LidarrAlbumEditor(LidarrApi(h.context)).setEdition(
      albumRef(1),
      editionId: 2,
      currentId: 1,
      switchesEditions: false,
    ),
    'put album/1',
  ),
];

List<String> _written(Harness harness) => [
  for (final request in harness.server.writes)
    '${request.method.name} ${request.path.substring('api/v1/'.length)}',
];

void main() {
  for (final version in ['2.0.7.3849', recordedVersion]) {
    List<Map<String, Object?>> recorded(String name) => (jsonDecode(
      File('test/fixtures/$version/$name.json').readAsStringSync(),
    ) as List<Object?>).cast<Map<String, Object?>>();

    Map<String, Object?> running([List<int> ids = const [1]]) {
      final command = recorded('command_artist_scanning').single;
      return {
        ...command,
        'body': {...command['body']! as Map<String, Object?>, 'artistIds': ids},
      };
    }

    Harness scanning({List<Map<String, Object?>>? commands}) {
      final harness = Harness()..server.commandList = commands ?? [running()];
      byId(harness.server.artists, 1)['addOptions'] = recorded(
        'artist_scanning',
      ).single['addOptions'];
      return harness;
    }

    group('while Lidarr $version does the first scan of an artist', () {
      for (final (name, change, write) in _changes) {
        test('$name sends nothing', () async {
          final harness = scanning();

          expect(await failureOf(change(harness)), isA<NotReady>());
          expect(harness.server.writes, isEmpty);
        });

        test('$name is sent when no scan runs', () async {
          final harness = scanning(commands: []);

          await ok(change(harness));

          expect(_written(harness), [write]);
        });

        test(
          '$name sends nothing while the settled artist refreshes',
          () async {
            final harness = scanning();
            byId(harness.server.artists, 1).remove('addOptions');

            expect(await failureOf(change(harness)), isA<NotReady>());

            expect(harness.server.writes, isEmpty);
          },
        );

        test('$name is sent once the refresh has ended', () async {
          final harness = scanning(commands: []);
          byId(harness.server.artists, 1).remove('addOptions');

          await ok(change(harness));

          expect(_written(harness), [write]);
        });

        test('$name is done when only its folder is scanned', () async {
          final harness = scanning(
            commands: [
              {...running(), 'name': 'RescanFolders'},
            ],
          );
          byId(harness.server.artists, 1).remove('addOptions');

          await ok(change(harness));

          expect(_written(harness), [write]);
        });

        test('$name sends nothing if the commands cannot be read', () async {
          for (final status in [404, 500]) {
            final harness = scanning();
            await ok(harness.library.list());
            harness.server.overrides['command'] = FakeLidarr.body(
              '',
              status: status,
            );

            expect(await failureOf(change(harness)), isA<ServerError>());
            expect(harness.server.writes, isEmpty);
            expect(await harness.cache.entry(MediaKind.artist, 1), isNotNull);
          }
        });
      }

      for (final (cause, commands) in <(String, List<Map<String, Object?>>)>[
        (
          'its scan is queued',
          [
            {...running(), 'status': 'queued'},
          ],
        ),
        (
          'its folder is scanned',
          [
            {...running(), 'name': 'RescanFolders'},
          ],
        ),
        ('every artist is refreshed', [running([])]),
        (
          'it is refreshed with others',
          [
            {
              ...recorded('command_bulk_refresh').single,
              'body': {
                'artistIds': [999, 1],
              },
            },
          ],
        ),
      ]) {
        test('nothing is sent when $cause', () async {
          final harness = scanning(commands: commands);

          expect(
            await failureOf(harness.library.setMonitored(album(), true)),
            isA<NotReady>(),
          );
          expect(harness.server.writes, isEmpty);
        });
      }

      test('another artist is changed as usual', () async {
        final harness = scanning();

        await ok(harness.library.setMonitored(artist(2), false));

        expect(harness.asked, [
          line(HttpMethod.get, 'command'),
          line(HttpMethod.get, 'artist/2'),
          line(HttpMethod.put, 'artist/2'),
        ]);
      });

      testWidgets('says the refresh may undo the change, naming the artist', (
        tester,
      ) async {
        final harness = scanning();
        byId(harness.server.artists, 1).remove('addOptions');
        final failure = await failureOf(
          harness.library.edit(
            artistRef(1),
            const ItemEdit(qualityProfileId: 2),
          ),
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

        final name = byId(records('artist'), 1)['artistName'];
        expect(said, startsWith('Lidarr is refreshing $name (running).'));
        expect(said, contains('can be undone'));
        expect(said, contains('nothing was sent'));
      });

      testWidgets('says why, naming the artist', (tester) async {
        final failure = await failureOf(
          scanning().library.setMonitored(album(), true),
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

        final name = byId(records('artist'), 1)['artistName'];
        expect(said, startsWith('Lidarr is still scanning $name.'));
        expect(said, contains('may undo'));
        expect(said, contains('nothing was sent'));
      });
    });
  }

  Harness refreshingAll() =>
      Harness()..server.commandList = records('library_command_running');

  test('an edit with nothing to send asks about no scan', () async {
    for (final change in <_Change>[
      (h) => h.library.edit(artistRef(1), const ItemEdit()),
      (h) => h.library.edit(
        artistRef(1),
        const ItemEdit(monitorNewItems: MonitorNewItems.unknown),
      ),
      (h) => h.library.edit(albumRef(1), const ItemEdit(qualityProfileId: 2)),
      (h) => h.library.bulkEdit(_two, const BulkEdit()),
      (h) => h.library.bulkEdit(_two, const BulkEdit(tagIds: {})),
      (h) => h.library.bulkEdit(
        _two,
        const BulkEdit(monitorNewItems: MonitorNewItems.unknown),
      ),
      (h) => h.library.bulkEdit([], const BulkEdit(monitored: true)),
    ]) {
      final harness = refreshingAll();

      await ok(change(harness));

      expect(harness.asked, isEmpty);
    }
  });

  test('without a scan only the commands are read first', () async {
    final harness = Harness()..server.commandList = [];

    await ok(harness.library.setMonitored(album(), true));

    expect(harness.asked, [
      line(HttpMethod.get, 'command'),
      line(HttpMethod.put, 'album/monitor'),
    ]);
  });

  test('a refresh of all artists refuses the change', () async {
    final harness = refreshingAll();

    expect(
      await failureOf(_wanted(harness).setMonitored([albumRef(1)], true)),
      isA<NotReady>(),
    );

    expect(harness.asked, [
      line(HttpMethod.get, 'command'),
      line(HttpMethod.get, 'album'),
      line(HttpMethod.get, 'artist/1'),
    ]);
    expect(harness.server.requests[1].query, {
      'albumIds': ['1'],
    });
  });

  test('the artists of a large selection are read in parts', () async {
    final harness = refreshingAll();

    await failureOf(
      _wanted(harness)
          .setMonitored([for (var id = 1; id <= 250; id++) albumRef(id)], true),
    );

    expect(
      [
        for (final request in harness.server.requests)
          if (request.path == 'api/v1/album') request.query['albumIds']!.length,
      ],
      [100, 100, 50],
    );
    expect(harness.server.writes, isEmpty);
  });

  testWidgets('a selection is refused whole and says how many', (tester) async {
    final harness = Harness()
      ..server.commandList = [
        {
          ...records('library_command_running').first,
          'body': {
            'artistIds': [1, 2],
          },
          'status': 'queued',
        },
      ];
    final failure = await failureOf(
      harness.library.bulkEdit(_two, const BulkEdit(qualityProfileId: 2)),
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

    expect(
      said,
      startsWith('Lidarr is refreshing 2 of the selected artists (queued).'),
    );
    expect(said, contains('for any of them'));
    expect(harness.server.writes, isEmpty);
  });

  for (final (what, path, change) in <(String, String, _Change)>[
    ('albums', 'album', (h) => h.library.setMonitored(album(), true)),
    ('artist', 'artist/1', (h) => h.library.setMonitored(album(), true)),
    ('artists', 'artist', (h) => _bulk(h).bulkMonitoring(_two, 'all')),
  ]) {
    test('nothing is sent if the $what cannot be read', () async {
      final harness = refreshingAll()
        ..server.overrides[path] = FakeLidarr.body('', status: 500);

      expect(await failureOf(change(harness)), isA<ServerError>());
      expect(harness.server.writes, isEmpty);
    });
  }

  test('an album without an artist is not trusted', () async {
    final harness = refreshingAll()
      ..server.overrides['album'] = FakeLidarr.body('[{"id":1}]');

    expect(
      await failureOf(harness.library.setMonitored(album(), true)),
      isA<MalformedResponse>(),
    );
    expect(harness.server.writes, isEmpty);
  });

  test('an artist that is gone during a refresh is forgotten', () async {
    final harness = refreshingAll();
    await ok(harness.library.list());
    harness.server.overrides['artist/1'] = FakeLidarr.body('', status: 404);

    expect(
      await failureOf(harness.library.applyMonitorOption(artistRef(1), 'all')),
      isA<NotFound>(),
    );
    expect(harness.server.writes, isEmpty);
    expect(await harness.cache.entry(MediaKind.artist, 1), isNull);
  });
}
