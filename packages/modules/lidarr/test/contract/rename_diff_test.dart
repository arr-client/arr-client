import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/models/file_previews.dart';

void main() {
  test('marks only the part of the name that changes', () {
    final diff = RenameDiff.of(
      'The.Matrix.1999.1080p.BluRay.x264-GRP.mkv',
      'The Matrix (1999) Bluray-1080p.mkv',
    );

    expect(diff.before, 'The.Matrix.1999.1080p.BluRay.x264-GRP.mkv');
    expect(diff.after, 'The Matrix (1999) Bluray-1080p.mkv');
    expect(diff.removed, isNotEmpty);
    expect(diff.added, isNotEmpty);
    expect(diff.suffix, '.mkv');
    expect(diff.changes, isTrue);
  });

  test('marks a quality that changes with the title kept', () {
    final diff = RenameDiff.of(
      'The Matrix (1999) Bluray-720p.mkv',
      'The Matrix (1999) Bluray-1080p.mkv',
    );

    expect(diff.prefix, 'The Matrix (1999) Bluray-');
    expect(diff.removed, '720p');
    expect(diff.added, '1080p');
    expect(diff.suffix, '.mkv');
  });

  test('keeps the whole of both paths whatever changes', () {
    for (final (before, after) in [
      ('a', 'b'),
      ('', 'b'),
      ('a', ''),
      ('abc', 'abc'),
      ('a.mkv', 'a.mkv.bak'),
      ('x/y/z.mkv', 'x/z.mkv'),
      ('aaa', 'aa'),
      ('aa', 'aaa'),
      ('Movie (1999)/E.mkv', 'Movie (2000)/E.mkv'),
    ]) {
      final diff = RenameDiff.of(before, after);
      expect(diff.before, before, reason: '$before to $after');
      expect(diff.after, after, reason: '$before to $after');
    }
  });

  test('says that identical paths do not change', () {
    expect(RenameDiff.of('a/b.mkv', 'a/b.mkv').changes, isFalse);
  });

  test('compares two previews of a file by id and both paths', () {
    RenameItem item({int? id, String? from, String? to}) => RenameItem(
      fileId: id ?? 1,
      artistId: 1,
      albumId: 1,
      trackNumbers: const [1],
      existingPath: from ?? 'a.mp3',
      newPath: to ?? 'b.mp3',
    );

    expect(item().sameAs(item()), isTrue);
    expect(item().sameAs(item(id: 2)), isFalse);
    expect(item().sameAs(item(from: 'c.mp3')), isFalse);
    expect(item().sameAs(item(to: 'c.mp3')), isFalse);
  });

  test('compares two previews of a retag by id, path and every change', () {
    RetagItem item({int? id, String? path, List<TagEdit>? changes}) =>
        RetagItem(
          fileId: id ?? 1,
          artistId: 1,
          albumId: 1,
          trackNumbers: const [1],
          path: path ?? 'a.mp3',
          changes:
              changes ??
              const [TagEdit(field: 'Disc', oldValue: '0', newValue: '1')],
        );

    expect(item().sameAs(item()), isTrue);
    expect(item().sameAs(item(id: 2)), isFalse);
    expect(item().sameAs(item(path: 'b.mp3')), isFalse);
    expect(item().sameAs(item(changes: const [])), isFalse);
    expect(
      item().sameAs(
        item(
          changes: const [TagEdit(field: 'Disc', oldValue: '0', newValue: '2')],
        ),
      ),
      isFalse,
    );
  });

  test('never takes a rename preview for a retag preview', () {
    const rename = RenameItem(
      fileId: 1,
      artistId: 1,
      albumId: 1,
      trackNumbers: [1],
      existingPath: 'a.mp3',
      newPath: 'b.mp3',
    );
    const retag = RetagItem(
      fileId: 1,
      artistId: 1,
      albumId: 1,
      trackNumbers: [1],
      path: 'a.mp3',
      changes: [],
    );

    expect(rename.sameAs(retag), isFalse);
    expect(retag.sameAs(rename), isFalse);
  });
}
