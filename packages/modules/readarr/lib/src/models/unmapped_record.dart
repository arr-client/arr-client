library;

import 'package:core/core.dart';

import 'file_previews.dart';
import 'json_fields.dart';
import 'media_record.dart';

export 'file_previews.dart' show TagScrub;

enum UnmappedBlock { calibre, outsideRootFolders }

final class ScanCheck {
  const ScanCheck({required this.refused, required this.scrub});

  final bool refused;

  final TagScrub scrub;
}

bool mayBeCalibre(JsonObject root) => root['isCalibreLibrary'] != false;

bool keepsExistingFiles(JsonObject? settings) =>
    _audioKept.contains(settings?['writeAudioTags']) &&
    settings?['writeBookTags'] == 'newFiles';

TagScrub readTagScrub(JsonObject? settings) {
  final audio = settings?['writeAudioTags'];
  final scrub = settings?['scrubAudioTags'];
  if (scrub == false || _audioKept.contains(audio)) return TagScrub.off;
  return scrub == true && (audio == 'allFiles' || audio == 'sync')
      ? TagScrub.on
      : TagScrub.unknown;
}

const _audioKept = {'no', 'newFiles'};

final class UnmappedFile {
  const UnmappedFile({
    required this.id,
    required this.path,
    required this.size,
    this.quality,
    this.rawQuality,
    this.block,
  });

  final int id;

  final String path;

  final int size;

  final String? quality;

  final JsonObject? rawQuality;

  final UnmappedBlock? block;

  String get name => path.substring(_lastSeparator(path) + 1);

  String get folder {
    final at = _lastSeparator(path);
    return at <= 0 ? path.substring(0, at + 1) : path.substring(0, at);
  }
}

final class MatchAuthor {
  const MatchAuthor({required this.id, required this.name});

  final int id;

  final String name;
}

final class MatchBook {
  const MatchBook({required this.id, required this.title, this.year});

  final int id;

  final String title;

  final int? year;
}

final class MatchEdition {
  const MatchEdition({
    required this.foreignEditionId,
    required this.title,
    required this.monitored,
    this.format,
    this.isbn,
  });

  final String foreignEditionId;

  final String title;

  final bool monitored;

  final String? format;

  final String? isbn;
}

final class FileMatch {
  const FileMatch({
    required this.author,
    required this.book,
    required this.edition,
  });

  final MatchAuthor author;

  final MatchBook book;

  final MatchEdition edition;
}

int compareUnmapped(UnmappedFile a, UnmappedFile b) =>
    a.path.toLowerCase().compareTo(b.path.toLowerCase());

UnmappedFile readUnmappedFile(JsonObject record, List<JsonObject> roots) {
  final file = readFile(record);
  final holding = [
    for (final root in roots)
      if (_holds(optionalText(root, 'path'), file.path)) root,
  ];
  return UnmappedFile(
    id: file.id,
    path: file.path,
    size: file.size,
    quality: file.quality?.name,
    rawQuality: switch (record['quality']) {
      final JsonObject quality => quality,
      _ => null,
    },
    block: holding.isEmpty
        ? UnmappedBlock.outsideRootFolders
        : holding.any(mayBeCalibre)
        ? UnmappedBlock.calibre
        : null,
  );
}

MatchAuthor readMatchAuthor(JsonObject record) => MatchAuthor(
  id: requireInt(record, 'id'),
  name: requireText(record, 'authorName'),
);

MatchBook readMatchBook(JsonObject record) => MatchBook(
  id: requireInt(record, 'id'),
  title: requireText(record, 'title'),
  year: optionalTime(record, 'releaseDate')?.year,
);

MatchEdition? readMatchEdition(JsonObject record) {
  final id = optionalText(record, 'foreignEditionId');
  if (id == null) return null;
  return MatchEdition(
    foreignEditionId: id,
    title: optionalText(record, 'title') ?? '',
    monitored: record['monitored'] == true,
    format: optionalText(record, 'format'),
    isbn: optionalText(record, 'isbn13'),
  );
}

bool _holds(String? root, String path) {
  if (root == null) return false;
  final trimmed = root.replaceAll(RegExp(r'[\\/]+$'), '');
  if (path.length <= trimmed.length + 1 || !path.startsWith(trimmed)) {
    return false;
  }
  return path[trimmed.length] == '/' || path[trimmed.length] == r'\';
}

int _lastSeparator(String path) {
  final slash = path.lastIndexOf('/');
  final backslash = path.lastIndexOf(r'\');
  return slash > backslash ? slash : backslash;
}
