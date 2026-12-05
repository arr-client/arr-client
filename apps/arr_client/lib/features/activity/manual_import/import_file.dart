import 'package:core/core.dart';

/// One file of a manual import, as the user has it.
final class ImportFile {
  const ImportFile(
    this.candidate, {
    this.selected = false,
    this.checking = false,
    this.unchecked = false,
    this.checkFailure,
    this.episodesDropped = false,
    this.matchChanged = false,
    this.earlierRejections = const [],
  });

  /// What would be sent.
  final ManualImportCandidate candidate;

  final bool selected;

  /// Whether the server is evaluating a correction.
  final bool checking;

  /// Whether it was corrected and the server has not evaluated that.
  final bool unchecked;

  /// Why the server could not evaluate the correction.
  final ServiceFailure? checkFailure;

  /// Whether the server's evaluation came back without the episodes chosen.
  final bool episodesDropped;

  /// Whether the server's evaluation of an album's or book's file came back
  /// with another artist, author, album, book or tracks than those chosen.
  final bool matchChanged;

  /// What the server rejected before a correction that it has not evaluated.
  final List<String> earlierRejections;

  /// Whether the server rejected it, as far as it has said.
  bool get isRejected =>
      candidate.rejections.isNotEmpty || earlierRejections.isNotEmpty;

  String get path => candidate.path;

  /// The last part of the path, of whichever system the server runs on.
  String get name => path.split(RegExp(r'[/\\]')).last;

  ImportFile withSelected(bool value) => ImportFile(
    candidate,
    selected: value,
    checking: checking,
    unchecked: unchecked,
    checkFailure: checkFailure,
    episodesDropped: episodesDropped,
    matchChanged: matchChanged,
    earlierRejections: earlierRejections,
  );
}

/// [candidate] with what the user chose instead.
///
/// Another movie, series, artist or author takes no episodes, album, tracks or
/// book with it, and another album no tracks: the server does not check that
/// they belong together. Only the server chooses a release. The server has
/// rejected nothing of the result: what it said before is kept in
/// [ImportFile.earlierRejections].
ManualImportCandidate correctedCandidate(
  ManualImportCandidate candidate, {
  ItemRef? matchedRef,
  List<int>? episodeIds,
  int? albumId,
  int? bookId,
  List<int>? trackIds,
  Quality? quality,
  List<Language>? languages,
}) {
  final otherItem = matchedRef != null && matchedRef != candidate.matchedRef;
  final otherAlbum =
      otherItem || (albumId != null && albumId != candidate.albumId);
  return ManualImportCandidate(
    path: candidate.path,
    size: candidate.size,
    rawJson: candidate.rawJson,
    downloadId: candidate.downloadId,
    albumId: albumId ?? (otherItem ? null : candidate.albumId),
    albumReleaseId: otherAlbum ? null : candidate.albumReleaseId,
    bookId: bookId ?? (otherItem ? null : candidate.bookId),
    trackIds: trackIds ?? (otherAlbum ? const [] : candidate.trackIds),
    matchedRef: matchedRef ?? candidate.matchedRef,
    images: otherItem ? const [] : candidate.images,
    episodeIds: episodeIds ?? (otherItem ? const [] : candidate.episodeIds),
    quality: quality ?? candidate.quality,
    languages: languages ?? candidate.languages,
    selected: candidate.selected,
  );
}
