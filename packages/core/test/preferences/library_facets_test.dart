import 'package:core/core.dart';
import 'package:core/src/preferences/preferences_json.dart';
import 'package:core/src/storage/database.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

const _filters = LibraryFilters(
  facets: {
    'network': {'HBO', 'AMC'},
    'genre': {'Drama'},
  },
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
  });
  tearDown(() => database.close());

  test('facet filters survive the saved view of a profile', () async {
    await repository.saveView(
      'home',
      MediaKind.series,
      const LibraryView(filters: _filters),
    );

    final read = await repository.view('home', MediaKind.series);
    expect(read.filters, _filters);
    expect(read.filters.facets['network'], {'HBO', 'AMC'});
  });

  test('a view saved before facets existed reads with none', () async {
    await database
        .into(database.viewPreferences)
        .insert(
          ViewPreferencesCompanion.insert(
            profileId: 'home',
            library: 'series',
            layout: 'grid',
            sort: '{}',
            filters: '{"text":"a","states":["missing"],"monitored":null}',
          ),
        );

    final read = await repository.view('home', MediaKind.series);
    expect(read.filters.facets, isEmpty);
    expect(read.filters.states, {ItemState.missing});
  });

  test('a damaged facets entry reads as none', () {
    for (final json in [
      <String, Object?>{'facets': 7},
      <String, Object?>{
        'facets': {'network': 4, 'genre': <Object?>[]},
      },
    ]) {
      expect(filtersFromJson(json).facets, isEmpty);
    }
    expect(
      filtersFromJson({
        'facets': {
          'network': ['HBO', 3, ''],
        },
      }).facets,
      {
        'network': {'HBO'},
      },
    );
  });

  test('facets are written sorted and only when set', () {
    expect(
      filtersToJson(const LibraryFilters()).containsKey('facets'),
      isFalse,
    );
    expect(filtersToJson(_filters)['facets'], {
      'network': ['AMC', 'HBO'],
      'genre': ['Drama'],
    });
  });

  test('facets count in equality and survive the other copies', () {
    expect(_filters, isNot(const LibraryFilters()));
    expect(
      _filters,
      const LibraryFilters(
        facets: {
          'genre': {'Drama'},
          'network': {'AMC', 'HBO'},
        },
      ),
    );
    expect(_filters.withoutQuick().facets, _filters.facets);
    expect(_filters.withoutUnresolved(const {}).facets, _filters.facets);
    expect(
      LibraryView(filters: _filters).mapInstances((id) => id).filters.facets,
      _filters.facets,
    );
  });

  test('withFacet sets, replaces and removes one field', () {
    final one = const LibraryFilters().withFacet('network', {'HBO'});
    expect(one.facets, {
      'network': {'HBO'},
    });
    expect(one.withFacet('genre', {'Drama'}).facets.keys, ['network', 'genre']);
    expect(one.withoutFacet('network'), const LibraryFilters());
  });
}
