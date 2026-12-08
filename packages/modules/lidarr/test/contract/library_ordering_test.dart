import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

DateTime? _date(Object? text) =>
    text is String ? DateTime.parse(text).toUtc() : null;

Map<String, Object?> _stats(Map<String, Object?> record) =>
    record['statistics']! as Map<String, Object?>;

Map<String, Object?>? _album(Map<String, Object?> record, String field) =>
    record[field] as Map<String, Object?>?;

void main() {
  late Harness harness;
  late LibraryOrdering ordering;
  late Map<int, Artist> artists;

  const names = LibraryNames(
    profiles: {4: 'Lossless', 1: 'Any'},
    metadataProfiles: {1: 'Standard'},
    tags: {1: 'kids'},
  );

  setUp(() async {
    harness = Harness();
    ordering = harness.library as LibraryOrdering;
    artists = {
      for (final item in await ok(harness.library.list()))
        item.ref.remoteId: item as Artist,
    };
  });

  test('it offers the sort keys, quick filters and facets of Lidarr', () {
    expect(ordering.sortFields, [
      'title',
      'monitoredStatus',
      'qualityProfile',
      'metadataProfile',
      'lastAlbum',
      'nextAlbum',
      'added',
      'albums',
      'tracks',
      'trackProgress',
      'size',
      'path',
      'tags',
    ]);
    expect(ordering.quickFilters, ['missing', 'continuing', 'ended']);
    expect(ordering.facetFields, [
      facetArtistType,
      facetGenre,
      facetMetadataProfile,
    ]);
  });

  test('the artist carries what the library reads', () {
    for (final MapEntry(key: id, value: artist) in artists.entries) {
      final record = byId(harness.server.artists, id);
      final stats = _stats(record);
      expect(
        artist.status,
        SeriesStatus.values.byName(record['status']! as String),
      );
      expect(artist.artistType, record['artistType']);
      expect(artist.genres, record['genres']);
      expect(artist.albumCount, stats['albumCount']);
      expect(artist.trackFileCount, stats['trackFileCount']);
      expect(artist.trackCount, stats['trackCount']);
      expect(artist.totalTrackCount, stats['totalTrackCount']);
      expect(
        artist.nextAlbum,
        _date(_album(record, 'nextAlbum')?['releaseDate']),
      );
      expect(
        artist.lastAlbum,
        _date(_album(record, 'lastAlbum')?['releaseDate']),
      );
    }
  });

  test('an artist whose status is missing or new reads unknown', () async {
    harness.server.artists[0]['status'] = 'deleted';
    final read = await ok(harness.library.list());
    expect(
      read.whereType<Artist>().firstWhere((a) => a.ref.remoteId == 1).status,
      SeriesStatus.unknown,
    );
  });

  test('the facts are the recorded values', () {
    final first = artists[1]!;
    final second = artists[2]!;
    expect(
      ordering.fact('monitoredStatus', first, names),
      isA<StatusFact>()
          .having((fact) => fact.monitored, 'monitored', isTrue)
          .having((fact) => fact.continuing, 'continuing', isTrue),
    );
    expect(
      ordering.fact('monitoredStatus', second, names),
      isA<StatusFact>().having((fact) => fact.monitored, 'monitored', isFalse),
    );
    expect(ordering.fact('qualityProfile', first, names)?.key, 'lossless');
    expect(ordering.fact('metadataProfile', first, names)?.key, 'standard');
    expect(ordering.fact('albums', first, names)?.key, 3);
    expect(ordering.fact('albums', second, names)?.key, 5);
    expect(ordering.fact('tracks', first, names)?.key, 46);
    expect(
      ordering.fact('trackProgress', first, names),
      isA<ProgressFact>()
          .having((fact) => fact.files, 'files', 15)
          .having((fact) => fact.episodes, 'tracks', 46),
    );
    expect(ordering.fact('path', first, names)?.key, first.path!.toLowerCase());
    expect(ordering.fact('tags', first, names)?.key, 'kids');
    expect(ordering.fact('tags', second, names), isNull);
    expect(ordering.fact('lastAlbum', first, names), isA<DateFact>());
    expect(ordering.fact('nextAlbum', first, names), isNull);
    expect(
      ordering.fact('qualityProfile', first, const LibraryNames()),
      isNull,
    );
    expect(ordering.fact('title', first, names), isNull);
  });

  test('the quick filters follow the statistics and the status', () {
    final first = artists[1]!;
    final second = artists[2]!;
    expect(ordering.matches('continuing', first), isTrue);
    expect(ordering.matches('ended', first), isFalse);
    expect(ordering.matches('missing', first), isTrue);
    expect(ordering.matches('missing', second), isFalse);
    expect(ordering.matches('anything', first), isTrue);
  });

  test('an ended artist matches ended, not continuing', () async {
    harness.server.artists[0]['status'] = 'ended';
    final read = await ok(harness.library.list());
    final ended = read.whereType<Artist>().firstWhere(
      (artist) => artist.ref.remoteId == 1,
    );
    expect(ordering.matches('ended', ended), isTrue);
    expect(ordering.matches('continuing', ended), isFalse);
  });

  test('the facets name the type, the genres and the metadata profile', () {
    final first = artists[1]!;
    expect(ordering.facet(facetArtistType, first), {'Group'});
    expect(ordering.facet(facetGenre, first), {first.genres.single});
    expect(ordering.facet(facetMetadataProfile, first), {
      InstanceOptionId(
        first.ref.instanceId,
        first.metadataProfileId!,
      ).facetValue,
    });
    expect(ordering.facet(facetStatus, first), isEmpty);
  });

  test('an artist without the values has no facets and no facts', () {
    final bare = Artist(
      ref: artistRef(9),
      title: 'x',
      sortTitle: 'x',
      monitored: false,
      state: ItemState.unmonitored,
    );
    expect(ordering.facet(facetArtistType, bare), isEmpty);
    expect(ordering.facet(facetGenre, bare), isEmpty);
    expect(ordering.facet(facetMetadataProfile, bare), isEmpty);
    expect(ordering.fact('lastAlbum', bare, names), isNull);
    expect(ordering.fact('path', bare, names), isNull);
  });
}
