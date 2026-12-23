import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/src/screens/movie_detail_header.dart';

Movie _movie(ItemState state) => Movie(
  ref: const ItemRef(instanceId: 'a', kind: MediaKind.movie, remoteId: 1),
  title: 'Film',
  sortTitle: 'film',
  monitored: true,
  state: state,
);

void main() {
  test('a movie with no file offers the search', () {
    for (final state in [
      ItemState.missing,
      ItemState.partial,
      ItemState.unmonitored,
      ItemState.needsAttention,
    ]) {
      expect(
        moviePrimaryOf(_movie(state), canSearch: true),
        MoviePrimary.search,
        reason: '$state',
      );
    }
  });

  test('with no search command nothing is offered to find it', () {
    expect(moviePrimaryOf(_movie(ItemState.missing), canSearch: false), isNull);
  });

  test('downloading, available and unreleased are words, not a search', () {
    expect(
      moviePrimaryOf(_movie(ItemState.downloading), canSearch: true),
      MoviePrimary.downloading,
    );
    expect(
      moviePrimaryOf(_movie(ItemState.downloaded), canSearch: true),
      MoviePrimary.available,
    );
    expect(
      moviePrimaryOf(_movie(ItemState.unreleased), canSearch: true),
      MoviePrimary.unreleased,
    );
  });
}
