import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2026, 6, 1, 12);
final _past = DateTime.utc(2026, 5, 1);
final _future = DateTime.utc(2026, 7, 1);

Episode _episode({
  required ItemState state,
  required bool grabbed,
  required bool hasFile,
  required DateTime? aired,
  required bool monitored,
}) => Episode(
  ref: const ItemRef(instanceId: 'i', kind: MediaKind.episode, remoteId: 1),
  title: 'T',
  sortTitle: 'T',
  monitored: monitored,
  state: state,
  seasonNumber: 1,
  episodeNumber: 1,
  hasFile: hasFile,
  grabbed: grabbed,
  airDateUtc: aired,
);

EpisodeRowStatus _expected({
  required bool queued,
  required bool grabbed,
  required bool hasFile,
  required DateTime? aired,
  required bool monitored,
}) {
  final rules = <(bool, EpisodeRowStatus)>[
    (queued, EpisodeRowStatus.queued),
    (grabbed, EpisodeRowStatus.grabbed),
    (hasFile, EpisodeRowStatus.downloaded),
    (aired == null, EpisodeRowStatus.toBeAnnounced),
    (!monitored, EpisodeRowStatus.unmonitored),
    (aired != null && !aired.isAfter(_now), EpisodeRowStatus.missing),
  ];
  return rules.where((rule) => rule.$1).firstOrNull?.$2 ??
      EpisodeRowStatus.unaired;
}

void main() {
  test('every combination follows the precedence of Sonarr', () {
    var combinations = 0;
    for (final state in [
      ItemState.downloading,
      ItemState.needsAttention,
      ItemState.missing,
    ]) {
      for (final grabbed in [true, false]) {
        for (final hasFile in [true, false]) {
          for (final aired in [null, _past, _future]) {
            for (final monitored in [true, false]) {
              final episode = _episode(
                state: state,
                grabbed: grabbed,
                hasFile: hasFile,
                aired: aired,
                monitored: monitored,
              );

              expect(
                EpisodeRowStatus.of(episode, now: _now),
                _expected(
                  queued: state != ItemState.missing,
                  grabbed: grabbed,
                  hasFile: hasFile,
                  aired: aired,
                  monitored: monitored,
                ),
                reason: '$state $grabbed $hasFile $aired $monitored',
              );
              combinations++;
            }
          }
        }
      }
    }
    expect(combinations, 72);
  });

  test('each status is reached by one episode', () {
    EpisodeRowStatus of({
      ItemState state = ItemState.missing,
      bool grabbed = false,
      bool hasFile = false,
      DateTime? aired,
      bool monitored = true,
    }) => EpisodeRowStatus.of(
      _episode(
        state: state,
        grabbed: grabbed,
        hasFile: hasFile,
        aired: aired,
        monitored: monitored,
      ),
      now: _now,
    );

    expect(of(state: ItemState.downloading), EpisodeRowStatus.queued);
    expect(of(grabbed: true), EpisodeRowStatus.grabbed);
    expect(of(hasFile: true), EpisodeRowStatus.downloaded);
    expect(of(), EpisodeRowStatus.toBeAnnounced);
    expect(of(aired: _past, monitored: false), EpisodeRowStatus.unmonitored);
    expect(of(aired: _past), EpisodeRowStatus.missing);
    expect(of(aired: _future), EpisodeRowStatus.unaired);
  });

  test('an episode airing this very instant has aired', () {
    final episode = _episode(
      state: ItemState.missing,
      grabbed: false,
      hasFile: false,
      aired: _now,
      monitored: true,
    );

    expect(EpisodeRowStatus.of(episode, now: _now), EpisodeRowStatus.missing);
  });

  test('every status has a tone of the shared state colours', () {
    expect(EpisodeRowStatus.queued.tone, ItemState.downloading);
    expect(EpisodeRowStatus.grabbed.tone, ItemState.downloading);
    expect(EpisodeRowStatus.downloaded.tone, ItemState.downloaded);
    expect(EpisodeRowStatus.toBeAnnounced.tone, ItemState.unreleased);
    expect(EpisodeRowStatus.unaired.tone, ItemState.unreleased);
    expect(EpisodeRowStatus.unmonitored.tone, ItemState.unmonitored);
    expect(EpisodeRowStatus.missing.tone, ItemState.missing);
  });
}
