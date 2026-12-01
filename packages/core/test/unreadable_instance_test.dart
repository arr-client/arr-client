/// One instance row that cannot be read must not take the others with it: the
/// app reads them all as it starts, and the user goes on editing the others.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'artwork/support.dart' show temporaryDirectory;
import 'registry/support.dart';

void main() {
  late AppDatabase database;
  late MemorySecrets secrets;
  late DiagnosticLog log;
  late PreferencesRepository preferences;
  late ProfileRepository profiles;
  late String profile;

  final modules = [
    FakeModule('radarr'),
    FakeModule('bazarr', category: ModuleCategory.subtitles),
  ];

  Future<void> open(QueryExecutor executor) async {
    final opened = database = AppDatabase(executor);
    addTearDown(opened.close);
    secrets = MemorySecrets();
    log = DiagnosticLog();
    preferences = PreferencesRepository(database);
    profiles = ProfileRepository(
      database: database,
      secrets: secrets,
      log: log,
      preferences: preferences,
      modules: modules,
    );
    await profiles.ensureDefaultProfile();
    profile = (await profiles.profiles()).single.id;
  }

  setUp(() => open(NativeDatabase.memory()));

  SetupBackup backup() => SetupBackup(
    database: database,
    profiles: profiles,
    preferences: preferences,
    secrets: secrets,
    log: log,
    modules: modules,
  );

  /// A file of what is saved now.
  Future<SetupFile> exported() async {
    final bytes = await backup().export();
    final file = await backup().read(
      (bytes as Ok<Uint8List, BackupProblem>).value,
    );
    return (file as Ok<SetupFile, BackupProblem>).value;
  }

  Future<void> import(SetupFile file) async {
    final preview = await backup().preview(file);
    final applied = await backup().apply(
      (preview as Ok<ImportPreview, BackupProblem>).value,
    );
    expect(applied, isA<Ok<void, BackupProblem>>());
  }

  InstanceDraft draft(
    String name, {
    String serviceType = 'radarr',
    bool enabled = true,
    List<InstanceLink> links = const [],
  }) => InstanceDraft(
    name: name,
    serviceType: serviceType,
    url: Uri.parse('http://server.invalid/$name'),
    authKind: AuthKind.apiKey,
    enabled: enabled,
    links: links,
  );

  Future<String> add(
    String name, {
    String serviceType = 'radarr',
    List<InstanceLink> links = const [],
  }) async {
    final added = await profiles.addInstance(
      profile,
      draft(name, serviceType: serviceType, links: links),
      credential: const Credential(apiKey: 'zq-key-0123456789'),
    );
    return (added as Ok<Instance, RuleViolation>).value.id;
  }

  InstanceLink linkTo(String id) =>
      InstanceLink(type: InstanceLinkType.subtitlesFor, instanceId: id);

  Future<List<String>> linksOf(String id) async => [
    for (final link in (await profiles.instance(id))!.links) link.instanceId,
  ];

  Future<List<String>> storedIds() async => [
    for (final row
        in await database
            .customSelect('SELECT id FROM instances ORDER BY id')
            .get())
      row.read<String>('id'),
  ];

  for (final (what, damage) in [
    ('date', "UPDATE instances SET created_at = 'yesterday' WHERE id = ?"),
    (
      'kind of authentication',
      "UPDATE instances SET auth_kind = 'x' WHERE id = ?",
    ),
    ('address', "UPDATE instances SET url = 'http://[' WHERE id = ?"),
    (
      'kind of link',
      'INSERT INTO instance_links (instance_id, type, target_instance_id) '
          "SELECT id, 'x', id FROM instances WHERE id = ?",
    ),
  ]) {
    group('an instance with an unreadable $what', () {
      late String first;
      late String bad;
      late String last;

      setUp(() async {
        first = await add('first');
        bad = await add('bad');
        last = await add('last');
        await database.customStatement(damage, [bad]);
      });

      Future<List<String>> readableIds([String? of]) async => [
        for (final one in await profiles.instances(of ?? profile)) one.id,
      ];

      test('is left out, not lost', () async {
        for (var read = 0; read < 2; read++) {
          expect(await readableIds(), [first, last]);
        }

        expect(await storedIds(), unorderedEquals([first, bad, last]));
        expect(secrets.values, contains('cred/$bad'));
        // Said once, and without what the row holds.
        expect(log.entries.single.message, contains(bad));
        expect(log.export(), isNot(contains('server.invalid')));
      });

      test('is listed by id and name', () async {
        final saved = await profiles.savedInstances(profile);

        expect(saved.instances.map((one) => one.id), [first, last]);
        expect(saved.unreadable, [
          (id: bad, name: 'bad', serviceType: 'radarr'),
        ]);
      });

      test('does not keep another from being added, its name taken', () async {
        expect(
          await profiles.addInstance(profile, draft('Bad')),
          isA<Err<Instance, RuleViolation>>().having(
            (result) => result.error,
            'error',
            RuleViolation.nameTaken,
          ),
        );

        final added = await add('new');

        expect(await readableIds(), [first, last, added]);
        expect(await storedIds(), hasLength(4));
      });

      test('does not keep another from being edited or moved', () async {
        for (final edit in [
          draft('renamed'),
          draft('renamed', enabled: false),
        ]) {
          expect(
            await profiles.updateInstance(first, edit),
            isA<Ok<Instance, RuleViolation>>(),
          );
        }
        await profiles.reorderInstances(profile, [last, first]);

        expect(await readableIds(), [last, first]);
        expect((await profiles.instance(first))!.enabled, isFalse);
        expect(await storedIds(), hasLength(3));
      });

      test('does not keep a library view from being read', () async {
        await preferences.saveView(
          profile,
          MediaKind.movie,
          LibraryView(instanceScope: first),
        );

        final view = await preferences.view(profile, MediaKind.movie);

        expect(view.instanceScope, first);
      });

      test('is left out of a copy of its profile, and stays', () async {
        final copied = await profiles.copyProfile(profile, name: 'Copy');
        final copy = (copied as Ok<Profile, RuleViolation>).value.id;

        final saved = await profiles.savedInstances(copy);
        expect(saved.instances.map((one) => one.name), ['first', 'last']);
        expect(saved.unreadable, isEmpty);
        // The originals and their copies, each with its credential.
        expect(await storedIds(), hasLength(5));
        expect(secrets.values, hasLength(5));
        expect(await readableIds(), [first, last]);
      });

      test('is deleted with its profile, its credential too', () async {
        final other = await profiles.createProfile('Other');
        expect(other, isA<Ok<Profile, RuleViolation>>());

        expect(
          await profiles.deleteProfile(profile),
          isA<Ok<void, RuleViolation>>(),
        );

        expect(await storedIds(), isEmpty);
        expect(secrets.values, isEmpty);
      });

      test('can be removed, with its credential and nothing else', () async {
        await profiles.deleteInstance(bad);

        expect(await storedIds(), unorderedEquals([first, last]));
        expect(secrets.values.keys, {'cred/$first', 'cred/$last'});
        expect((await profiles.savedInstances(profile)).unreadable, isEmpty);
      });

      test('does not stop the watch for something to check', () async {
        await database.customStatement(
          'INSERT INTO notification_subscriptions '
          '(instance_id, event_type, enabled) '
          "VALUES (?, 'imported', 1)",
          [bad],
        );
        final engine = NotificationEngine(database: database, log: log);

        expect(await engine.watchAnyToCheck().first, isTrue);
      });
    });
  }

  // Every column but the two that say which row it is and whose. The first
  // test below fails when the table has one that is not here.
  const columns = [
    'name',
    'service_type',
    'url',
    'auth_kind',
    'auth_failed',
    'cert_pin',
    'custom_ca',
    'enabled',
    'sort_order',
    'detected_version',
    'last_probe',
    'unsupported_version',
    'created_at',
    'updated_at',
  ];

  /// Bytes that are no text.
  const noText = "CAST(x'4180' AS TEXT)";

  Future<void> spoil(String id, String column, String value) async {
    // A damaged file need not keep to what the table allows.
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    await database.customStatement(
      'UPDATE instances SET $column = $value WHERE id = ?',
      [id],
    );
  }

  test('every column of an instance is damaged below', () {
    expect([
      for (final column in database.instances.$columns) column.$name,
    ], unorderedEquals(['id', 'profile_id', ...columns]));
  });

  for (final column in columns) {
    test('$column that is no text hides only its own instance', () async {
      final good = await add('good');
      final bad = await add('bad');
      await spoil(bad, column, noText);

      final saved = await profiles.savedInstances(profile);

      expect(saved.instances.map((one) => one.id), [good]);
      expect(saved.unreadable.map((one) => one.id), [bad]);
      expect(saved.unreadable.single.name, column == 'name' ? 'A�' : 'bad');
      expect(
        await profiles.copyProfile(profile, name: 'Copy'),
        isA<Ok<Profile, RuleViolation>>(),
      );
      expect(
        await backup().export(),
        isA<Err<Uint8List, BackupProblem>>().having(
          (result) => result.error,
          'error',
          BackupProblem.unreadableRecord,
        ),
      );
    });

    // Also a value of the wrong type, which reading the whole row would not
    // survive: what is done beside it must not read it.
    for (final value in [noText, "'x'", "x'01'"]) {
      group('with $column set to $value', () {
        late String good;
        late String bad;
        late SetupFile file;

        setUp(() async {
          good = await add('good');
          // Imports back what was there before the damaged one.
          file = await exported();
          bad = await add('bad');
          await database.customStatement(
            'INSERT INTO notification_subscriptions '
            '(instance_id, event_type, enabled) '
            "VALUES (?, 'imported', 1), (?, 'imported', 1)",
            [good, bad],
          );
          await preferences.saveView(
            profile,
            MediaKind.movie,
            LibraryView(instanceScope: good),
          );
          await spoil(bad, column, value);
        });

        test('what is done beside it works, and it can be removed', () async {
          expect(
            (await profiles.instances(profile)).map((one) => one.id),
            contains(good),
          );
          final view = await preferences.view(profile, MediaKind.movie);
          expect(view.instanceScope, good);
          final engine = NotificationEngine(database: database, log: log);
          expect(await engine.watchAnyToCheck().first, isTrue);

          await import(file);
          final added = await add('new');
          expect(
            await profiles.updateInstance(good, draft('renamed')),
            isA<Ok<Instance, RuleViolation>>(),
          );
          await profiles.deleteInstance(bad);

          expect(await storedIds(), unorderedEquals([good, added]));
          expect(secrets.values, isNot(contains('cred/$bad')));
        });

        test('the others can be moved', () async {
          await profiles.reorderInstances(profile, [bad, good]);

          expect(await storedIds(), hasLength(2));
        });

        test('its profile can be deleted', () async {
          await profiles.createProfile('Other');

          expect(
            await profiles.deleteProfile(profile),
            isA<Ok<void, RuleViolation>>(),
          );

          expect(await storedIds(), isEmpty);
          expect(secrets.values, isEmpty);
        });
      });
    }
  }

  // As the app opens it, where what is thrown while a row is fetched arrives
  // wrapped.
  test('a database in another isolate tells the same', () async {
    final directory = temporaryDirectory();
    await open(
      NativeDatabase.createInBackground(File('${directory.path}/db.sqlite')),
    );
    final good = await add('good');
    final file = await exported();
    final bad = await add('bad');
    final all = await exported();
    await spoil(bad, 'name', noText);

    final saved = await profiles.savedInstances(profile);

    expect(saved.instances.map((one) => one.id), [good]);
    expect(saved.unreadable, [(id: bad, name: 'A�', serviceType: 'radarr')]);
    expect(
      await backup().export(),
      isA<Err<Uint8List, BackupProblem>>().having(
        (result) => result.error,
        'error',
        BackupProblem.unreadableRecord,
      ),
    );
    // One that would replace it cannot be compared with it; another can.
    expect(
      await backup().preview(all),
      isA<Err<ImportPreview, BackupProblem>>().having(
        (result) => result.error,
        'error',
        BackupProblem.unreadableRecord,
      ),
    );
    await import(file);
    await profiles.deleteInstance(bad);
    expect(await storedIds(), [good]);
  });

  for (final value in [noText, "'x'", "x'01'"]) {
    test('an edit keeps a link to one of service type $value', () async {
      final bad = await add('bad');
      final subtitles = await add(
        'subs',
        serviceType: 'bazarr',
        links: [linkTo(bad)],
      );
      await spoil(bad, 'service_type', value);

      final result = await profiles.updateInstance(
        subtitles,
        draft('renamed', serviceType: 'bazarr', links: [linkTo(bad)]),
      );

      expect(result, isA<Ok<Instance, RuleViolation>>());
      expect(await linksOf(subtitles), [bad]);
    });
  }

  test('a copy leaves out the links to what is left out', () async {
    await add('good');
    final bad = await add('bad');
    final subtitles = await add(
      'subs',
      serviceType: 'bazarr',
      links: [linkTo(bad)],
    );
    await database.customStatement(
      "UPDATE instances SET url = 'http://[' WHERE id = ?",
      [bad],
    );

    final copied = await profiles.copyProfile(profile, name: 'Copy');
    final copy = (copied as Ok<Profile, RuleViolation>).value.id;

    final saved = await profiles.instances(copy);
    expect(saved.map((one) => one.name), ['good', 'subs']);
    expect(saved.last.links, isEmpty);
    expect(await linksOf(subtitles), [bad]);
  });

  test('an edit keeps a link to what cannot be read', () async {
    final bad = await add('bad');
    final subtitles = await add(
      'subs',
      serviceType: 'bazarr',
      links: [linkTo(bad)],
    );
    await database.customStatement(
      "UPDATE instances SET url = 'http://[' WHERE id = ?",
      [bad],
    );

    final result = await profiles.updateInstance(
      subtitles,
      draft('renamed', serviceType: 'bazarr', links: [linkTo(bad)]),
    );

    expect(result, isA<Ok<Instance, RuleViolation>>());
    expect(await linksOf(subtitles), [bad]);
  });

  test('an unreadable probe is as if there were none', () async {
    final id = await add('first');
    await database.customStatement(
      "UPDATE instances SET last_probe = '{' WHERE id = ?",
      [id],
    );

    final found = await profiles.instances(profile);

    expect(found.single.lastProbe, isNull);
  });
}
