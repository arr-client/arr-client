library;

import 'package:core/core.dart';

import 'json_fields.dart';

sealed class FilePreview {
  const FilePreview({required this.fileId, this.bookTitle});

  final int fileId;

  final String? bookTitle;

  bool sameAs(FilePreview other);
}

final class RenameItem extends FilePreview {
  const RenameItem({
    required super.fileId,
    required this.existingPath,
    required this.newPath,
    super.bookTitle,
  });

  final String existingPath;

  final String newPath;

  RenameDiff get diff => RenameDiff.of(existingPath, newPath);

  @override
  bool sameAs(FilePreview other) =>
      other is RenameItem &&
      fileId == other.fileId &&
      existingPath == other.existingPath &&
      newPath == other.newPath;
}

final class TagEdit {
  const TagEdit({required this.field, this.oldValue, this.newValue});

  final String field;

  final String? oldValue;

  final String? newValue;

  @override
  bool operator ==(Object other) =>
      other is TagEdit &&
      field == other.field &&
      oldValue == other.oldValue &&
      newValue == other.newValue;

  @override
  int get hashCode => Object.hash(field, oldValue, newValue);
}

enum TagScrub { off, on, unknown }

enum RetagBlock { calibre, libraryUnknown }

RetagBlock? retagBlock(String? path, List<JsonObject>? rootFolders) {
  if (path == null || rootFolders == null) return RetagBlock.libraryUnknown;
  final file = path.replaceAll(r'\', '/');
  var held = false;
  var unsure = false;
  for (final root in rootFolders) {
    final folder = root['path'];
    if (folder is! String || folder.isEmpty) {
      unsure = true;
      continue;
    }
    if (!file.startsWith('${_trimmed(folder)}/')) continue;
    switch (root['isCalibreLibrary']) {
      case true:
        return RetagBlock.calibre;
      case false:
        held = true;
      default:
        unsure = true;
    }
  }
  return held && !unsure ? null : RetagBlock.libraryUnknown;
}

String _trimmed(String folder) {
  var text = folder.replaceAll(r'\', '/');
  while (text.endsWith('/')) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}

final class RetagItem extends FilePreview {
  const RetagItem({
    required super.fileId,
    required this.path,
    required this.changes,
    super.bookTitle,
    this.block,
  });

  final String path;

  final RetagBlock? block;

  final List<TagEdit> changes;

  @override
  bool sameAs(FilePreview other) =>
      other is RetagItem &&
      fileId == other.fileId &&
      path == other.path &&
      block == other.block &&
      _sameChanges(other.changes);

  bool _sameChanges(List<TagEdit> other) {
    if (other.length != changes.length) return false;
    for (var i = 0; i < other.length; i++) {
      if (other[i] != changes[i]) return false;
    }
    return true;
  }
}

List<RenameItem> readRenamePreview(
  List<JsonObject> records,
  Map<int, String> titles,
) => [for (final record in records) _renameItem(record, titles)];

List<RetagItem> readRetagPreview(
  List<JsonObject> records,
  Map<int, String> titles,
  List<JsonObject>? rootFolders,
) => [for (final record in records) _retagItem(record, titles, rootFolders)];

int _fileId(JsonObject record) {
  final fileId = requireInt(record, 'bookFileId');
  if (fileId <= 0) throw const FormatException('No file');
  return fileId;
}

RenameItem _renameItem(JsonObject record, Map<int, String> titles) {
  final fileId = _fileId(record);
  return RenameItem(
    fileId: fileId,
    bookTitle: titles[fileId],
    existingPath: requireText(record, 'existingPath'),
    newPath: requireText(record, 'newPath'),
  );
}

RetagItem _retagItem(
  JsonObject record,
  Map<int, String> titles,
  List<JsonObject>? rootFolders,
) {
  final fileId = _fileId(record);
  final changes = record['changes'];
  if (changes is! List<Object?>) throw const FormatException('No changes');
  final path = requireText(record, 'path');
  return RetagItem(
    fileId: fileId,
    bookTitle: titles[fileId],
    path: path,
    block: retagBlock(path, rootFolders),
    changes: [
      for (final change in changes)
        TagEdit(
          field: requireText(asObject(change), 'field'),
          oldValue: optionalText(asObject(change), 'oldValue'),
          newValue: optionalText(asObject(change), 'newValue'),
        ),
    ],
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
