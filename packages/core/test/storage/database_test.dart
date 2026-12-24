import 'dart:async';
import 'dart:io';

import 'package:core/src/background/notification_engine.dart';
import 'package:core/src/background/notification_event_type.dart';
import 'package:core/src/instances/auth_kind.dart';
import 'package:core/src/instances/instance_link_type.dart';
import 'package:core/src/logging/diagnostic_log.dart';
import 'package:core/src/models/item_state.dart';
import 'package:core/src/models/media_kind.dart';
import 'package:core/src/preferences/app_theme_mode.dart';
import 'package:core/src/preferences/preferences_repository.dart';
import 'package:core/src/seen/seen_repository.dart';
import 'package:core/src/seen/series_news.dart';
import 'package:core/src/storage/database.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'generated/schema.dart';

final _time = DateTime.utc(2026, 1, 2, 3, 4, 5, 6);

AppDatabase _inMemory() => AppDatabase(NativeDatabase.memory());

void main() {
  group('migrations', () {
    final verifier = SchemaVerifier(GeneratedHelper());

    final current = GeneratedHelper.versions.last;

    test('a new database has the newest exported schema', () async {
      final database = _inMemory();
      addTearDown(database.close);

      expect(database.schemaVersion, current);
      await verifier.migrateAndValidate(database, current);
    });

    test('every exported version opens as the current schema', () async {
      for (final version in GeneratedHelper.versions) {
        final database = AppDatabase(await verifier.startAt(version));
        await verifier.migrateAndValidate(database, current);
        await database.close();
      }
    });
  });

  group('the table of seen series', () {
    test('is added by the upgrade from version 3, keeping its rows', () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final schema = await verifier.schemaAt(3);
      schema.rawDatabase
        ..execute("INSERT INTO profiles (id, name) VALUES ('home', 'Home')")
        ..execute(
          'INSERT INTO instances (id, profile_id, name, service_type, url, '
          "auth_kind, created_at, updated_at) VALUES ('shows', 'home', "
          "'Shows', 'sonarr', 'http://nas.test/sonarr', 'apiKey', "
          "'2026-01-02T03:04:05.000Z', '2026-01-02T03:04:05.000Z')",
        )
        ..execute(
          'INSERT INTO cache_options (instance_id, options, fetched_at) '
          "VALUES ('shows', '[]', '2026-01-02T03:04:05.000Z')",
        );
      final database = AppDatabase(schema.newConnection());
      addTearDown(database.close);
      await verifier.migrateAndValidate(database, 7);

      final profiles = await database.select(database.profiles).get();
      final instances = await database.select(database.instances).get();
      expect(profiles.single.name, 'Home');
      expect(instances.single.id, 'shows');
      expect(instances.single.url, 'http://nas.test/sonarr');
      expect(await database.select(database.cacheOptions).get(), hasLength(1));
      expect(await database.select(database.seenSeries).get(), isEmpty);

      final scope = SeenRepository(database).scope('shows');
      await scope.mark(4, SeenMark(seenAt: _time, fileCount: 12));

      expect(await scope.read(4), SeenMark(seenAt: _time, fileCount: 12));
    });
  });

  group('the saved documents', () {
    test('are added by the upgrade from version 5, keeping the rows', () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final schema = await verifier.schemaAt(5);
      schema.rawDatabase.execute(
        'INSERT INTO app_preferences (id, true_black) VALUES (0, 1)',
      );
      final database = AppDatabase(schema.newConnection());
      addTearDown(database.close);
      await verifier.migrateAndValidate(database, 7);

      final row = await database.select(database.appPreferences).getSingle();
      expect(row.trueBlack, isTrue);
      expect(await database.select(database.cacheDocuments).get(), isEmpty);
    });
  });

  group('the display choices', () {
    test('are added by the upgrade from version 4, keeping the rows', () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final schema = await verifier.schemaAt(4);
      schema.rawDatabase.execute(
        'INSERT INTO app_preferences (id, true_black) VALUES (0, 1)',
      );
      final database = AppDatabase(schema.newConnection());
      addTearDown(database.close);
      await verifier.migrateAndValidate(database, 7);

      final row = await database.select(database.appPreferences).getSingle();
      expect(row.trueBlack, isTrue);
      expect(row.relativeDates, isTrue);
      expect(row.timeFormat, 'system');
      expect(row.firstWeekday, 'system');
    });
  });

  group('rows', () {
    late AppDatabase database;

    setUp(() => database = _inMemory());
    tearDown(() => database.close());

    Future<void> addProfile(String id) => database
        .into(database.profiles)
        .insert(ProfilesCompanion.insert(id: id, name: id));

    Future<void> addInstance(String id, {String profileId = 'home'}) => database
        .into(database.instances)
        .insert(
          InstancesCompanion.insert(
            id: id,
            profileId: profileId,
            name: id,
            serviceType: 'radarr',
            url: 'http://nas.test/radarr',
            authKind: AuthKind.apiKey,
            createdAt: _time,
            updatedAt: _time,
          ),
        );

    Future<void> addEverything() async {
      await addProfile('home');
      await addInstance('movies');
      await addInstance('subtitles');
      await database
          .into(database.instanceLinks)
          .insert(
            InstanceLinksCompanion.insert(
              instanceId: 'subtitles',
              type: InstanceLinkType.subtitlesFor,
              targetInstanceId: 'movies',
            ),
          );
      await database
          .into(database.appPreferences)
          .insert(
            AppPreferencesCompanion.insert(
              activeProfileId: const Value('home'),
            ),
          );
      await database
          .into(database.viewPreferences)
          .insert(
            ViewPreferencesCompanion.insert(
              profileId: 'home',
              library: 'movies',
              layout: 'grid',
              sort: 'title',
              filters: '{}',
            ),
          );
      await database
          .into(database.calendarViews)
          .insert(
            CalendarViewsCompanion.insert(profileId: 'home', view: 'week'),
          );
      await database
          .into(database.lastAddChoices)
          .insert(
            LastAddChoicesCompanion.insert(instanceId: 'movies', choices: '{}'),
          );
      await database
          .into(database.notificationSubscriptions)
          .insert(
            NotificationSubscriptionsCompanion.insert(
              instanceId: 'movies',
              eventType: 'imported',
            ),
          );
      await database
          .into(database.eventMarkers)
          .insert(
            EventMarkersCompanion.insert(
              instanceId: 'movies',
              eventType: 'imported',
            ),
          );
      await database
          .into(database.cacheEntries)
          .insert(
            CacheEntriesCompanion.insert(
              instanceId: 'movies',
              kind: MediaKind.movie,
              remoteId: 7,
              sortTitle: 'alpha',
              state: ItemState.missing,
              monitored: true,
              tagIds: [3, 5],
              rawJson: '{"id":7}',
              fetchedAt: _time,
            ),
          );
      await database
          .into(database.cacheFetches)
          .insert(
            CacheFetchesCompanion.insert(
              instanceId: 'movies',
              kind: MediaKind.movie,
              parentRemoteId: CacheFetches.noParent,
              fetchedAt: _time,
            ),
          );
      await database
          .into(database.seenSeries)
          .insert(
            SeenSeriesCompanion.insert(
              instanceId: 'movies',
              seriesId: 4,
              seenAt: _time,
              fileCount: 12,
            ),
          );
    }

    Future<int> count(TableInfo<Table, Object?> table) async =>
        (await database.select(table).get()).length;

    test('keep enum names, tag lists and UTC times', () async {
      await addEverything();

      final entry = await database.select(database.cacheEntries).getSingle();
      expect(entry.kind, MediaKind.movie);
      expect(entry.state, ItemState.missing);
      expect(entry.tagIds, [3, 5]);
      expect(entry.fetchedAt, _time);
      expect(entry.fetchedAt.isUtc, isTrue);
    });

    test('are deleted with their instance', () async {
      await addEverything();

      await (database.delete(
        database.instances,
      )..where((row) => row.id.equals('movies'))).go();

      expect(await count(database.instances), 1);
      expect(await count(database.instanceLinks), 0);
      expect(await count(database.lastAddChoices), 0);
      expect(await count(database.notificationSubscriptions), 0);
      expect(await count(database.eventMarkers), 0);
      expect(await count(database.cacheEntries), 0);
      expect(await count(database.cacheFetches), 0);
      expect(await count(database.seenSeries), 0);
    });

    test('are deleted with their profile', () async {
      await addEverything();

      await database.delete(database.profiles).go();

      expect(await count(database.instances), 0);
      expect(await count(database.viewPreferences), 0);
      expect(await count(database.calendarViews), 0);
      expect(await count(database.cacheEntries), 0);
      expect(await count(database.seenSeries), 0);
      final preferences = await database
          .select(database.appPreferences)
          .getSingle();
      expect(preferences.activeProfileId, isNull);
    });

    test('cannot belong to a profile that does not exist', () async {
      await expectLater(
        addInstance('movies', profileId: 'gone'),
        throwsA(anything),
      );
    });

    test('hold one set of preferences', () async {
      await database
          .into(database.appPreferences)
          .insert(AppPreferencesCompanion.insert());

      await expectLater(
        database
            .into(database.appPreferences)
            .insert(AppPreferencesCompanion.insert(id: const Value(1))),
        throwsA(anything),
      );
    });
  });

  group('with the connection of the background isolate', () {
    late File file;
    late AppDatabase front;
    late AppDatabase back;

    setUp(() async {
      final directory = await Directory.systemTemp.createTemp('database');
      addTearDown(() => directory.delete(recursive: true));
      file = File('${directory.path}/app.sqlite');
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      front = AppDatabase(NativeDatabase.createInBackground(file));
      await front.select(front.profiles).get();
      back = AppDatabase(NativeDatabase.createInBackground(file));
      await back.select(back.profiles).get();
      addTearDown(front.close);
      addTearDown(back.close);
    });

    Insertable<ProfileRow> profile(String id) =>
        ProfilesCompanion.insert(id: id, name: id);

    Future<List<String>> profiles() async => [
      for (final row in await front.select(front.profiles).get()) row.id,
    ];

    test(
      'a write outside a transaction waits for the other one to end',
      () async {
        final written = Completer<void>();
        final other = back.transaction(() async {
          await back.into(back.profiles).insert(profile('back'));
          written.complete();
          await Future<void>.delayed(const Duration(milliseconds: 500));
        });
        await written.future;

        await front.into(front.profiles).insert(profile('front'));
        await other;

        expect(await profiles(), unorderedEquals(['back', 'front']));
      },
    );

    group('while the database is locked', () {
      late Database holder;

      setUp(() {
        holder = sqlite3.open(file.path)..execute('BEGIN IMMEDIATE');
        addTearDown(holder.close);
      });

      Future<void> refused() => front.nextRefusal();

      void unlock() => holder.execute('ROLLBACK');

      Future<void> setTheme(AppThemeMode mode) =>
          PreferencesRepository(front).setThemeMode(mode);

      Future<AppThemeMode> theme() async =>
          (await PreferencesRepository(front).read()).themeMode;

      test('writes are done in the order asked for', () async {
        for (var round = 0; round < 5; round++) {
          if (round > 0) holder.execute('BEGIN IMMEDIATE');
          final first = setTheme(AppThemeMode.dark);
          await refused();
          unlock();
          final second = setTheme(AppThemeMode.light);
          await Future.wait([first, second]);

          expect(await theme(), AppThemeMode.light, reason: 'round $round');
        }
      });

      test('a transaction does not overtake a write', () async {
        final first = setTheme(AppThemeMode.dark);
        await refused();
        unlock();
        final second = front.transaction(() => setTheme(AppThemeMode.light));
        await Future.wait([first, second]);

        expect(await theme(), AppThemeMode.light);
      });

      test('a write does not overtake a transaction', () async {
        final first = front.transaction(() => setTheme(AppThemeMode.dark));
        await refused();
        unlock();
        final second = setTheme(AppThemeMode.light);
        await Future.wait([first, second]);

        expect(await theme(), AppThemeMode.light);
      });

      test('a batch outside a transaction waits too', () async {
        final batch = front.batch(
          (batch) => batch.insert(front.profiles, profile('batched')),
        );
        await refused();
        unlock();
        await batch;

        expect(await profiles(), ['batched']);
      });

      test('what is asked behind a refused write waits no longer', () async {
        final waited = Stopwatch()..start();
        final first = expectLater(
          setTheme(AppThemeMode.dark),
          throwsA(anything),
        );
        final read = profiles();
        final second = expectLater(
          setTheme(AppThemeMode.light),
          throwsA(anything),
        );
        final transaction = expectLater(
          front.transaction(() => setTheme(AppThemeMode.light)),
          throwsA(anything),
        );

        await Future.wait([first, second, transaction]);

        expect(await read, isEmpty);
        expect(waited.elapsed, lessThan(const Duration(seconds: 9)));
      });

      test('what waits is still done when the database is closed', () async {
        final first = setTheme(AppThemeMode.dark);
        final second = setTheme(AppThemeMode.light);
        await refused();
        final closed = front.close();
        unlock();
        await Future.wait([first, second, closed]);

        expect(
          (await PreferencesRepository(back).read()).themeMode,
          AppThemeMode.light,
        );
      });
    });

    test('a database opens while the other one writes its changes', () async {
      final holder = sqlite3.open(file.path)..execute('BEGIN EXCLUSIVE');
      addTearDown(holder.close);
      final opening = AppDatabase(
        NativeDatabase.createInBackground(file, setup: prepareConnection),
      );
      addTearDown(opening.close);

      final read = opening.select(opening.profiles).get();
      Timer(const Duration(milliseconds: 500), () => holder.execute('COMMIT'));

      expect(await read, isEmpty);
    });
  });

  group('the trouble notifications', () {
    const troubleKinds = ['downloadProblem', 'healthIssue', 'failedRequest'];
    const contentKinds = ['imported', 'pendingRequest', 'ownRequestUpdate'];

    Future<(SchemaVerifier, InitializedSchema)> upgradable() async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final schema = await verifier.schemaAt(6);
      schema.rawDatabase.execute(
        "INSERT INTO profiles (id, name) VALUES ('home', 'Home')",
      );
      for (final id in ['shows', 'films']) {
        schema.rawDatabase.execute(
          'INSERT INTO instances (id, profile_id, name, service_type, url, '
          "auth_kind, created_at, updated_at) VALUES ('$id', 'home', "
          "'$id', 'sonarr', 'http://nas.test/$id', 'apiKey', "
          "'2026-01-02T03:04:05.000Z', '2026-01-02T03:04:05.000Z')",
        );
        for (final kind in [...troubleKinds, ...contentKinds]) {
          schema.rawDatabase.execute(
            'INSERT INTO notification_subscriptions (instance_id, '
            "event_type, enabled) VALUES ('$id', '$kind', 1)",
          );
        }
      }
      return (verifier, schema);
    }

    Future<Map<String, bool>> stored(AppDatabase database, String id) async => {
      for (final row in await (database.select(
        database.notificationSubscriptions,
      )..where((row) => row.instanceId.equals(id))).get())
        row.eventType: row.enabled,
    };

    test('are switched off by the upgrade from version 6, once', () async {
      final (verifier, schema) = await upgradable();
      final database = AppDatabase(schema.newConnection());
      addTearDown(database.close);
      await verifier.migrateAndValidate(database, 7);

      for (final id in ['shows', 'films']) {
        final kinds = await stored(database, id);
        expect(kinds.keys, unorderedEquals([...troubleKinds, ...contentKinds]));
        for (final kind in troubleKinds) {
          expect(kinds[kind], isFalse, reason: kind);
        }
        for (final kind in contentKinds) {
          expect(kinds[kind], isTrue, reason: kind);
        }
      }
    });

    test('are not switched off again by the next start', () async {
      final (_, schema) = await upgradable();
      final directory = Directory.systemTemp.createTempSync('trouble');
      addTearDown(() => directory.deleteSync(recursive: true));
      final file = File('${directory.path}/app.db');
      schema.rawDatabase.execute("VACUUM INTO '${file.path}'");

      final first = AppDatabase(NativeDatabase(file));
      expect((await stored(first, 'shows'))['healthIssue'], isFalse);
      await (first.update(first.notificationSubscriptions)..where(
            (row) =>
                row.instanceId.equals('shows') &
                row.eventType.equals('healthIssue'),
          ))
          .write(
            const NotificationSubscriptionsCompanion(enabled: Value(true)),
          );
      await first.close();

      final second = AppDatabase(NativeDatabase(file));
      addTearDown(second.close);
      expect((await stored(second, 'shows'))['healthIssue'], isTrue);
      expect((await stored(second, 'shows'))['downloadProblem'], isFalse);
    });

    test('are off for a new subscription row', () async {
      final database = _inMemory();
      addTearDown(database.close);
      await database.customStatement(
        "INSERT INTO profiles (id, name) VALUES ('home', 'Home')",
      );
      await database.customStatement(
        'INSERT INTO instances (id, profile_id, name, service_type, url, '
        "auth_kind, created_at, updated_at) VALUES ('shows', 'home', "
        "'Shows', 'sonarr', 'http://nas.test/shows', 'apiKey', "
        "'2026-01-02T03:04:05.000Z', '2026-01-02T03:04:05.000Z')",
      );
      await database
          .into(database.notificationSubscriptions)
          .insert(
            NotificationSubscriptionsCompanion.insert(
              instanceId: 'shows',
              eventType: 'healthIssue',
            ),
          );

      expect(await stored(database, 'shows'), {'healthIssue': false});
    });

    test('are not read by the engine after the upgrade', () async {
      final (verifier, schema) = await upgradable();
      final database = AppDatabase(schema.newConnection());
      addTearDown(database.close);
      await verifier.migrateAndValidate(database, 7);

      final engine = NotificationEngine(
        database: database,
        log: DiagnosticLog(),
      );

      expect(await engine.subscribed('shows'), {
        NotificationEventType.imported,
        NotificationEventType.pendingRequest,
        NotificationEventType.ownRequestUpdate,
      });
      final watched = await engine.watchSubscriptions().first;
      expect(
        watched['films'],
        isNot(
          anyOf(
            contains(NotificationEventType.downloadProblem),
            contains(NotificationEventType.healthIssue),
            contains(NotificationEventType.failedRequest),
          ),
        ),
      );
    });
  });
}
