import 'package:flutter_test/flutter_test.dart';
import 'package:sonarr/src/models/rename_preview.dart';

void main() {
  test('marks only the part of the name that changes', () {
    final diff = RenameDiff.of(
      'Season 1/Pioneer.One.S01E01.mkv',
      'Season 1/Pioneer One - S01E01 - Earthfall.mkv',
    );

    expect(diff.prefix, 'Season 1/');
    expect(diff.removed, 'Pioneer.One.S01E01');
    expect(diff.added, 'Pioneer One - S01E01 - Earthfall');
    expect(diff.suffix, '.mkv');
    expect(diff.changes, isTrue);
  });

  test('marks a change of folder with the name kept', () {
    final diff = RenameDiff.of(
      'Season 01/Pioneer One - S01E04.mkv',
      'Season 1/Pioneer One - S01E04.mkv',
    );

    expect(diff.removed, '01');
    expect(diff.added, '1');
    expect(diff.prefix, 'Season ');
    expect(diff.suffix, '/Pioneer One - S01E04.mkv');
  });

  test('marks a name that is longer or shorter at one end', () {
    final longer = RenameDiff.of(
      'Show - S01E01.mkv',
      'Show - S01E01 - Title.mkv',
    );
    expect(longer.before, 'Show - S01E01.mkv');
    expect(longer.after, 'Show - S01E01 - Title.mkv');
    expect(longer.changes, isTrue);

    final shorter = RenameDiff.of(
      'Show - S01E01 - Title.mkv',
      'Show - S01E01.mkv',
    );
    expect(shorter.before, 'Show - S01E01 - Title.mkv');
    expect(shorter.after, 'Show - S01E01.mkv');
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
      ('Season 1/E.mkv', 'Season 2/E.mkv'),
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
    const item = RenameItem(
      fileId: 1,
      seasonNumber: 1,
      episodeNumbers: [1],
      existingPath: 'a.mkv',
      newPath: 'b.mkv',
    );
    RenameItem changed({int? id, String? from, String? to}) => RenameItem(
      fileId: id ?? 1,
      seasonNumber: 1,
      episodeNumbers: const [1],
      existingPath: from ?? 'a.mkv',
      newPath: to ?? 'b.mkv',
    );

    expect(item.sameAs(changed()), isTrue);
    expect(item.sameAs(changed(id: 2)), isFalse);
    expect(item.sameAs(changed(from: 'c.mkv')), isFalse);
    expect(item.sameAs(changed(to: 'c.mkv')), isFalse);
  });
}
