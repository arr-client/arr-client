/// One instance row that cannot be read must not take the others with it: the
/// app reads them all as it starts, and the user goes on editing the others.
library;

import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'registry/support.dart';

void main() {
  late AppDatabase database;
  late MemorySecrets secrets;
  late DiagnosticLog log;
  late PreferencesRepository preferences;
  late ProfileRepository profiles;
  late String profile;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    secrets = MemorySecrets();
    log = DiagnosticLog();
    preferences = PreferencesRepository(database);
    profiles = ProfileRepository(
      database: database,
      secrets: secrets,
      log: log,
      preferences: preferences,
      modules: [
        FakeModule('radarr'),
        FakeModule('bazarr', category: ModuleCategory.subtitles),
      ],
    );
    await profiles.ensureDefaultProfile();
    profile = (await profiles.profiles()).single.id;
  });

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
