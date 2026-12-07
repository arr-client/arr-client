import 'package:core/core.dart';
import 'package:core/src/storage/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

const _anime = SavedFilter(
  name: 'Anime missing',
  filters: LibraryFilters(
    states: {ItemState.missing},
    monitored: true,
    quick: 'continuing',
    facets: {
      'seriesType': {'anime'},
      'network': {'Crunchyroll', 'AMC'},
    },
  ),
);

void main() {
  late AppDatabase database;
  late PreferencesRepository repository;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    repository = PreferencesRepository(database);
    await database
        .into(database.profiles)
        .insert(ProfilesCompanion.insert(id: 'home', name: 'home'));
    await database
        .into(database.profiles)
        .insert(ProfilesCompanion.insert(id: 'work', name: 'work'));
  });
  tearDown(() => database.close());

  group('SavedFilter', () {
    test('it survives a round trip through json', () {
      expect(SavedFilter.fromJson(_anime.toJson()), _anime);
    });

    test('a nameless or malformed entry is dropped', () {
      expect(SavedFilter.fromJson({'name': ' '}), isNull);
      expect(SavedFilter.fromJson('text'), isNull);
      expect(SavedFilter.fromJson({'name': 5}), isNull);
    });

    test('an unknown state is ignored and the rest is kept', () {
      final read = SavedFilter.fromJson({
        'name': 'x',
        'states': ['missing', 'nonsense'],
        'monitored': 'maybe',
        'facets': {
          'genre': ['Drama', ''],
          'network': <Object?>[],
        },
      })!;
      expect(read.filters.states, {ItemState.missing});
      expect(read.filters.monitored, isNull);
      expect(read.filters.facets, {
        'genre': {'Drama'},
      });
    });

    test('applying it keeps the text and drops the profile and tag picks', () {
      final current = LibraryFilters(
        text: 'dark',
        qualityProfiles: {InstanceOptionId('a', 1)},
        tags: {InstanceOptionId('a', 2)},
        facets: {
          'genre': {'Comedy'},
        },
      );
      final applied = _anime.appliedTo(current);
      expect(applied.text, 'dark');
      expect(applied.qualityProfiles, isEmpty);
      expect(applied.tags, isEmpty);
      expect(applied.facets, _anime.filters.facets);
      expect(applied.quick, 'continuing');
      expect(applied.monitored, isTrue);
    });

    test('toggling applies it when off and clears it when on', () {
      const text = LibraryFilters(text: 'dark');
      final on = _anime.toggledOn(text);
      expect(on.facets, _anime.filters.facets);
      expect(_anime.isOn(on), isTrue);
      expect(_anime.isOn(text), isFalse);
      final off = _anime.toggledOn(on);
      expect(off, text);
      expect(_anime.isOn(on.withFacet('genre', {'Drama'})), isFalse);
    });

    test('it needs a state, monitoring, quick filter or facet to be kept', () {
      expect(_anime.hasCriteria, isTrue);
      expect(
        const SavedFilter(name: 'x', filters: LibraryFilters()).hasCriteria,
        isFalse,
      );
      expect(
        const SavedFilter(
          name: 'x',
          filters: LibraryFilters(text: 'dark'),
        ).hasCriteria,
        isFalse,
      );
      expect(
        const SavedFilter(
          name: 'x',
          filters: LibraryFilters(monitored: false),
        ).hasCriteria,
        isTrue,
      );
    });
  });

  group('SavedFilters', () {
    test('saving under a name already used replaces it in place', () {
      const other = SavedFilter(
        name: 'Other',
        filters: LibraryFilters(monitored: true),
      );
      const changed = SavedFilter(
        name: 'anime MISSING',
        filters: LibraryFilters(monitored: false),
      );
      final list = const SavedFilters().saving(_anime).saving(other);
      final replaced = list.saving(changed);
      expect(replaced.items, [changed, other]);
    });

    test('removing deletes one by name', () {
      final list = const SavedFilters().saving(_anime);
      expect(list.removing('Anime missing').isEmpty, isTrue);
      expect(list.removing('Nope'), list);
    });
  });

  group('the saved filters of a profile', () {
    test('are kept per profile and per library', () async {
      await repository.saveSavedFilters(
        'home',
        MediaKind.series,
        const SavedFilters([_anime]),
      );

      expect((await repository.savedFilters('home', MediaKind.series)).items, [
        _anime,
      ]);
      expect(
        (await repository.savedFilters('work', MediaKind.series)).isEmpty,
        isTrue,
      );
      expect(
        (await repository.savedFilters('home', MediaKind.movie)).isEmpty,
        isTrue,
      );
    });

    test('do not disturb the saved view of the library', () async {
      await repository.saveView(
        'home',
        MediaKind.series,
        const LibraryView(filters: LibraryFilters(monitored: true)),
      );
      await repository.saveSavedFilters(
        'home',
        MediaKind.series,
        const SavedFilters([_anime]),
      );

      final view = await repository.view('home', MediaKind.series);
      expect(view.filters, const LibraryFilters(monitored: true));
    });

    test('are copied with a copied profile', () async {
      await repository.saveSavedFilters(
        'home',
        MediaKind.series,
        const SavedFilters([_anime]),
      );

      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'work',
        instanceIds: const {},
      );

      expect((await repository.savedFilters('work', MediaKind.series)).items, [
        _anime,
      ]);
    });

    test('stay when an instance is removed', () async {
      await repository.saveSavedFilters(
        'home',
        MediaKind.series,
        const SavedFilters([_anime]),
      );

      await repository.removeInstanceFromViews('gone');

      expect((await repository.savedFilters('home', MediaKind.series)).items, [
        _anime,
      ]);
    });
  });

  group('the root folder of a title', () {
    LibraryItem at(String? path) => Series(
      ref: const ItemRef(instanceId: 'a', kind: MediaKind.series, remoteId: 1),
      title: 'T',
      sortTitle: 't',
      monitored: true,
      state: ItemState.missing,
      path: path,
    );

    test('is the folder that holds the title folder', () {
      expect(at('/tv/Show (2000)').rootFolder, '/tv');
      expect(at('/mnt/media/tv/Show/').rootFolder, '/mnt/media/tv');
      expect(at(r'D:\TV\Show').rootFolder, r'D:\TV');
      expect(at('/Show').rootFolder, '/');
    });

    test('is nothing without a path', () {
      expect(at(null).rootFolder, isNull);
      expect(at('Show').rootFolder, isNull);
    });
  });
}
