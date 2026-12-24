import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/src/screens/series_header_parts.dart';

Series _series(ItemState state, {DateTime? nextAiring}) => Series(
  ref: const ItemRef(instanceId: 'a', kind: MediaKind.series, remoteId: 1),
  title: 'Show',
  sortTitle: 'show',
  monitored: true,
  state: state,
  nextAiring: nextAiring,
);

void main() {
  final now = DateTime(2026, 12, 23, 14);

  test('a series with episodes to find offers the search', () {
    for (final state in [
      ItemState.missing,
      ItemState.partial,
      ItemState.unmonitored,
      ItemState.needsAttention,
    ]) {
      expect(
        seriesPrimaryOf(_series(state), canSearch: true, now: now),
        SeriesPrimary.search,
        reason: '$state',
      );
    }
  });

  test('with no search command there is no primary action to find it', () {
    expect(
      seriesPrimaryOf(_series(ItemState.missing), canSearch: false, now: now),
      isNull,
    );
  });

  test('downloading, available and unreleased are words, not a search', () {
    expect(
      seriesPrimaryOf(
        _series(ItemState.downloading),
        canSearch: true,
        now: now,
      ),
      SeriesPrimary.downloading,
    );
    expect(
      seriesPrimaryOf(_series(ItemState.downloaded), canSearch: true, now: now),
      SeriesPrimary.available,
    );
    expect(
      seriesPrimaryOf(_series(ItemState.unreleased), canSearch: true, now: now),
      SeriesPrimary.unreleased,
    );
  });

  test('an episode later today says it airs tonight, one already past or '
      'on another day does not', () {
    final tonight = DateTime(2026, 12, 23, 20, 30);
    expect(
      seriesPrimaryOf(
        _series(ItemState.downloaded, nextAiring: tonight),
        canSearch: true,
        now: now,
      ),
      SeriesPrimary.airsTonight,
    );
    expect(
      seriesPrimaryOf(
        _series(ItemState.downloaded, nextAiring: DateTime(2026, 12, 23, 9)),
        canSearch: true,
        now: now,
      ),
      SeriesPrimary.available,
    );
    expect(
      seriesPrimaryOf(
        _series(ItemState.downloaded, nextAiring: DateTime(2026, 12, 24, 20)),
        canSearch: true,
        now: now,
      ),
      SeriesPrimary.available,
    );
  });

  test('tonight does not hide a download or a missing episode', () {
    final tonight = DateTime(2026, 12, 23, 20, 30);
    expect(
      seriesPrimaryOf(
        _series(ItemState.downloading, nextAiring: tonight),
        canSearch: true,
        now: now,
      ),
      SeriesPrimary.downloading,
    );
    expect(
      seriesPrimaryOf(
        _series(ItemState.missing, nextAiring: tonight),
        canSearch: true,
        now: now,
      ),
      SeriesPrimary.search,
    );
  });
}
