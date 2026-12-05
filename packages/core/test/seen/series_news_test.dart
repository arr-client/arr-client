import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2026, 12, 5, 12);

const _ref = ItemRef(instanceId: 'shows', kind: MediaKind.series, remoteId: 1);

Series _series({
  required int files,
  ItemState state = ItemState.downloaded,
  DateTime? added,
}) => Series(
  ref: _ref,
  title: 'Harbour Lights',
  sortTitle: 'harbour lights',
  monitored: true,
  state: state,
  episodeFileCount: files,
  addedAt: added,
);

Episode _episode(int id, {DateTime? addedAt, bool hasFile = true}) => Episode(
  ref: ItemRef(instanceId: 'shows', kind: MediaKind.episode, remoteId: id),
  title: 'Episode $id',
  sortTitle: '$id',
  monitored: true,
  state: hasFile ? ItemState.downloaded : ItemState.missing,
  seasonNumber: 1,
  episodeNumber: id,
  hasFile: hasFile,
  file: hasFile
      ? MediaFile(id: id, path: '/tv/$id.mkv', size: 1, addedAt: addedAt)
      : null,
);

SeenMark _seen(int files, {Duration ago = const Duration(days: 30)}) =>
    SeenMark(seenAt: _now.subtract(ago), fileCount: files);

int _count(Series series, SeenMark? seen) =>
    newEpisodeCount(series, seen, now: _now);

void main() {
  group('the count of new episodes of a series', () {
    test('is the files it gained since it was last seen', () {
      expect(_count(_series(files: 12), _seen(10)), 2);
      expect(_count(_series(files: 11), _seen(10)), 1);
    });

    test('is none when nothing arrived', () {
      expect(_count(_series(files: 10), _seen(10)), 0);
    });

    test('is none when files were removed, and counts again from there', () {
      expect(_count(_series(files: 8), _seen(10)), 0);
      expect(_count(_series(files: 9), _seen(8)), 1);
    });

    test('is every file of a series added this week and never opened', () {
      final added = _now.subtract(const Duration(days: 2));

      expect(_count(_series(files: 3, added: added), null), 3);
    });

    test('is none for a series added long ago and never opened', () {
      final added = _now.subtract(const Duration(days: 40));

      expect(_count(_series(files: 3, added: added), null), 0);
    });

    test('is none for a series added today that has no file yet', () {
      expect(_count(_series(files: 0, added: _now), null), 0);
    });

    test('is none for a series that was never opened and has no date', () {
      expect(_count(_series(files: 3), null), 0);
    });

    test(
      'a series added just inside the window is new, just outside is not',
      () {
        final inside = _now.subtract(
          unopenedWindow - const Duration(minutes: 1),
        );
        final outside = _now.subtract(unopenedWindow);

        expect(_count(_series(files: 1, added: inside), null), 1);
        expect(_count(_series(files: 1, added: outside), null), 0);
      },
    );

    test('once opened, the date added no longer matters', () {
      final added = _now.subtract(const Duration(days: 1));

      expect(_count(_series(files: 3, added: added), _seen(3)), 0);
    });
  });

  group('the news of a series', () {
    SeriesNews news(Series series, SeenMark? seen) =>
        SeriesNews.of(series, seen, now: _now);

    test('is caught up when downloaded and nothing is new', () {
      expect(
        news(_series(files: 10), _seen(10)),
        const SeriesNews(newCount: 0, caughtUp: true),
      );
    });

    test('is new but not caught up when downloaded with new files', () {
      expect(
        news(_series(files: 12), _seen(10)),
        const SeriesNews(newCount: 2, caughtUp: false),
      );
    });

    for (final state in ItemState.values.where(
      (state) => state != ItemState.downloaded,
    )) {
      test('is never caught up while ${state.name}', () {
        expect(
          news(_series(files: 10, state: state), _seen(10)).caughtUp,
          isFalse,
        );
      });
    }

    test('keeps missing episodes missing whatever was seen', () {
      final result = news(
        _series(files: 12, state: ItemState.missing),
        _seen(10),
      );

      expect(result.newCount, 2);
      expect(result.hasNew, isTrue);
      expect(result.caughtUp, isFalse);
    });

    test(
      'a series never opened and added long ago is caught up if downloaded',
      () {
        final added = _now.subtract(const Duration(days: 400));

        expect(news(_series(files: 10, added: added), null).caughtUp, isTrue);
      },
    );
  });

  group('the new episodes of a season list', () {
    final early = DateTime.utc(2026, 11, 1);
    final middle = DateTime.utc(2026, 11, 20);
    final late = DateTime.utc(2026, 12, 4);

    test('are the files added last, as many as the count says', () {
      final episodes = [
        _episode(1, addedAt: middle),
        _episode(2, addedAt: late),
        _episode(3, addedAt: early),
        _episode(4, addedAt: DateTime.utc(2026, 12, 3)),
      ];

      expect(newEpisodes(episodes, 2).map((ref) => ref.remoteId), {2, 4});
      expect(newEpisodes(episodes, 1).map((ref) => ref.remoteId), {2});
    });

    test('are none for a count of zero', () {
      expect(newEpisodes([_episode(1, addedAt: late)], 0), isEmpty);
    });

    test('never include an episode without a file', () {
      final episodes = [
        _episode(1, hasFile: false),
        _episode(2, addedAt: early),
      ];

      expect(newEpisodes(episodes, 5).map((ref) => ref.remoteId), {2});
    });

    test('rank a file of unknown date after every dated one', () {
      final episodes = [_episode(1), _episode(2, addedAt: early)];

      expect(newEpisodes(episodes, 1).map((ref) => ref.remoteId), {2});
      expect(newEpisodes(episodes, 2).map((ref) => ref.remoteId), {1, 2});
    });
  });
}
