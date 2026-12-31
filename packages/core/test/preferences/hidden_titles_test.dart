import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:core/src/storage/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

HiddenTitle _title(
  int id, {
  DiscoveryMediaType type = DiscoveryMediaType.movie,
  String? poster,
}) => HiddenTitle(
  serviceId: 'seerr',
  mediaType: type,
  tmdbId: id,
  title: 'Title $id',
  year: 2024,
  poster: poster,
);

void main() {
  group('the list', () {
    test('puts the newest first and keeps one entry per title', () {
      final list = hiddenWith(
        hiddenWith(hiddenWith(const [], _title(1)), _title(2)),
        _title(1, poster: '/new.jpg'),
      );

      expect([for (final title in list) title.tmdbId], [1, 2]);
      expect(list.first.poster, '/new.jpg');
    });

    test('tells a film from a show with the same tmdb id', () {
      final list = hiddenWith(
        hiddenWith(const [], _title(1)),
        _title(1, type: DiscoveryMediaType.series),
      );

      expect(list, hasLength(2));
      expect(isHidden(list, DiscoveryMediaType.movie, 1), isTrue);
      final left = hiddenWithout(list, DiscoveryMediaType.movie, 1);
      expect(isHidden(left, DiscoveryMediaType.movie, 1), isFalse);
      expect(isHidden(left, DiscoveryMediaType.series, 1), isTrue);
    });

    test('the limit is five hundred', () {
      expect(hiddenTitleLimit, 500);
      var list = <HiddenTitle>[];
      for (var id = 1; id <= 501; id++) {
        list = hiddenWith(list, _title(id));
      }

      expect(list, hasLength(500));
      expect(list.last.tmdbId, 2);
    });

    test('holds at most the limit and drops the oldest', () {
      var list = <HiddenTitle>[];
      for (var id = 1; id <= hiddenTitleLimit + 5; id++) {
        list = hiddenWith(list, _title(id));
      }

      expect(list, hasLength(hiddenTitleLimit));
      expect(list.first.tmdbId, hiddenTitleLimit + 5);
      expect(list.last.tmdbId, 6);
    });

    test('reads the poster back as the picture it was', () {
      expect(
        _title(1, poster: '/imageproxy/w342/a.jpg').image?.instancePath,
        '/imageproxy/w342/a.jpg',
      );
      expect(
        _title(1, poster: 'https://image.tmdb.org/t/p/a.jpg').image?.remoteUrl,
        Uri.parse('https://image.tmdb.org/t/p/a.jpg'),
      );
      expect(_title(1).image, isNull);
    });

    test('skips an entry that cannot be read', () {
      expect(HiddenTitle.fromJson({'type': 'movie', 'tmdb': 1}), isNull);
      expect(
        HiddenTitle.fromJson({
          'service': 's',
          'type': 'movie',
          'tmdb': 0,
          'title': 'x',
        }),
        isNull,
      );
      expect(HiddenTitle.fromJson('x'), isNull);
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

    test('is still there after the database is opened again', () async {
      final directory = await Directory.systemTemp.createTemp('hidden-titles');
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/db.sqlite');
      final first = AppDatabase(NativeDatabase(file));
      await first
          .into(first.profiles)
          .insert(ProfilesCompanion.insert(id: 'home', name: 'home'));
      await PreferencesRepository(first)
          .hiddenTitlesScope('home')
          .add(_title(7, poster: '/kept.jpg'));
      await first.close();

      final second = AppDatabase(NativeDatabase(file));
      addTearDown(second.close);
      final read = await PreferencesRepository(second).hiddenTitles('home');

      expect(read.single.tmdbId, 7);
      expect(read.single.poster, '/kept.jpg');
    });

    test('is empty until one is hidden and is kept per profile', () async {
      await addProfile('home');
      await addProfile('work');
      expect(await repository.hiddenTitles('home'), isEmpty);
      final home = repository.hiddenTitlesScope('home');
      final work = repository.hiddenTitlesScope('work');
      await home.add(_title(1));
      await home.add(_title(2));
      await work.add(_title(3));

      expect([for (final t in await home.read()) t.tmdbId], [2, 1]);
      expect([for (final t in await work.read()) t.tmdbId], [3]);

      await home.remove(DiscoveryMediaType.movie, 1);
      expect(await home.read(), hasLength(1));
      expect(await work.read(), hasLength(1));
    });

    test('announces a change to the profile it belongs to only', () async {
      await addProfile('home');
      await addProfile('work');
      final home = repository.hiddenTitlesScope('home');
      final seen = <List<int>>[];
      final listen = home.changes().listen(
        (titles) => seen.add([for (final t in titles) t.tmdbId]),
      );
      addTearDown(listen.cancel);

      await repository.hiddenTitlesScope('work').add(_title(9));
      await home.add(_title(1));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(seen, [
        [1],
      ]);
    });

    test('reads an unreadable row as empty and drops bad entries', () async {
      await addProfile('home');
      await database
          .into(database.viewPreferences)
          .insert(
            ViewPreferencesCompanion.insert(
              profileId: 'home',
              library: 'hidden-titles',
              layout: 'grid',
              sort: '{}',
              filters: jsonEncode({
                'titles': [
                  {'service': 's', 'type': 'movie', 'tmdb': 1, 'title': 'A'},
                  {'nope': true},
                ],
              }),
            ),
          );

      final read = await repository.hiddenTitles('home');

      expect(read.single.tmdbId, 1);
    });

    test('reads at most five hundred even when more are stored', () async {
      await addProfile('home');
      await database
          .into(database.viewPreferences)
          .insert(
            ViewPreferencesCompanion.insert(
              profileId: 'home',
              library: 'hidden-titles',
              layout: 'grid',
              sort: '{}',
              filters: jsonEncode({
                'titles': [
                  for (var id = 1; id <= 600; id++)
                    {
                      'service': 's',
                      'type': 'movie',
                      'tmdb': id,
                      'title': 'T $id',
                    },
                ],
              }),
            ),
          );

      final read = await repository.hiddenTitles('home');

      expect(read, hasLength(500));
      expect(read.last.tmdbId, 500);
    });

    test('stores at most five hundred even when written longer', () async {
      await addProfile('home');
      await repository.saveHiddenTitles('home', [
        for (var id = 1; id <= 600; id++) _title(id),
      ]);

      final row = await (database.select(
        database.viewPreferences,
      )..where((row) => row.profileId.equals('home'))).getSingle();
      final stored =
          (jsonDecode(row.filters) as Map<String, Object?>)['titles']
              as List<Object?>;

      expect(stored, hasLength(500));
    });

    test('is not copied into another profile', () async {
      await addProfile('home');
      await addProfile('work');
      await repository.hiddenTitlesScope('home').add(_title(1));

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'work',
        instanceIds: const {},
      );

      expect(await repository.hiddenTitles('work'), isEmpty);
    });
  });
}
