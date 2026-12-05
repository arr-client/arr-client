library;

import 'package:core/core.dart';

import 'json_fields.dart';

final class RenameItem {
  const RenameItem({
    required this.fileId,
    required this.seasonNumber,
    required this.episodeNumbers,
    required this.existingPath,
    required this.newPath,
  });

  final int fileId;

  final int seasonNumber;

  final List<int> episodeNumbers;

  final String existingPath;

  final String newPath;

  RenameDiff get diff => RenameDiff.of(existingPath, newPath);

  bool sameAs(RenameItem other) =>
      fileId == other.fileId &&
      existingPath == other.existingPath &&
      newPath == other.newPath;
}

List<RenameItem> readRenamePreview(List<JsonObject> records) => [
  for (final record in records) _readItem(record),
];

RenameItem _readItem(JsonObject record) {
  final fileId = requireInt(record, 'episodeFileId');
  if (fileId <= 0) throw const FormatException('No file');
  return RenameItem(
    fileId: fileId,
    seasonNumber: requireInt(record, 'seasonNumber'),
    episodeNumbers: switch (record['episodeNumbers']) {
      final List<Object?> numbers => [...numbers.whereType<int>()],
      _ => const [],
    },
    existingPath: requireText(record, 'existingPath'),
    newPath: requireText(record, 'newPath'),
  );
}

final class RenameDiff {
  const RenameDiff({
    required this.prefix,
    required this.removed,
    required this.added,
    required this.suffix,
  });

  factory RenameDiff.of(String before, String after) {
    var start = _common(before, after);
    start = _snapStart(before, start);
    final room = (before.length < after.length ? before : after).length - start;
    var end = 0;
    while (end < room &&
        before.codeUnitAt(before.length - 1 - end) ==
            after.codeUnitAt(after.length - 1 - end)) {
      end++;
    }
    end = _snapEnd(before, end, start);
    return RenameDiff(
      prefix: before.substring(0, start),
      removed: before.substring(start, before.length - end),
      added: after.substring(start, after.length - end),
      suffix: before.substring(before.length - end),
    );
  }

  final String prefix;

  final String removed;

  final String added;

  final String suffix;

  bool get changes => removed != added;

  String get before => '$prefix$removed$suffix';

  String get after => '$prefix$added$suffix';
}

const _boundaries = {'/', ' ', '.', '-', '_'};

int _common(String a, String b) {
  final limit = a.length < b.length ? a.length : b.length;
  var index = 0;
  while (index < limit && a.codeUnitAt(index) == b.codeUnitAt(index)) {
    index++;
  }
  return index;
}

int _snapStart(String text, int start) {
  if (start == 0 || start == text.length) return start;
  for (var index = start; index > 0; index--) {
    if (_boundaries.contains(text[index - 1])) return index;
  }
  return 0;
}

int _snapEnd(String text, int end, int start) {
  final limit = text.length - start;
  if (end == 0 || end >= limit) return end > limit ? limit : end;
  for (var length = end; length > 0; length--) {
    if (_boundaries.contains(text[text.length - length])) return length;
  }
  return 0;
}
