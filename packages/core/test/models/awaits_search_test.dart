import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

const _ref = ItemRef(instanceId: 'i', kind: MediaKind.movie, remoteId: 1);

MediaFile _file({required bool below}) =>
    MediaFile(id: 1, path: '/file', size: 1, qualityCutoffNotMet: below);

Movie _movie({
  required ItemState state,
  bool monitored = true,
  MediaFile? file,
}) => Movie(
  ref: _ref,
  title: 'T',
  sortTitle: 'T',
  monitored: monitored,
  state: state,
  hasFile: file != null,
  file: file,
);

Episode _episode({
  required ItemState state,
  bool monitored = true,
  MediaFile? file,
}) => Episode(
  ref: _ref,
  title: 'T',
  sortTitle: 'T',
  monitored: monitored,
  state: state,
  seasonNumber: 1,
  episodeNumber: 1,
  hasFile: file != null,
  file: file,
);

void main() {
  group('a movie awaits a search', () {
    test('when it is missing', () {
      expect(_movie(state: ItemState.missing).awaitsSearch, isTrue);
    });

    test('when its file is below the cutoff', () {
      expect(
        _movie(
          state: ItemState.downloaded,
          file: _file(below: true),
        ).awaitsSearch,
        isTrue,
      );
    });

    test('not when its file meets the cutoff', () {
      expect(
        _movie(
          state: ItemState.downloaded,
          file: _file(below: false),
        ).awaitsSearch,
        isFalse,
      );
    });

    test('not when it is not monitored', () {
      expect(
        _movie(
          state: ItemState.unmonitored,
          monitored: false,
          file: _file(below: true),
        ).awaitsSearch,
        isFalse,
      );
    });

    test('not when it is unreleased or downloading', () {
      expect(_movie(state: ItemState.unreleased).awaitsSearch, isFalse);
      expect(_movie(state: ItemState.downloading).awaitsSearch, isFalse);
    });
  });

  group('an episode awaits a search', () {
    test('when it is missing', () {
      expect(_episode(state: ItemState.missing).awaitsSearch, isTrue);
    });

    test('when its file is below the cutoff', () {
      expect(
        _episode(
          state: ItemState.downloaded,
          file: _file(below: true),
        ).awaitsSearch,
        isTrue,
      );
    });

    test('not when its file meets the cutoff', () {
      expect(
        _episode(
          state: ItemState.downloaded,
          file: _file(below: false),
        ).awaitsSearch,
        isFalse,
      );
    });

    test('not when it is not monitored', () {
      expect(
        _episode(
          state: ItemState.unmonitored,
          monitored: false,
          file: _file(below: true),
        ).awaitsSearch,
        isFalse,
      );
    });

    test('not when it has not aired', () {
      expect(_episode(state: ItemState.unreleased).awaitsSearch, isFalse);
    });
  });

  group('a version', () {
    test('is at least a major number', () {
      expect(versionAtLeast('7.0.3.10918', 7), isTrue);
      expect(versionAtLeast('10.0.0.1', 7), isTrue);
      expect(versionAtLeast('5.6.0.8846', 7), isFalse);
      expect(versionAtLeast('5.0.0.3041', 5), isTrue);
      expect(versionAtLeast('4.0.20.3014', 5), isFalse);
    });

    test('that is unknown or unreadable is never at least anything', () {
      expect(versionAtLeast(null, 1), isFalse);
      expect(versionAtLeast('', 1), isFalse);
      expect(versionAtLeast('nightly', 1), isFalse);
    });
  });
}
