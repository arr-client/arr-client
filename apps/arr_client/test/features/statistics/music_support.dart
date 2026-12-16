library;

import 'dart:async';

import 'package:core/core.dart';

import 'support.dart';

const gib = 1024 * 1024 * 1024;

Artist singer(
  int id, {
  String title = 'Artist',
  bool monitored = true,
  int? profile = 1,
  Set<int> tags = const {},
  String? type = 'Person',
  int albums = 0,
  int files = 0,
  int tracks = 0,
  int size = 0,
  ItemState state = ItemState.missing,
}) => Artist(
  ref: ItemRef(instanceId: 'x', kind: MediaKind.artist, remoteId: id),
  title: '$title $id',
  sortTitle: '$title $id',
  monitored: monitored,
  state: state,
  qualityProfileId: profile,
  tagIds: tags,
  artistType: type,
  albumCount: albums,
  trackFileCount: files,
  trackCount: tracks,
  sizeOnDisk: size,
);

List<Artist> collection() => [
  singer(
    1,
    albums: 3,
    files: 30,
    tracks: 30,
    size: 6 * gib,
    tags: {7},
    state: ItemState.downloaded,
  ),
  singer(
    2,
    albums: 2,
    files: 10,
    tracks: 20,
    size: 2 * gib,
    profile: 2,
    type: 'Group',
    state: ItemState.partial,
  ),
  singer(3, albums: 1, tracks: 12),
  singer(
    4,
    monitored: false,
    albums: 1,
    files: 4,
    tracks: 4,
    size: gib,
    profile: null,
    type: null,
    state: ItemState.unmonitored,
  ),
];

class AlbumTypeLibrary extends OrderedLibrary implements AlbumTypeStatistics {
  AlbumTypeLibrary() : super(itemKind: MediaKind.artist);

  List<AlbumTypeCount> counts = const [];

  ServiceFailure? countsFailure;

  Completer<void>? countsGate;

  var countsRead = 0;

  @override
  ServiceResult<List<AlbumTypeCount>> albumTypeCounts() async {
    countsRead++;
    await countsGate?.future;
    final failure = countsFailure;
    return failure == null ? Ok(counts) : Err(failure);
  }
}
