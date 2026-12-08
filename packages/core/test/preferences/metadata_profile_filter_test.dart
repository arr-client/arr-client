import 'package:core/core.dart';
import 'package:core/src/storage/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

LibraryFilters _profiles(Set<String> values) =>
    LibraryFilters(facets: {facetMetadataProfile: values});

void main() {
  test('a value names the server and the profile', () {
    final value = const InstanceOptionId('a', 2).facetValue;

    expect(
      InstanceOptionId.ofFacetValue(value),
      const InstanceOptionId('a', 2),
    );
    expect(facetInstance(facetMetadataProfile, value), 'a');
    expect(facetInstance(facetGenre, value), isNull);
    for (final other in ['2', '@a', '2@', 'x@a', '']) {
      expect(InstanceOptionId.ofFacetValue(other), isNull, reason: other);
    }
  });

  test('a bare id of an older version stands for that id on any server', () {
    expect(facetValueCovers(facetMetadataProfile, '2', '2@a'), isTrue);
    expect(facetValueCovers(facetMetadataProfile, '2', '2@b'), isTrue);
    expect(facetValueCovers(facetMetadataProfile, '2', '1@a'), isFalse);
    expect(facetValueCovers(facetMetadataProfile, '2@a', '2@b'), isFalse);
    expect(facetValueCovers(facetGenre, '2', '2@a'), isFalse);
    expect(facetValueCovers(facetMetadataProfile, 'x', 'y'), isFalse);
  });

  test('mapping the servers moves or drops their profiles only', () {
    final filters = LibraryFilters(
      facets: {
        facetMetadataProfile: {'1@a', '1@b', '3'},
        facetGenre: {'Rock'},
      },
    );

    final mapped = filters.mapInstances((id) => id == 'a' ? 'c' : null);

    expect(mapped.facets, {
      facetMetadataProfile: {'1@c', '3'},
      facetGenre: {'Rock'},
    });
    expect(_profiles({'1@b'}).mapInstances((_) => null).facets, isEmpty);
  });

  group('the saved filters', () {
    late AppDatabase database;
    late PreferencesRepository repository;

    setUp(() async {
      database = AppDatabase(NativeDatabase.memory());
      repository = PreferencesRepository(database);
      for (final id in ['home', 'copy']) {
        await database
            .into(database.profiles)
            .insert(ProfilesCompanion.insert(id: id, name: id));
      }
      await repository.saveSavedFilters(
        'home',
        MediaKind.artist,
        SavedFilters([
          SavedFilter(name: 'both', filters: _profiles({'1@a', '2@b'})),
          SavedFilter(name: 'one', filters: _profiles({'1@a'})),
          SavedFilter(name: 'old', filters: _profiles({'1'})),
        ]),
      );
    });
    tearDown(() => database.close());

    Future<Map<String, Set<String>?>> read(String profile) async => {
      for (final item in (await repository.savedFilters(
        profile,
        MediaKind.artist,
      )).items)
        item.name: item.filters.facets[facetMetadataProfile],
    };

    test('follow the servers of a copied profile', () async {
      await repository.copyViews(
        fromProfileId: 'home',
        toProfileId: 'copy',
        instanceIds: const {'a': 'c', 'b': 'd'},
      );

      expect(await read('copy'), {
        'both': {'1@c', '2@d'},
        'one': {'1@c'},
        'old': {'1'},
      });
    });

    test('lose a removed server and a filter left with nothing', () async {
      await repository.removeInstanceFromViews('a');

      expect(await read('home'), {
        'both': {'2@b'},
        'old': {'1'},
      });
    });
  });
}
