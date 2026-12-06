import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/src/models/rename_preview.dart';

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
    const item = RenameItem(fileId: 1, existingPath: 'a.mkv', newPath: 'b.mkv');
    RenameItem changed({int? id, String? from, String? to}) => RenameItem(
      fileId: id ?? 1,
      existingPath: from ?? 'a.mkv',
      newPath: to ?? 'b.mkv',
    );

    expect(item.sameAs(changed()), isTrue);
    expect(item.sameAs(changed(id: 2)), isFalse);
    expect(item.sameAs(changed(from: 'c.mkv')), isFalse);
    expect(item.sameAs(changed(to: 'c.mkv')), isFalse);
  });
}
