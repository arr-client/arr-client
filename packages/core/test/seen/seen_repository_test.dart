import 'package:core/core.dart';
import 'package:core/src/storage/database.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

final _time = DateTime.utc(2026, 12, 5, 8);

void main() {
  late AppDatabase database;
  late SeenRepository repository;

  Future<void> addInstance(String id, {String profile = 'home'}) async {
    await database
        .into(database.profiles)
        .insert(
          ProfilesCompanion.insert(id: profile, name: profile),
          mode: InsertMode.insertOrIgnore,
        );
    await database
        .into(database.instances)
        .insert(
          InstancesCompanion.insert(
            id: id,
            profileId: profile,
            name: id,
            serviceType: 'sonarr',
            url: 'http://nas.test/$id',
            authKind: AuthKind.apiKey,
            createdAt: _time,
            updatedAt: _time,
          ),
        );
  }

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    repository = SeenRepository(database);
    await addInstance('shows');
    await addInstance('anime');
  });

  tearDown(() => database.close());

  test('a series nobody opened has no mark', () async {
    expect(await repository.scope('shows').read(1), isNull);
  });

  test('keeps the time and the file count of a mark', () async {
    final scope = repository.scope('shows');

    await scope.mark(1, SeenMark(seenAt: _time, fileCount: 7));

    final read = await scope.read(1);
    expect(read, SeenMark(seenAt: _time, fileCount: 7));
    expect(read!.seenAt.isUtc, isTrue);
  });

  test('marking again replaces the mark', () async {
    final scope = repository.scope('shows');
    await scope.mark(1, SeenMark(seenAt: _time, fileCount: 7));

    await scope.mark(
      1,
      SeenMark(seenAt: _time.add(const Duration(days: 1)), fileCount: 9),
    );

    expect(
      await scope.read(1),
      SeenMark(seenAt: _time.add(const Duration(days: 1)), fileCount: 9),
    );
    expect(await database.select(database.seenSeries).get(), hasLength(1));
  });

  test('each instance keeps its own marks for the same series id', () async {
    await repository
        .scope('shows')
        .mark(1, SeenMark(seenAt: _time, fileCount: 7));

    expect(await repository.scope('anime').read(1), isNull);
  });

  test('a mark goes with its instance', () async {
    await repository
        .scope('shows')
        .mark(1, SeenMark(seenAt: _time, fileCount: 7));

    await (database.delete(
      database.instances,
    )..where((row) => row.id.equals('shows'))).go();

    expect(await database.select(database.seenSeries).get(), isEmpty);
  });

  test('watching tells every mark by instance, and each change', () async {
    final seen = <SeenMarks>[];
    final watch = repository.watch().listen(seen.add);
    addTearDown(watch.cancel);
    await pumpEventQueue();

    await repository
        .scope('shows')
        .mark(1, SeenMark(seenAt: _time, fileCount: 7));
    await repository
        .scope('anime')
        .mark(2, SeenMark(seenAt: _time, fileCount: 3));
    await pumpEventQueue();

    expect(seen.first, isEmpty);
    expect(seen.last, {
      'shows': {1: SeenMark(seenAt: _time, fileCount: 7)},
      'anime': {2: SeenMark(seenAt: _time, fileCount: 3)},
    });
  });
}
