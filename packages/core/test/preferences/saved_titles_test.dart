import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:core/src/storage/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

SavedTitle _title(
  int id, {
  DiscoveryMediaType type = DiscoveryMediaType.movie,
  String service = 'seerr',
  String? poster,
  int? year = 2024,
}) => SavedTitle(
  serviceId: service,
  mediaType: type,
  tmdbId: id,
  title: 'Title $id',
  year: year,
  poster: poster,
);

void main() {
  group('the list', () {
    test('puts the newest first', () {
      final list = savedWith(savedWith(const [], _title(1)), _title(2));

      expect([for (final title in list) title.tmdbId], [2, 1]);
    });

    test('keeps one entry for a media type and tmdb id, newest first', () {
      final list = savedWith(
        savedWith(savedWith(const [], _title(1)), _title(2)),
        _title(1, poster: '/new.jpg'),
      );

      expect([for (final title in list) title.tmdbId], [1, 2]);
      expect(list.first.poster, '/new.jpg');
    });

    test('tells a film from a show with the same tmdb id', () {
      final list = savedWith(
        savedWith(const [], _title(1)),
        _title(1, type: DiscoveryMediaType.series),
      );

      expect(list, hasLength(2));
    });

    test('holds at most twenty and drops the oldest', () {
      var list = <SavedTitle>[];
      for (var id = 1; id <= 25; id++) {
        list = savedWith(list, _title(id));
      }

      expect(list, hasLength(savedTitleLimit));
      expect(savedTitleLimit, 20);
      expect(list.first.tmdbId, 25);
      expect(list.last.tmdbId, 6);
    });

    test('removes one entry by media type and tmdb id', () {
      final list = savedWith(
        savedWith(const [], _title(1)),
        _title(1, type: DiscoveryMediaType.series),
      );

      final left = savedWithout(list, DiscoveryMediaType.movie, 1);

      expect(left, hasLength(1));
      expect(left.single.mediaType, DiscoveryMediaType.series);
      expect(isSaved(left, DiscoveryMediaType.movie, 1), isFalse);
      expect(isSaved(left, DiscoveryMediaType.series, 1), isTrue);
    });

    test('reads the poster back as the picture it was', () {
      expect(
        _title(1, poster: '/imageproxy/w342/a.jpg').image?.instancePath,
        '/imageproxy/w342/a.jpg',
      );
      expect(
        _title(
          1,
          poster: 'https://image.tmdb.org/t/p/w342/a.jpg',
        ).image?.remoteUrl,
        Uri.parse('https://image.tmdb.org/t/p/w342/a.jpg'),
      );
      expect(_title(1).image, isNull);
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

    test(
      'is still there after the database is closed and opened again',
      () async {
        final directory = await Directory.systemTemp.createTemp('saved-titles');
        addTearDown(() => directory.delete(recursive: true));
        final file = File('${directory.path}/db.sqlite');
        final first = AppDatabase(NativeDatabase(file));
        await first
            .into(first.profiles)
            .insert(ProfilesCompanion.insert(id: 'home', name: 'home'));
        await PreferencesRepository(first)
            .savedTitlesScope('home')
            .add(_title(7, poster: '/kept.jpg'));
        await first.close();

        final second = AppDatabase(NativeDatabase(file));
        addTearDown(second.close);
        final read = await PreferencesRepository(second).savedTitles('home');

        expect(read.single.tmdbId, 7);
        expect(read.single.poster, '/kept.jpg');
      },
    );

    test('is empty until one is saved', () async {
      await addProfile('home');

      expect(await repository.savedTitles('home'), isEmpty);
    });

    test('comes back as saved, in order, for each profile', () async {
      await addProfile('home');
      await addProfile('work');
      final home = repository.savedTitlesScope('home');
      final work = repository.savedTitlesScope('work');
      await home.add(_title(1, poster: '/a.jpg'));
      await home.add(_title(2, type: DiscoveryMediaType.series));
      await work.add(_title(3));

      final read = await repository.savedTitles('home');
      expect([for (final title in read) title.tmdbId], [2, 1]);
      expect(read.last.title, 'Title 1');
      expect(read.last.year, 2024);
      expect(read.last.poster, '/a.jpg');
      expect(read.first.mediaType, DiscoveryMediaType.series);
      expect(read.first.serviceId, 'seerr');
      expect(
        [
          for (final title in await repository.savedTitles('work'))
            title.tmdbId,
        ],
        [3],
      );

      await home.remove(DiscoveryMediaType.movie, 1);
      expect(await home.read(), hasLength(1));
      expect(await work.read(), hasLength(1));
    });

    Future<void> storeRaw(String profile, String filters) => database
        .into(database.viewPreferences)
        .insert(
          ViewPreferencesCompanion.insert(
            profileId: profile,
            library: 'saved-titles',
            layout: 'grid',
            sort: '{}',
            filters: filters,
          ),
        );

    String thirty() => jsonEncode({
      'titles': [
        for (var id = 1; id <= 30; id++)
          {'service': 's', 'type': 'movie', 'tmdb': id, 'title': 'T $id'},
      ],
    });

    test('stores twenty at most even when written longer', () async {
      await addProfile('home');
      await repository.saveSavedTitles('home', [
        for (var id = 1; id <= 30; id++) _title(id),
      ]);

      final row = await (database.select(
        database.viewPreferences,
      )..where((row) => row.profileId.equals('home'))).getSingle();
      final stored =
          (jsonDecode(row.filters) as Map<String, Object?>)['titles']
              as List<Object?>;

      expect(stored, hasLength(20));
    });

    test('reads twenty at most from a row stored longer', () async {
      await addProfile('home');
      await storeRaw('home', thirty());

      final read = await repository.savedTitles('home');

      expect(read, hasLength(20));
      expect(read.first.tmdbId, 1);
    });

    test('lets go of a year or poster of the wrong type, keeps the row', () async {
      await addProfile('home');
      await storeRaw(
        'home',
        '{"titles":['
            '{"service":"s","type":"movie","tmdb":1,"title":"A","year":"2024"},'
            '{"service":"s","type":"movie","tmdb":2,"title":"B","poster":7},'
            '{"service":"s","type":"movie","tmdb":3,"title":"C","year":2020,'
            '"poster":"/c.jpg"}]}',
      );

      final read = await repository.savedTitles('home');

      expect(read.map((title) => title.tmdbId), [1, 2, 3]);
      expect(read[0].year, isNull);
      expect(read[1].poster, isNull);
      expect(read[2].year, 2020);
      expect(read[2].poster, '/c.jpg');
    });

    test('removes the list with the profile', () async {
      await addProfile('home');
      await addProfile('work');
      await repository.saveSavedTitles('home', [_title(1)]);
      await repository.saveSavedTitles('work', [_title(2)]);

      await (database.delete(
        database.profiles,
      )..where((row) => row.id.equals('home'))).go();

      expect(await repository.savedTitles('home'), isEmpty);
      expect(await repository.savedTitles('work'), hasLength(1));
      final rows = await database.select(database.viewPreferences).get();
      expect(rows.where((row) => row.profileId == 'home'), isEmpty);
    });

    test('lets go of an entry it cannot read and keeps the rest', () async {
      await addProfile('home');
      await database
          .into(database.viewPreferences)
          .insert(
            ViewPreferencesCompanion.insert(
              profileId: 'home',
              library: 'saved-titles',
              layout: 'grid',
              sort: '{}',
              filters:
                  '{"titles":[{"nonsense":1},{"service":"s","type":"movie",'
                  '"tmdb":5,"title":"Kept"},"x",'
                  '{"service":"s","type":"movie","tmdb":0,"title":"Zero"},'
                  '{"service":"s","type":"movie","tmdb":-3,"title":"Less"},'
                  '{"service":"s","type":"movie","tmdb":6,"title":"  "},'
                  '{"service":"","type":"movie","tmdb":7,"title":"NoService"},'
                  '{"service":"s","type":"bogus","tmdb":8,"title":"NoType"},'
                  '{"service":"s","type":"series","tmdb":"9","title":"Text"}]}',
            ),
          );

      final read = await repository.savedTitles('home');

      expect(read.map((title) => title.title), ['Kept']);
    });

    test('says so when it changes, for that profile only', () async {
      await addProfile('home');
      await addProfile('work');
      final seen = <List<SavedTitle>>[];
      final subscription = repository
          .savedTitlesScope('home')
          .changes()
          .listen(seen.add);

      await repository.savedTitlesScope('work').add(_title(9));
      await repository.savedTitlesScope('home').add(_title(1));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(seen, hasLength(1));
      expect(seen.single.single.tmdbId, 1);
      await subscription.cancel();
    });

    test('is not copied to another profile', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.savedTitlesScope('home').add(_title(1));

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {'seerr': 'seerr'},
      );

      expect(await repository.savedTitles('copy'), isEmpty);
      final rows = await (database.select(
        database.viewPreferences,
      )..where((row) => row.profileId.equals('copy'))).get();
      expect(rows, isEmpty);
      expect(await repository.savedTitles('home'), hasLength(1));
    });

    test('stays when a service is removed', () async {
      await addProfile('home');
      final scope = repository.savedTitlesScope('home');
      await scope.add(_title(1, service: 'gone'));
      await scope.add(_title(2, service: 'other'));
      Future<List<ViewPreferenceRow>> rows() => (database.select(
        database.viewPreferences,
      )..where((row) => row.library.equals('saved-titles'))).get();
      final before = await rows();

      await repository.removeInstanceFromViews('gone');

      expect(await rows(), before);
      expect(await repository.savedTitles('home'), hasLength(2));
    });
  });
}
