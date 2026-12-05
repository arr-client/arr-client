import 'package:core/core.dart';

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

  final ManualImportCandidate candidate;

  final bool selected;

  final bool checking;

  final bool unchecked;

  final ServiceFailure? checkFailure;

  final bool episodesDropped;

  final bool matchChanged;

  final List<String> earlierRejections;

  bool get isRejected =>
      candidate.rejections.isNotEmpty || earlierRejections.isNotEmpty;

  String get path => candidate.path;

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
