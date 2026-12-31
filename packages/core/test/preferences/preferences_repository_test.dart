import 'dart:io';

import 'package:core/core.dart';
import 'package:core/src/storage/database.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

final _time = DateTime.utc(2026, 1, 2);

final _view = LibraryView(
  layout: LibraryLayout.list,
  sort: const LibrarySort(field: 'added', ascending: false),
  filters: LibraryFilters(
    text: 'alien',
    states: const {ItemState.missing, ItemState.downloading},
    monitored: false,
    qualityProfiles: {const InstanceOptionId('movies', 4)},
    tags: {
      const InstanceOptionId('movies', 1),
      const InstanceOptionId('more', 1),
    },
    quick: 'missing',
  ),
  instanceScope: 'movies',
);

void main() {
  late AppDatabase database;
  late PreferencesRepository repository;

  void openInMemory() {
    setUp(() {
      database = AppDatabase(NativeDatabase.memory());
      repository = PreferencesRepository(database);
    });
    tearDown(() => database.close());
  }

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

  Future<void> deleteInstance(String id) => (database.delete(
    database.instances,
  )..where((row) => row.id.equals(id))).go();

  Future<void> addHome() async {
    await addProfile('home');
    await addInstance('movies');
    await addInstance('more');
  }

  test('preferences survive closing the database', () async {
    final directory = await Directory.systemTemp.createTemp('preferences');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/app.sqlite');
    final first = AppDatabase(NativeDatabase(file));
    await PreferencesRepository(first).setThemeMode(AppThemeMode.light);
    await first.close();

    final second = AppDatabase(NativeDatabase(file));
    addTearDown(second.close);

    expect(
      (await PreferencesRepository(second).read()).themeMode,
      AppThemeMode.light,
    );
  });

  group('app-wide preferences', () {
    openInMemory();

    test('have defaults before anything is stored', () async {
      final preferences = await repository.read();

      expect(preferences.activeProfileId, isNull);
      expect(preferences.themeMode, AppThemeMode.dark);
      expect(preferences.trueBlack, isFalse);
      expect(preferences.dynamicColor, isTrue);
      expect(preferences.loadThirdPartyArtwork, isTrue);
      expect(preferences.appLock, const AppLock());
    });

    test('have the same defaults as the database', () async {
      await database
          .into(database.appPreferences)
          .insert(AppPreferencesCompanion.insert());

      expect(await repository.read(), const Preferences());
    });

    test('are changed one at a time without losing the others', () async {
      await addProfile('home');

      await repository.setThemeMode(AppThemeMode.dark);
      await repository.setActiveProfile('home');
      await repository.setTrueBlack(true);
      await repository.setDynamicColor(false);
      await repository.setLoadThirdPartyArtwork(false);
      await repository.setAppLock(
        const AppLock(enabled: true, delaySeconds: 60),
      );

      expect(
        await repository.read(),
        const Preferences(
          activeProfileId: 'home',
          themeMode: AppThemeMode.dark,
          trueBlack: true,
          dynamicColor: false,
          loadThirdPartyArtwork: false,
          appLock: AppLock(enabled: true, delaySeconds: 60),
        ),
      );
    });

    test('keep the display choices apart from the other choices', () async {
      await repository.setTrueBlack(true);
      await repository.setRelativeDates(false);
      await repository.setTimeFormat(TimeFormat.twentyFourHour);
      await repository.setFirstWeekday(FirstWeekday.saturday);

      expect(
        await repository.read(),
        const Preferences(
          trueBlack: true,
          display: DisplayPreferences(
            relativeDates: false,
            timeFormat: TimeFormat.twentyFourHour,
            firstWeekday: FirstWeekday.saturday,
          ),
        ),
      );
    });

    test('read an unknown display name as the system choice', () async {
      await database.customStatement(
        "INSERT INTO app_preferences (id, time_format, first_weekday) VALUES (0, 'x', 'y')",
      );

      expect((await repository.read()).display, const DisplayPreferences());
    });

    test('are watched', () async {
      final changes = expectLater(
        repository.watch(),
        emitsInOrder([const Preferences(), const Preferences(trueBlack: true)]),
      );
      await pumpEventQueue();

      await repository.setTrueBlack(true);

      await changes;
    });

    test('forget a deleted active profile', () async {
      await addProfile('home');
      await repository.setActiveProfile('home');

      await database.delete(database.profiles).go();

      expect((await repository.read()).activeProfileId, isNull);
    });

    test('refuse a profile that does not exist', () async {
      await expectLater(repository.setActiveProfile('gone'), throwsA(anything));
    });

    test('refuse a negative lock delay', () {
      expect(
        () => repository.setAppLock(const AppLock(delaySeconds: -1)),
        throwsRangeError,
      );
    });

    test('open in dark when another choice created the row', () async {
      await addProfile('home');
      await repository.setActiveProfile('home');

      expect((await repository.read()).themeMode, AppThemeMode.dark);
    });

    test('keep a deliberate choice of the system theme', () async {
      await repository.setThemeMode(AppThemeMode.system);
      await repository.setTrueBlack(true);

      expect((await repository.read()).themeMode, AppThemeMode.system);
    });

    test('keep a deliberate choice of the light theme', () async {
      await repository.setThemeMode(AppThemeMode.light);
      await repository.setTrueBlack(true);

      expect((await repository.read()).themeMode, AppThemeMode.light);
    });

    test('keep the system theme of a row stored before the change', () async {
      await database.customInsert(
        'INSERT INTO app_preferences (id, theme_mode) VALUES (0, ?)',
        variables: [Variable.withString('system')],
      );

      expect((await repository.read()).themeMode, AppThemeMode.system);
    });

    test('read an unknown theme as the system theme', () async {
      await database
          .into(database.appPreferences)
          .insert(
            AppPreferencesCompanion.insert(themeMode: const Value('sepia')),
          );

      expect((await repository.read()).themeMode, AppThemeMode.system);
    });
  });

  group('views', () {
    openInMemory();

    test('are the default until saved', () async {
      await addHome();

      expect(
        await repository.view('home', MediaKind.movie),
        const LibraryView(),
      );
    });

    test('keep every field', () async {
      await addHome();

      await repository.saveView('home', MediaKind.movie, _view);

      expect(await repository.view('home', MediaKind.movie), _view);
    });

    test('are kept by profile and library', () async {
      await addHome();
      await addProfile('away');

      await repository.saveView('home', MediaKind.movie, _view);

      expect(
        await repository.view('home', MediaKind.series),
        const LibraryView(),
      );
      expect(
        await repository.view('away', MediaKind.movie),
        const LibraryView(),
      );
    });

    test('replace what was saved, including with no scope', () async {
      await addHome();
      await repository.saveView('home', MediaKind.movie, _view);

      await repository.saveView('home', MediaKind.movie, const LibraryView());

      expect(
        await repository.view('home', MediaKind.movie),
        const LibraryView(),
      );
    });

    test('drop a deleted instance when read', () async {
      await addHome();
      await repository.saveView('home', MediaKind.movie, _view);

      await deleteInstance('movies');

      final view = await repository.view('home', MediaKind.movie);
      expect(view.instanceScope, isNull);
      expect(view.filters.qualityProfiles, isEmpty);
      expect(view.filters.tags, {const InstanceOptionId('more', 1)});
      expect(view.filters.text, 'alien');
      expect(view.layout, LibraryLayout.list);
    });

    test('drop an instance of another profile when read', () async {
      await addProfile('home');
      await addProfile('away');
      await addInstance('movies', profileId: 'away');

      await repository.saveView(
        'home',
        MediaKind.movie,
        const LibraryView(instanceScope: 'movies'),
      );

      expect(
        (await repository.view('home', MediaKind.movie)).instanceScope,
        isNull,
      );
    });

    test('lose the stored data of a removed instance', () async {
      await addHome();
      await repository.saveView('home', MediaKind.movie, _view);

      await repository.removeInstanceFromViews('movies');

      final row = await database.select(database.viewPreferences).getSingle();
      expect(row.instanceScope, isNull);
      expect(row.filters, isNot(contains('movies')));
      expect(row.filters, contains('more'));
    });

    test('are copied with the instance ids of the copy', () async {
      await addHome();
      await addProfile('copy');
      await addInstance('movies-copy', profileId: 'copy');
      await addInstance('more-copy', profileId: 'copy');
      await repository.saveView('home', MediaKind.movie, _view);
      await repository.saveView(
        'home',
        MediaKind.series,
        const LibraryView(layout: LibraryLayout.list),
      );

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: {'movies': 'movies-copy', 'more': 'more-copy'},
      );

      final copy = await repository.view('copy', MediaKind.movie);
      expect(copy.instanceScope, 'movies-copy');
      expect(copy.filters.qualityProfiles, {
        const InstanceOptionId('movies-copy', 4),
      });
      expect(copy.filters.tags, {
        const InstanceOptionId('movies-copy', 1),
        const InstanceOptionId('more-copy', 1),
      });
      expect(copy.sort, _view.sort);
      expect(
        (await repository.view('copy', MediaKind.series)).layout,
        LibraryLayout.list,
      );
      expect(await repository.view('home', MediaKind.movie), _view);
    });

    test('read unknown and missing values as the defaults', () async {
      await addProfile('home');
      await database
          .into(database.viewPreferences)
          .insert(
            ViewPreferencesCompanion.insert(
              profileId: 'home',
              library: 'movie',
              layout: 'carousel',
              sort: '{}',
              filters: '{"states":["missing","lost"],"tags":[7],"new":1}',
            ),
          );

      expect(
        await repository.view('home', MediaKind.movie),
        const LibraryView(filters: LibraryFilters(states: {ItemState.missing})),
      );
    });

    test('read a quick filter that is damaged as none', () async {
      await addProfile('home');
      for (final (library, quick) in [('movie', '7'), ('series', '""')]) {
        await database
            .into(database.viewPreferences)
            .insert(
              ViewPreferencesCompanion.insert(
                profileId: 'home',
                library: library,
                layout: 'grid',
                sort: '{}',
                filters: '{"quick":$quick}',
              ),
            );
      }

      expect(
        (await repository.view('home', MediaKind.movie)).filters.quick,
        isNull,
      );
      expect(
        (await repository.view('home', MediaKind.series)).filters.quick,
        isNull,
      );
    });

    test('keep the quick filter when options are dropped', () {
      expect(_view.filters.withoutUnresolved(const {}).quick, 'missing');
      expect(_view.mapInstances((id) => id).filters.quick, 'missing');
    });

    test('drop options a server no longer has, keeping unknown servers', () {
      final filters = _view.filters.withoutUnresolved({
        'movies': const [
          ServerOption(
            kind: ServerOptionKind.qualityProfile,
            id: 1,
            label: 'HD',
          ),
          ServerOption(
            kind: ServerOptionKind.qualityProfile,
            id: 4,
            label: 'UHD',
          ),
        ],
      });

      expect(filters.qualityProfiles, _view.filters.qualityProfiles);
      expect(filters.tags, {const InstanceOptionId('more', 1)});
      expect(filters.states, _view.filters.states);
    });
  });

  group('last add choices', () {
    openInMemory();

    const choices = AddChoices(
      rootFolderId: 1,
      qualityProfileId: 2,
      monitorOptionId: 'all',
      searchNow: true,
      metadataProfileId: 3,
      tagIds: {4, 5},
      seriesType: SeriesType.anime,
      seasonFolder: false,
      minimumAvailability: MinimumAvailability.inCinemas,
    );

    test('are null until saved', () async {
      await addHome();

      expect(await repository.lastAddChoices('movies'), isNull);
    });

    test('keep every field, per instance', () async {
      await addHome();

      await repository.saveLastAddChoices('movies', choices);

      final read = (await repository.lastAddChoices('movies'))!;
      expect(read.rootFolderId, 1);
      expect(read.qualityProfileId, 2);
      expect(read.monitorOptionId, 'all');
      expect(read.searchNow, isTrue);
      expect(read.metadataProfileId, 3);
      expect(read.tagIds, {4, 5});
      expect(read.seriesType, SeriesType.anime);
      expect(read.seasonFolder, isFalse);
      expect(read.minimumAvailability, MinimumAvailability.inCinemas);
      expect(await repository.lastAddChoices('more'), isNull);
    });

    test('replace what was saved', () async {
      await addHome();
      await repository.saveLastAddChoices('movies', choices);

      await repository.saveLastAddChoices(
        'movies',
        const AddChoices(
          rootFolderId: 9,
          qualityProfileId: 2,
          monitorOptionId: 'none',
          searchNow: false,
        ),
      );

      final read = (await repository.lastAddChoices('movies'))!;
      expect(read.rootFolderId, 9);
      expect(read.metadataProfileId, isNull);
      expect(read.tagIds, isEmpty);
      expect(read.seriesType, isNull);
    });

    test('are deleted with their instance', () async {
      await addHome();
      await repository.saveLastAddChoices('movies', choices);

      await deleteInstance('movies');

      expect(await database.select(database.lastAddChoices).get(), isEmpty);
    });

    test('are null when a required choice is missing', () async {
      await addHome();
      await database
          .into(database.lastAddChoices)
          .insert(
            LastAddChoicesCompanion.insert(
              instanceId: 'movies',
              choices: '{"rootFolderId":1}',
            ),
          );

      expect(await repository.lastAddChoices('movies'), isNull);
    });
  });

  group('discover layout', () {
    openInMemory();

    test('is the list until the grid is chosen', () async {
      await addProfile('home');
      expect(await repository.discoverLayout('home'), LibraryLayout.list);

      await repository.saveDiscoverLayout('home', LibraryLayout.grid);
      expect(await repository.discoverLayout('home'), LibraryLayout.grid);

      await repository.saveDiscoverLayout('home', LibraryLayout.list);
      expect(await repository.discoverLayout('home'), LibraryLayout.list);
    });

    test('is kept for each profile and goes with it', () async {
      await addProfile('home');
      await addProfile('work');
      await repository.saveDiscoverLayout('home', LibraryLayout.grid);

      expect(await repository.discoverLayout('work'), LibraryLayout.list);
      await (database.delete(
        database.profiles,
      )..where((row) => row.id.equals('home'))).go();
      expect(await repository.discoverLayout('home'), LibraryLayout.list);
    });

    test('does not change the layout of a library', () async {
      await addProfile('home');
      await repository.saveDiscoverLayout('home', LibraryLayout.grid);
      await repository.saveView(
        'home',
        MediaKind.series,
        const LibraryView(layout: LibraryLayout.list),
      );

      expect(await repository.discoverLayout('home'), LibraryLayout.grid);
      expect(
        (await repository.view('home', MediaKind.series)).layout,
        LibraryLayout.list,
      );
      expect(
        (await repository.view('home', MediaKind.movie)).layout,
        LibraryLayout.grid,
      );
    });

    test('is copied with the views of a profile', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.saveDiscoverLayout('home', LibraryLayout.grid);

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {},
      );

      expect(await repository.discoverLayout('copy'), LibraryLayout.grid);
    });

    test('is read and saved through the scope of a profile', () async {
      await addProfile('home');
      final scope = repository.discoverLayoutScope('home');
      expect(await scope.read(), LibraryLayout.list);

      await scope.save(LibraryLayout.grid);

      expect(await scope.read(), LibraryLayout.grid);
      expect(await repository.discoverLayout('home'), LibraryLayout.grid);
    });

    test('turns an overview into the list', () async {
      await addProfile('home');
      await repository.saveDiscoverLayout('home', LibraryLayout.overview);
      expect(await repository.discoverLayout('home'), LibraryLayout.list);
    });
  });

  group('search sort', () {
    openInMemory();

    test('is unset until a sort is chosen and then kept', () async {
      await addProfile('home');
      expect(await repository.searchSort('home'), isNull);

      await repository.saveSearchSort('home', 'newest');
      expect(await repository.searchSort('home'), 'newest');

      await repository.saveSearchSort('home', 'highestRated');
      expect(await repository.searchSort('home'), 'highestRated');
    });

    test('is kept for each profile, apart from the layout', () async {
      await addProfile('home');
      await addProfile('work');
      await repository.saveSearchSort('home', 'newest');

      expect(await repository.searchSort('work'), isNull);
      expect(await repository.searchLayout('home'), isNull);
      await repository.saveSearchLayout('home', LibraryLayout.grid);
      expect(await repository.searchSort('home'), 'newest');
    });

    test('survives the removal of an instance from the views', () async {
      await addProfile('home');
      await repository.saveSearchSort('home', 'newest');
      await repository.removeInstanceFromViews('gone');
      expect(await repository.searchSort('home'), 'newest');
    });
  });

  group('search layout', () {
    openInMemory();

    test('is unset until a layout is chosen', () async {
      await addProfile('home');
      expect(await repository.searchLayout('home'), isNull);

      await repository.saveSearchLayout('home', LibraryLayout.grid);
      expect(await repository.searchLayout('home'), LibraryLayout.grid);

      await repository.saveSearchLayout('home', LibraryLayout.list);
      expect(await repository.searchLayout('home'), LibraryLayout.list);
    });

    test('is kept for each profile and goes with it', () async {
      await addProfile('home');
      await addProfile('work');
      await repository.saveSearchLayout('home', LibraryLayout.grid);

      expect(await repository.searchLayout('work'), isNull);
      await (database.delete(
        database.profiles,
      )..where((row) => row.id.equals('home'))).go();
      expect(await repository.searchLayout('home'), isNull);
    });

    test('does not change the discover layout or a library', () async {
      await addProfile('home');
      await repository.saveSearchLayout('home', LibraryLayout.grid);

      expect(await repository.discoverLayout('home'), LibraryLayout.list);
      expect(
        (await repository.view('home', MediaKind.movie)).layout,
        LibraryLayout.grid,
      );
      await repository.saveDiscoverLayout('home', LibraryLayout.list);
      expect(await repository.searchLayout('home'), LibraryLayout.grid);
    });

    test('is copied with the views of a profile', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.saveSearchLayout('home', LibraryLayout.list);

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {},
      );

      expect(await repository.searchLayout('copy'), LibraryLayout.list);
    });

    test('turns an overview into the list', () async {
      await addProfile('home');
      await repository.saveSearchLayout('home', LibraryLayout.overview);
      expect(await repository.searchLayout('home'), LibraryLayout.list);
    });

    test('reads a stored overview as the list', () async {
      await addProfile('home');
      await database
          .into(database.viewPreferences)
          .insert(
            ViewPreferencesCompanion.insert(
              profileId: 'home',
              library: 'search-layout',
              layout: LibraryLayout.overview.name,
              sort: '{}',
              filters: '{}',
            ),
          );
      expect(await repository.searchLayout('home'), LibraryLayout.list);
    });

    test('reads a stored layout it does not know as no choice', () async {
      await addProfile('home');
      await database
          .into(database.viewPreferences)
          .insert(
            ViewPreferencesCompanion.insert(
              profileId: 'home',
              library: 'search-layout',
              layout: 'carousel',
              sort: '{}',
              filters: '{}',
            ),
          );
      expect(await repository.searchLayout('home'), isNull);
    });
  });

  group('watch region', () {
    openInMemory();

    test(
      'is nothing until one is chosen and is kept for the profile',
      () async {
        await addProfile('home');
        await addProfile('work');
        expect(await repository.watchRegion('home'), isNull);

        await repository.saveWatchRegion('home', 'AU');
        await repository.saveWatchRegion('work', 'NZ');
        expect(await repository.watchRegion('home'), 'AU');
        expect(await repository.watchRegion('work'), 'NZ');

        await repository.saveWatchRegion('home', 'GB');
        expect(await repository.watchRegion('home'), 'GB');
      },
    );

    test('refuses what is not a country code', () async {
      await addProfile('home');
      expect(
        () => repository.saveWatchRegion('home', 'au'),
        throwsArgumentError,
      );
      expect(
        () => repository.saveWatchRegion('home', 'AUS'),
        throwsArgumentError,
      );
      expect(await repository.watchRegion('home'), isNull);
    });

    test('reads nothing from a stored value that is no country code', () async {
      await addProfile('home');
      for (final stored in ['au', 'AUS', '', 'title']) {
        await database
            .into(database.viewPreferences)
            .insertOnConflictUpdate(
              ViewPreferencesCompanion(
                profileId: const Value('home'),
                library: const Value('watch-region'),
                layout: Value(LibraryLayout.grid.name),
                sort: Value('{"field":"$stored","ascending":true}'),
                filters: const Value('{}'),
                instanceScope: const Value(null),
              ),
            );
        expect(await repository.watchRegion('home'), isNull, reason: stored);
      }
    });

    test('is read and saved through the scope of a profile', () async {
      await addProfile('home');
      final scope = repository.watchRegionScope('home');
      expect(await scope.read(), isNull);

      await scope.save('US');

      expect(await scope.read(), 'US');
      expect(await repository.watchRegion('home'), 'US');
    });

    test('does not change the discover layout or a library view', () async {
      await addProfile('home');
      await repository.saveDiscoverLayout('home', LibraryLayout.grid);
      await repository.saveWatchRegion('home', 'AU');

      expect(await repository.discoverLayout('home'), LibraryLayout.grid);
      expect(await repository.watchRegion('home'), 'AU');
    });

    test('is copied with the views of a profile', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.saveWatchRegion('home', 'AU');

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {},
      );

      expect(await repository.watchRegion('copy'), 'AU');
    });
  });

  group('calendar view', () {
    openInMemory();

    test('is remembered for each profile and goes with the profile', () async {
      await addProfile('home');
      await addProfile('work');
      expect(await repository.calendarView('home'), isNull);

      await repository.saveCalendarView('home', 'week');
      await repository.saveCalendarView('home', 'month');
      await repository.saveCalendarView('work', 'agenda');
      expect(await repository.calendarView('home'), 'month');
      expect(await repository.calendarView('work'), 'agenda');

      await (database.delete(
        database.profiles,
      )..where((row) => row.id.equals('home'))).go();
      expect(await repository.calendarView('home'), isNull);
      expect(await repository.calendarView('work'), 'agenda');
    });

    test('is copied with the views of a profile', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.saveCalendarView('home', 'week');

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {},
      );

      expect(await repository.calendarView('copy'), 'week');
    });
  });

  group('episode columns', () {
    openInMemory();

    test(
      'are the defaults until chosen, and an empty choice is kept',
      () async {
        await addProfile('home');
        expect(await repository.episodeColumns('home'), EpisodeColumn.defaults);

        await repository.saveEpisodeColumns('home', const {});

        expect(await repository.episodeColumns('home'), isEmpty);
      },
    );

    test('are kept for each profile and go with it', () async {
      await addProfile('home');
      await addProfile('work');

      await repository.saveEpisodeColumns('home', {
        EpisodeColumn.path,
        EpisodeColumn.runtime,
      });
      await repository.saveEpisodeColumns('work', {EpisodeColumn.codecs});

      expect(await repository.episodeColumns('home'), {
        EpisodeColumn.runtime,
        EpisodeColumn.path,
      });
      expect(await repository.episodeColumns('work'), {EpisodeColumn.codecs});
      await (database.delete(
        database.profiles,
      )..where((row) => row.id.equals('home'))).go();
      expect(await repository.episodeColumns('home'), EpisodeColumn.defaults);
      expect(await repository.episodeColumns('work'), {EpisodeColumn.codecs});
    });

    test('are copied with the views of a profile', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.saveEpisodeColumns('home', {EpisodeColumn.languages});

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {},
      );

      expect(await repository.episodeColumns('copy'), {
        EpisodeColumn.languages,
      });
    });

    test('are read and saved through the scope of a profile', () async {
      await addProfile('home');
      final scope = repository.episodeColumnsScope('home');

      await scope.save({EpisodeColumn.customFormats});

      expect(await scope.read(), {EpisodeColumn.customFormats});
    });

    test('ignore names that are unknown', () {
      expect(EpisodeColumn.decode('size,bogus,'), {EpisodeColumn.size});
    });
  });

  group('albums layout', () {
    openInMemory();

    test('is the covers until chosen, then kept for each profile', () async {
      await addProfile('home');
      await addProfile('work');
      expect(await repository.albumsLayout('home'), CoversLayout.covers);

      await repository.saveAlbumsLayout('home', CoversLayout.list);

      expect(await repository.albumsLayout('home'), CoversLayout.list);
      expect(await repository.albumsLayout('work'), CoversLayout.covers);
      await repository.saveAlbumsLayout('home', CoversLayout.covers);
      expect(await repository.albumsLayout('home'), CoversLayout.covers);
    });

    test('goes with its profile and is copied with the views', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.saveAlbumsLayout('home', CoversLayout.list);

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {},
      );

      expect(await repository.albumsLayout('copy'), CoversLayout.list);
      await (database.delete(
        database.profiles,
      )..where((row) => row.id.equals('home'))).go();
      expect(await repository.albumsLayout('home'), CoversLayout.covers);
    });

    test('is read and saved through the scope of a profile', () async {
      await addProfile('home');
      final scope = repository.albumsLayoutScope('home');

      await scope.save(CoversLayout.list);

      expect(await scope.read(), CoversLayout.list);
    });

    test('keeps the books apart from the albums', () async {
      await addProfile('home');
      expect(await repository.booksLayout('home'), CoversLayout.covers);
      expect(await repository.albumsLayout('home'), CoversLayout.covers);

      await repository.saveBooksLayout('home', CoversLayout.list);

      expect(await repository.booksLayout('home'), CoversLayout.list);
      expect(await repository.albumsLayout('home'), CoversLayout.covers);
      final scope = repository.booksLayoutScope('home');
      expect(await scope.read(), CoversLayout.list);
      await scope.save(CoversLayout.covers);
      expect(await scope.read(), CoversLayout.covers);
      await repository.saveAlbumsLayout('home', CoversLayout.list);
      expect(await repository.booksLayout('home'), CoversLayout.covers);
    });

    test('opens the books as covers through the scope when nothing was '
        'saved', () async {
      await addProfile('home');

      expect(
        await repository.booksLayoutScope('home').read(),
        CoversLayout.covers,
      );
    });

    test('falls back to the list for a name that is unknown', () {
      expect(CoversLayout.decode('bogus'), CoversLayout.list);
    });
  });

  group('home view', () {
    openInMemory();

    test('is the services until chosen, then kept for each profile', () async {
      await addProfile('home');
      await addProfile('work');
      expect(await repository.homeView('home'), HomeView.services);

      await repository.saveHomeView('home', HomeView.overview);

      expect(await repository.homeView('home'), HomeView.overview);
      expect(await repository.homeView('work'), HomeView.services);
      await repository.saveHomeView('home', HomeView.services);
      expect(await repository.homeView('home'), HomeView.services);
    });

    test('survives the repository being made again on the same data', () async {
      await addProfile('home');
      await repository.saveHomeView('home', HomeView.overview);

      final reopened = PreferencesRepository(database);

      expect(await reopened.homeView('home'), HomeView.overview);
    });

    test('is copied with the views and goes with its profile', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.saveHomeView('home', HomeView.overview);

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {},
      );

      expect(await repository.homeView('copy'), HomeView.overview);
      await (database.delete(
        database.profiles,
      )..where((row) => row.id.equals('home'))).go();
      expect(await repository.homeView('home'), HomeView.services);
    });

    test(
      'falls back to the services for a stored value that is unusable',
      () async {
        await addProfile('home');
        await repository.saveHomeView('home', HomeView.overview);
        await database.customStatement(
          "UPDATE view_preferences SET sort = '{\"field\":\"bogus\"}' "
          "WHERE library = 'home-view'",
        );
        expect(await repository.homeView('home'), HomeView.services);

        await database.customStatement(
          "UPDATE view_preferences SET sort = 'not json' "
          "WHERE library = 'home-view'",
        );
        expect(await repository.homeView('home'), HomeView.services);
        expect(HomeView.decode('bogus'), HomeView.services);
      },
    );

    test('is kept apart from the other choices of a profile', () async {
      await addProfile('home');
      await repository.saveBooksLayout('home', CoversLayout.covers);
      await repository.saveHomeView('home', HomeView.overview);

      expect(await repository.booksLayout('home'), CoversLayout.covers);
      expect(await repository.homeView('home'), HomeView.overview);
    });
  });

  group('calendar options', () {
    openInMemory();

    final chosen = CalendarOptions(
      showUnmonitored: true,
      collapse: true,
      showEpisodeInformation: false,
      premieresOnly: true,
      showNotInLibrary: true,
      tags: {
        const InstanceOptionId('shows', 3),
        const InstanceOptionId('anime', 9),
      },
    );

    test('are the defaults of Sonarr until changed', () async {
      await addProfile('home');

      final options = await repository.calendarOptions('home');

      expect(options, const CalendarOptions());
      expect(options.showUnmonitored, isFalse);
      expect(options.collapse, isFalse);
      expect(options.showEpisodeInformation, isTrue);
      expect(options.premieresOnly, isFalse);
      expect(options.showNotInLibrary, isFalse);
      expect(options.tags, isEmpty);
    });

    test('keep the choice to show what is not in the library', () async {
      await addProfile('home');
      await addProfile('work');

      await repository.saveCalendarOptions(
        'home',
        const CalendarOptions(showNotInLibrary: true),
      );

      expect(
        (await repository.calendarOptions('home')).showNotInLibrary,
        isTrue,
      );
      expect(
        (await repository.calendarOptions('work')).showNotInLibrary,
        isFalse,
      );
    });

    test('are kept for each profile and go with it', () async {
      await addProfile('home');
      await addProfile('work');

      await repository.saveCalendarOptions('home', chosen);
      await repository.saveCalendarOptions(
        'work',
        const CalendarOptions(collapse: true),
      );

      expect(await repository.calendarOptions('home'), chosen);
      expect(
        await repository.calendarOptions('work'),
        const CalendarOptions(collapse: true),
      );
      await (database.delete(
        database.profiles,
      )..where((row) => row.id.equals('home'))).go();
      expect(await repository.calendarOptions('home'), const CalendarOptions());
      expect(
        await repository.calendarOptions('work'),
        isNot(const CalendarOptions()),
      );
    });

    test('are not a view of any library', () async {
      await addProfile('home');
      await repository.saveCalendarOptions('home', chosen);

      expect(
        await repository.view('home', MediaKind.series),
        const LibraryView(),
      );
      expect(await repository.wantedQuery('home'), const WantedQuery());
    });

    test('are copied with the views, with the instances of the copy', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.saveCalendarOptions('home', chosen);

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {'shows': 'shows-2'},
      );

      expect(
        await repository.calendarOptions('copy'),
        chosen.copyWith(tags: {const InstanceOptionId('shows-2', 3)}),
      );
      expect(await repository.calendarOptions('home'), chosen);
    });

    test('lose the tags of an instance that is removed', () async {
      await addProfile('home');
      await repository.saveCalendarOptions('home', chosen);

      await repository.removeInstanceFromViews('anime');

      expect(
        await repository.calendarOptions('home'),
        chosen.copyWith(tags: {const InstanceOptionId('shows', 3)}),
      );
    });

    test('read what is stored when it is damaged', () async {
      await addProfile('home');
      await repository.saveCalendarOptions('home', chosen);
      await (database.update(database.viewPreferences)).write(
        const ViewPreferencesCompanion(filters: Value('{"collapse":"yes"}')),
      );

      expect(await repository.calendarOptions('home'), const CalendarOptions());
    });
  });

  group('library display options', () {
    openInMemory();

    const large = LibraryDisplay(
      posterSize: PosterSize.large,
      shown: {LibraryDetail.network, LibraryDetail.progress},
    );

    test('are the defaults of each layout until changed', () async {
      await addProfile('home');

      final displays = await repository.libraryDisplays(
        'home',
        MediaKind.series,
      );

      expect(displays, const LibraryDisplays());
      for (final layout in LibraryLayout.values) {
        expect(displays.of(layout), LibraryDisplay.defaultsFor(layout));
      }
    });

    test('are kept for each profile, layout and library', () async {
      await addProfile('home');
      await addProfile('work');

      await repository.saveLibraryDisplays(
        'home',
        MediaKind.series,
        const LibraryDisplays().replacing(LibraryLayout.overview, large),
      );

      final home = await repository.libraryDisplays('home', MediaKind.series);
      expect(home.of(LibraryLayout.overview), large);
      expect(
        home.of(LibraryLayout.grid),
        LibraryDisplay.defaultsFor(LibraryLayout.grid),
      );
      expect(
        await repository.libraryDisplays('work', MediaKind.series),
        const LibraryDisplays(),
      );
      expect(
        await repository.libraryDisplays('home', MediaKind.movie),
        const LibraryDisplays(),
      );
    });

    test('are not a view of any library and keep the view', () async {
      await addProfile('home');
      await repository.saveView(
        'home',
        MediaKind.series,
        const LibraryView(layout: LibraryLayout.overview),
      );
      await repository.saveLibraryDisplays(
        'home',
        MediaKind.series,
        const LibraryDisplays().replacing(LibraryLayout.grid, large),
      );

      expect(
        (await repository.view('home', MediaKind.series)).layout,
        LibraryLayout.overview,
      );
      expect(await repository.wantedQuery('home'), const WantedQuery());
    });

    test('are copied with the views and survive a removed instance', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.saveLibraryDisplays(
        'home',
        MediaKind.series,
        const LibraryDisplays().replacing(LibraryLayout.list, large),
      );

      await repository.removeInstanceFromViews('shows');
      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {'shows': 'shows-2'},
      );

      for (final profile in ['home', 'copy']) {
        expect(
          (await repository.libraryDisplays(
            profile,
            MediaKind.series,
          )).of(LibraryLayout.list),
          large,
        );
      }
    });
  });

  group('release order', () {
    openInMemory();

    test('is none until chosen, and kept for each profile', () async {
      await addProfile('home');
      await addProfile('work');
      expect(await repository.releaseOrder('home'), isNull);

      await repository.saveReleaseOrder(
        'home',
        const LibrarySort(field: 'quality', ascending: false),
      );
      await repository.saveReleaseOrder(
        'work',
        const LibrarySort(field: 'age'),
      );

      expect(
        await repository.releaseOrder('home'),
        const LibrarySort(field: 'quality', ascending: false),
      );
      expect(
        await repository.releaseOrder('work'),
        const LibrarySort(field: 'age'),
      );
    });

    test(
      'does not disturb the views of the libraries or the wanted lists',
      () async {
        await addProfile('home');
        await repository.saveReleaseOrder(
          'home',
          const LibrarySort(field: 'quality'),
        );

        expect(
          await repository.view('home', MediaKind.series),
          const LibraryView(),
        );
        expect(await repository.wantedQuery('home'), const WantedQuery());
      },
    );
  });

  group('wanted lists', () {
    openInMemory();

    test('are in the default order until another is chosen', () async {
      await addProfile('home');

      expect(await repository.wantedQuery('home'), const WantedQuery());
      expect(const WantedQuery().sort, WantedSort.airDate);
      expect(const WantedQuery().ascending, isFalse);
      expect(const WantedQuery().monitored, isTrue);
    });

    test('are left in the order of each profile', () async {
      await addProfile('home');
      await addProfile('work');
      const query = WantedQuery(
        sort: WantedSort.lastSearch,
        ascending: true,
        monitored: false,
      );

      await repository.saveWantedQuery('home', query);
      await repository.saveWantedQuery(
        'work',
        const WantedQuery(sort: WantedSort.title, ascending: true),
      );

      expect(await repository.wantedQuery('home'), query);
      expect(
        await repository.wantedQuery('work'),
        const WantedQuery(sort: WantedSort.title, ascending: true),
      );
    });

    test('keep every order of movies', () async {
      await addProfile('home');
      for (final sort in WantedSort.values) {
        final query = WantedQuery(sort: sort, ascending: true);

        await repository.saveWantedQuery('home', query);

        expect(await repository.wantedQuery('home'), query);
      }
    });

    test(
      'read the order of series, as it was once named, as the title',
      () async {
        await addProfile('home');
        await database
            .into(database.viewPreferences)
            .insert(
              ViewPreferencesCompanion.insert(
                profileId: 'home',
                library: 'wanted',
                layout: 'list',
                sort: '{"field":"series","ascending":true}',
                filters: '{"monitored":false}',
              ),
            );

        expect(
          await repository.wantedQuery('home'),
          const WantedQuery(
            sort: WantedSort.title,
            ascending: true,
            monitored: false,
          ),
        );
      },
    );

    test('are copied with the views of a profile, and go with it', () async {
      await addProfile('home');
      await addProfile('copy');
      const query = WantedQuery(sort: WantedSort.title, monitored: false);
      await repository.saveWantedQuery('home', query);

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {},
      );

      expect(await repository.wantedQuery('copy'), query);
      await (database.delete(
        database.profiles,
      )..where((row) => row.id.equals('copy'))).go();
      expect(await repository.wantedQuery('copy'), const WantedQuery());
    });

    test('use the default for an order that is not known any more', () async {
      await addProfile('home');
      await repository.saveWantedQuery('home', const WantedQuery());
      await (database.update(database.viewPreferences)
            ..where((row) => row.profileId.equals('home')))
          .write(const ViewPreferencesCompanion(sort: Value('{"field":"x"}')));

      expect((await repository.wantedQuery('home')).sort, WantedSort.airDate);
    });

    test('do not disturb the views of the libraries', () async {
      await addProfile('home');
      const own = LibraryView(sort: LibrarySort(field: 'added'));
      await repository.saveView('home', MediaKind.series, own);
      await repository.saveWantedQuery(
        'home',
        const WantedQuery(monitored: false),
      );

      expect(await repository.view('home', MediaKind.series), own);
      expect(
        await repository.view('home', MediaKind.movie),
        const LibraryView(),
      );
    });
  });

  group('the alerts marked as seen', () {
    openInMemory();

    const mark = AlertMark(
      instanceId: 'shows',
      itemId: 4,
      state: 'error/failed/failed',
    );
    const other = AlertMark(
      instanceId: 'films',
      itemId: 9,
      state: 'warning/importBlocked/warning',
    );

    test('are none until some are marked', () async {
      await addProfile('home');

      expect(await repository.seenAlerts('home'), isEmpty);
    });

    test('are kept for each profile', () async {
      await addProfile('home');
      await addProfile('work');
      await repository.saveSeenAlerts('home', {mark, other});
      await repository.saveSeenAlerts('work', {other});

      expect(await repository.seenAlerts('home'), {mark, other});
      expect(await repository.seenAlerts('work'), {other});

      await repository.saveSeenAlerts('home', const {});
      expect(await repository.seenAlerts('home'), isEmpty);
    });

    test('go with the service they were about', () async {
      await addProfile('home');
      await repository.saveSeenAlerts('home', {mark, other});

      await repository.removeInstanceFromViews('shows');

      expect(await repository.seenAlerts('home'), {other});
    });

    test('are not copied to another profile', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.saveSeenAlerts('home', {mark});

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {'shows': 'shows'},
      );

      expect(await repository.seenAlerts('copy'), isEmpty);
      expect(await repository.seenAlerts('home'), {mark});
    });

    test('do not disturb the queue order or the libraries', () async {
      await addProfile('home');
      await repository.saveQueueSort('home', QueueSort.size, ascending: true);
      await repository.saveSeenAlerts('home', {mark});

      expect((await repository.queueSort('home')).sort, QueueSort.size);
      expect(
        await repository.view('home', MediaKind.series),
        const LibraryView(),
      );
      await repository.removeInstanceFromViews('other');
      expect(await repository.seenAlerts('home'), {mark});
    });
  });

  group('home last look', () {
    openInMemory();

    test('is none until Home has been looked at', () async {
      await addProfile('home');

      expect(await repository.homeLastLook('home'), isNull);
    });

    test('is kept to the millisecond for each profile', () async {
      await addProfile('home');
      await addProfile('work');
      final at = DateTime.utc(2026, 12, 28, 18, 30, 15, 123);
      await repository.saveHomeLastLook('home', at);

      expect(await repository.homeLastLook('home'), at);
      expect(await repository.homeLastLook('work'), isNull);

      final later = DateTime.utc(2026, 12, 29, 7);
      await repository.saveHomeLastLook('home', later);
      expect(await repository.homeLastLook('home'), later);
      expect(await repository.homeLastLook('work'), isNull);
    });

    test('is not copied to another profile', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.saveHomeLastLook('home', DateTime.utc(2026, 12, 28));

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {'shows': 'shows'},
      );

      expect(await repository.homeLastLook('copy'), isNull);
      final rows = await (database.select(
        database.viewPreferences,
      )..where((row) => row.profileId.equals('copy'))).get();
      expect(rows, isEmpty);
      expect(await repository.homeLastLook('home'), DateTime.utc(2026, 12, 28));
    });

    test('survives a service being removed and disturbs no library', () async {
      await addProfile('home');
      await repository.saveHomeLastLook('home', DateTime.utc(2026, 12, 28));

      Future<List<ViewPreferenceRow>> rows() => (database.select(
        database.viewPreferences,
      )..where((row) => row.library.equals('home-last-look'))).get();
      final before = await rows();

      await repository.removeInstanceFromViews('shows');

      expect(await rows(), before);
      expect(await repository.homeLastLook('home'), DateTime.utc(2026, 12, 28));
      expect(
        await repository.view('home', MediaKind.series),
        const LibraryView(),
      );
    });

    test('ignores what cannot be read back', () async {
      await addProfile('home');
      await database
          .into(database.viewPreferences)
          .insert(
            ViewPreferencesCompanion.insert(
              profileId: 'home',
              library: 'home-last-look',
              layout: 'grid',
              sort: '{}',
              filters: '{"at":"yesterday"}',
            ),
          );

      expect(await repository.homeLastLook('home'), isNull);
    });
  });

  group('recent searches', () {
    openInMemory();

    test('are none until one is kept', () async {
      await addProfile('home');

      expect(await repository.recentSearches('home'), isEmpty);
    });

    test('are kept as typed, in order, for each profile', () async {
      await addProfile('home');
      await addProfile('work');
      await repository.saveRecentSearches('home', ['tvdb:123', 'Alien']);
      await repository.saveRecentSearches('work', ['heat']);

      expect(await repository.recentSearches('home'), ['tvdb:123', 'Alien']);
      expect(await repository.recentSearches('work'), ['heat']);

      await repository.saveRecentSearches('home', const []);
      expect(await repository.recentSearches('home'), isEmpty);
      expect(await repository.recentSearches('work'), ['heat']);
    });

    test('are not copied to another profile', () async {
      await addProfile('home');
      await addProfile('copy');
      await repository.saveRecentSearches('home', ['alien']);

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {'shows': 'shows'},
      );

      expect(await repository.recentSearches('copy'), isEmpty);
      final rows = await (database.select(
        database.viewPreferences,
      )..where((row) => row.profileId.equals('copy'))).get();
      expect(rows, isEmpty);
      expect(await repository.recentSearches('home'), ['alien']);
    });

    test('survive a service being removed and disturb no library', () async {
      await addProfile('home');
      await repository.saveRecentSearches('home', ['alien']);

      Future<List<ViewPreferenceRow>> rows() => (database.select(
        database.viewPreferences,
      )..where((row) => row.library.equals('recent-searches'))).get();
      final before = await rows();

      await repository.removeInstanceFromViews('shows');

      expect(await rows(), before);
      expect(await repository.recentSearches('home'), ['alien']);
      expect(
        await repository.view('home', MediaKind.series),
        const LibraryView(),
      );
    });

    test('ignore what cannot be read back', () async {
      await addProfile('home');
      await database
          .into(database.viewPreferences)
          .insert(
            ViewPreferencesCompanion.insert(
              profileId: 'home',
              library: 'recent-searches',
              layout: 'grid',
              sort: '{}',
              filters: '{"terms":["alien",3,"  ",null,"heat"]}',
            ),
          );

      expect(await repository.recentSearches('home'), ['alien', 'heat']);
    });
  });

  group('the queue order', () {
    openInMemory();

    test('is newest added first until another is chosen', () async {
      await addProfile('home');

      expect(await repository.queueSort('home'), (
        sort: QueueSort.added,
        ascending: false,
      ));
    });

    test('is left for each profile and copied with its views', () async {
      await addProfile('home');
      await addProfile('work');
      await addProfile('copy');
      await repository.saveQueueSort('home', QueueSort.size, ascending: true);
      await repository.saveQueueSort(
        'work',
        QueueSort.series,
        ascending: false,
      );

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {},
      );

      expect(await repository.queueSort('home'), (
        sort: QueueSort.size,
        ascending: true,
      ));
      expect(await repository.queueSort('work'), (
        sort: QueueSort.series,
        ascending: false,
      ));
      expect(await repository.queueSort('copy'), (
        sort: QueueSort.size,
        ascending: true,
      ));
    });

    test('uses the default for an order that is not known any more', () async {
      await addProfile('home');
      await repository.saveQueueSort('home', QueueSort.size, ascending: true);
      await (database.update(database.viewPreferences)
            ..where((row) => row.profileId.equals('home')))
          .write(const ViewPreferencesCompanion(sort: Value('{"field":"x"}')));

      expect((await repository.queueSort('home')).sort, QueueSort.added);
    });

    test('does not disturb the wanted view or the libraries', () async {
      await addProfile('home');
      await repository.saveWantedQuery(
        'home',
        const WantedQuery(sort: WantedSort.title),
      );
      await repository.saveQueueSort('home', QueueSort.title, ascending: true);

      expect(
        await repository.wantedQuery('home'),
        const WantedQuery(sort: WantedSort.title),
      );
      expect(
        await repository.view('home', MediaKind.series),
        const LibraryView(),
      );
    });
  });
}
