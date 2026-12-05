import 'item_state.dart';
import 'library_item.dart';

enum EpisodeRowStatus {
  queued,

  grabbed,

  downloaded,

  toBeAnnounced,

  unmonitored,

  missing,

  unaired;

  static EpisodeRowStatus of(Episode episode, {required DateTime now}) {
    if (episode.state == ItemState.downloading ||
        episode.state == ItemState.needsAttention) {
      return queued;
    }
    if (episode.grabbed) return grabbed;
    if (episode.hasFile) return downloaded;
    final aired = episode.airDateUtc;
    if (aired == null) return toBeAnnounced;
    if (!episode.monitored) return unmonitored;
    return aired.isAfter(now) ? unaired : missing;
  }

  ItemState get tone => switch (this) {
    queued || grabbed => ItemState.downloading,
    downloaded => ItemState.downloaded,
    toBeAnnounced || unaired => ItemState.unreleased,
    unmonitored => ItemState.unmonitored,
    missing => ItemState.missing,
  };
}
