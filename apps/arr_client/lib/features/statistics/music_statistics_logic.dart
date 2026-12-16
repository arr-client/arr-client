library;

import 'package:core/core.dart';

import '../home/dashboard/dashboard_logic.dart' show percentOf;
import 'statistics_logic.dart';

const artistSizeLimit = 10;
const mostMissingLimit = 10;

typedef ArtistSize = ({String title, int size, int files});

typedef ArtistGap = ({ItemRef ref, String title, int missing, int tracks});

final class MusicStats {
  const MusicStats._({
    required this.artistCount,
    required this.monitoredArtists,
    required this.albumCount,
    required this.tracksOnDisk,
    required this.trackCount,
    required this.missingTracks,
    required this.sizeOnDisk,
    required this.downloading,
    required this.byProfile,
    required this.byTag,
    required this.byType,
    required this.biggest,
    required this.missingRanked,
    required this.unmonitoredMissing,
  });

  factory MusicStats.of(Iterable<Artist> library) {
    var count = 0;
    var monitored = 0;
    var albums = 0;
    var onDisk = 0;
    var tracks = 0;
    var missing = 0;
    var size = 0;
    var downloading = 0;
    var unmonitoredGap = 0;
    final gaps = <ArtistGap>[];
    for (final artist in library) {
      count++;
      if (artist.monitored) monitored++;
      albums += artist.albumCount;
      onDisk += artist.trackFileCount;
      tracks += artist.trackCount;
      final gap = artist.trackCount - artist.trackFileCount;
      if (gap > 0) {
        missing += gap;
        if (artist.monitored) {
          gaps.add((
            ref: artist.ref,
            title: artist.title,
            missing: gap,
            tracks: artist.trackCount,
          ));
        } else {
          unmonitoredGap += gap;
        }
      }
      size += artist.sizeOnDisk;
      if (artist.state == ItemState.downloading) downloading++;
    }
    List<StatGroup> groups<K extends Object>(
      Iterable<K> Function(Artist artist) keys,
    ) => statGroups<K, Artist>(
      null,
      library,
      keys,
      files: (artist) => artist.trackFileCount,
      size: (artist) => artist.sizeOnDisk,
    );
    final sized =
        [
          for (final artist in library)
            if (artist.sizeOnDisk > 0)
              (
                title: artist.title,
                size: artist.sizeOnDisk,
                files: artist.trackFileCount,
              ),
        ]..sort((a, b) {
          final bySize = b.size.compareTo(a.size);
          return bySize != 0 ? bySize : a.title.compareTo(b.title);
        });
    return MusicStats._(
      artistCount: count,
      monitoredArtists: monitored,
      albumCount: albums,
      tracksOnDisk: onDisk,
      trackCount: tracks,
      missingTracks: missing,
      sizeOnDisk: size,
      downloading: downloading,
      byProfile: groups<int>((artist) {
        final id = artist.qualityProfileId;
        return id == null ? const [] : [id];
      }),
      byTag: groups<int>((artist) => artist.tagIds),
      byType: groups<String>((artist) {
        final type = artist.artistType?.trim();
        return type == null || type.isEmpty ? const [] : [type];
      }),
      biggest: sized.take(artistSizeLimit).toList(),
      missingRanked: gaps
        ..sort((a, b) {
          final byGap = b.missing.compareTo(a.missing);
          return byGap != 0 ? byGap : a.title.compareTo(b.title);
        }),
      unmonitoredMissing: unmonitoredGap,
    );
  }

  final int artistCount;
  final int monitoredArtists;
  final int albumCount;
  final int tracksOnDisk;
  final int trackCount;
  final int missingTracks;
  final int sizeOnDisk;
  final int downloading;
  final List<StatGroup> byProfile;
  final List<StatGroup> byTag;
  final List<StatGroup> byType;
  final List<ArtistSize> biggest;
  final List<ArtistGap> missingRanked;
  final int unmonitoredMissing;

  List<ArtistGap> get mostMissing =>
      missingRanked.take(mostMissingLimit).toList();

  int get percentOnDisk => percentOf(tracksOnDisk, trackCount);

  int get averageTrackSize =>
      tracksOnDisk == 0 ? 0 : (sizeOnDisk / tracksOnDisk).round();
}
