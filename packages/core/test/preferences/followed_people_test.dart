import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:core/src/storage/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

FollowedPerson _person(int id, {String? photo}) =>
    FollowedPerson(id: id, name: 'Person $id', photo: photo);

void main() {
  group('the list', () {
    test('puts the newest first', () {
      final list = followedWith(followedWith(const [], _person(1)), _person(2));

      expect([for (final person in list) person.id], [2, 1]);
    });

    test('keeps one entry for an id, newest first', () {
      final list = followedWith(
        followedWith(followedWith(const [], _person(1)), _person(2)),
        _person(1, photo: '/new.jpg'),
      );

      expect([for (final person in list) person.id], [1, 2]);
      expect(list.first.photo, '/new.jpg');
    });

    test('holds at most fifty and drops the oldest', () {
      var list = <FollowedPerson>[];
      for (var id = 1; id <= 55; id++) {
        list = followedWith(list, _person(id));
      }

      expect(list, hasLength(followedPeopleLimit));
      expect(followedPeopleLimit, 50);
      expect(list.first.id, 55);
      expect(list.last.id, 6);
    });

    test('reads at most twelve for the rail', () {
      expect(followedPeopleRailLimit, 12);
    });

    test('removes one entry by id', () {
      final list = followedWith(followedWith(const [], _person(1)), _person(2));

      final left = followedWithout(list, 1);

      expect(left.single.id, 2);
      expect(isFollowed(left, 1), isFalse);
      expect(isFollowed(left, 2), isTrue);
    });

    test('reads the photo back as the picture it was', () {
      expect(
        _person(1, photo: '/imageproxy/h632/a.jpg').image?.instancePath,
        '/imageproxy/h632/a.jpg',
      );
      expect(
        _person(
          1,
          photo: 'https://image.tmdb.org/t/p/h632/a.jpg',
        ).image?.remoteUrl,
        Uri.parse('https://image.tmdb.org/t/p/h632/a.jpg'),
      );
      expect(_person(1).image, isNull);
    });

    test('keeps the id, the name and the photo path and nothing else', () {
      expect(_person(4, photo: '/p.jpg').toJson(), {
        'id': 4,
        'name': 'Person 4',
        'photo': '/p.jpg',
      });
      expect(_person(4).toJson(), {'id': 4, 'name': 'Person 4'});
    });
  });

  group('kept on the device', () {
    late AppDatabase database;
    late PreferencesRepository repository;

    setUp(() {
      database = AppDatabase(NativeDatabase.memory());
      repository = PreferencesRepository(database);
    });
    tearDown(() => database.close());

    Future<void> addProfile(String id) => database
        .into(database.profiles)
        .insert(ProfilesCompanion.insert(id: id, name: id));

    Future<void> storeRaw(String profile, String filters) => database
        .into(database.viewPreferences)
        .insert(
          ViewPreferencesCompanion.insert(
            profileId: profile,
            library: 'followed-people',
            layout: 'grid',
            sort: '{}',
            filters: filters,
          ),
        );

    test(
      'is still there after the database is closed and opened again',
      () async {
        final directory = await Directory.systemTemp.createTemp('followed');
        addTearDown(() => directory.delete(recursive: true));
        final file = File('${directory.path}/db.sqlite');
        final first = AppDatabase(NativeDatabase(file));
        await first
            .into(first.profiles)
            .insert(ProfilesCompanion.insert(id: 'home', name: 'home'));
        await PreferencesRepository(first)
            .followedPeopleScope('home')
            .add(_person(7, photo: '/kept.jpg'));
        await first.close();

        final second = AppDatabase(NativeDatabase(file));
        addTearDown(second.close);
        final read = await PreferencesRepository(second).followedPeople('home');

        expect(read.single.id, 7);
        expect(read.single.photo, '/kept.jpg');
      },
    );

    test('is empty until one is followed', () async {
      await addProfile('home');

      expect(await repository.followedPeople('home'), isEmpty);
    });

    test('is kept apart for each profile', () async {
      await addProfile('home');
      await addProfile('work');
      final home = repository.followedPeopleScope('home');
      final work = repository.followedPeopleScope('work');
      await home.add(_person(1, photo: '/a.jpg'));
      await home.add(_person(2));
      await work.add(_person(3));

      final read = await home.read();
      expect([for (final person in read) person.id], [2, 1]);
      expect(read.last.name, 'Person 1');
      expect(read.last.photo, '/a.jpg');
      expect([for (final person in await work.read()) person.id], [3]);

      await home.remove(1);
      expect(await home.read(), hasLength(1));
      expect(await work.read(), hasLength(1));
    });

    test('stores fifty at most even when written longer', () async {
      await addProfile('home');
      await repository.saveFollowedPeople('home', [
        for (var id = 1; id <= 60; id++) _person(id),
      ]);

      final row = await (database.select(
        database.viewPreferences,
      )..where((row) => row.profileId.equals('home'))).getSingle();
      final stored =
          (jsonDecode(row.filters) as Map<String, Object?>)['people']
              as List<Object?>;

      expect(stored, hasLength(50));
    });

    test('reads fifty at most from a row stored longer', () async {
      await addProfile('home');
      await storeRaw(
        'home',
        jsonEncode({
          'people': [
            for (var id = 1; id <= 60; id++) {'id': id, 'name': 'P $id'},
          ],
        }),
      );

      final read = await repository.followedPeople('home');

      expect(read, hasLength(50));
      expect(read.first.id, 1);
    });

    test('lets go of an entry it cannot read and keeps the rest', () async {
      await addProfile('home');
      await storeRaw(
        'home',
        '{"people":[{"nonsense":1},{"id":5,"name":"Kept","photo":"/k.jpg"},'
            '"x",{"id":0,"name":"Zero"},{"id":-3,"name":"Less"},'
            '{"id":6,"name":"  "},{"id":"7","name":"Text"},'
            '{"id":8,"name":"Odd","photo":7}]}',
      );

      final read = await repository.followedPeople('home');

      expect(read.map((person) => person.name), ['Kept', 'Odd']);
      expect(read.last.photo, isNull);
    });

    test('is empty when the stored row is not a list', () async {
      await addProfile('home');
      await storeRaw('home', '{"people":"nobody"}');

      expect(await repository.followedPeople('home'), isEmpty);
    });

    test('removes the list with the profile', () async {
      await addProfile('home');
      await addProfile('work');
      await repository.saveFollowedPeople('home', [_person(1)]);
      await repository.saveFollowedPeople('work', [_person(2)]);

      await (database.delete(
        database.profiles,
      )..where((row) => row.id.equals('home'))).go();

      expect(await repository.followedPeople('home'), isEmpty);
      expect(await repository.followedPeople('work'), hasLength(1));
    });

    test('says so when it changes, for that profile only', () async {
      await addProfile('home');
      await addProfile('work');
      final seen = <List<FollowedPerson>>[];
      final subscription = repository
          .followedPeopleScope('home')
          .changes()
          .listen(seen.add);

      await repository.followedPeopleScope('work').add(_person(9));
      await repository.followedPeopleScope('home').add(_person(1));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(seen, hasLength(1));
      expect(seen.single.single.id, 1);
      await subscription.cancel();
    });

    test('is not copied to another profile', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.followedPeopleScope('home').add(_person(1));

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {'seerr': 'seerr'},
      );

      expect(await repository.followedPeople('copy'), isEmpty);
      final rows = await (database.select(
        database.viewPreferences,
      )..where((row) => row.profileId.equals('copy'))).get();
      expect(rows, isEmpty);
      expect(await repository.followedPeople('home'), hasLength(1));
    });

    test('stays when a service is removed', () async {
      await addProfile('home');
      await repository.followedPeopleScope('home').add(_person(1));
      final before = await repository.followedPeople('home');

      await repository.removeInstanceFromViews('gone');

      expect(
        [
          for (final person in await repository.followedPeople('home'))
            person.id,
        ],
        [for (final person in before) person.id],
      );
    });

    test('does not disturb the saved titles list', () async {
      await addProfile('home');
      await repository.followedPeopleScope('home').add(_person(1));

      expect(await repository.savedTitles('home'), isEmpty);
    });
  });
}
