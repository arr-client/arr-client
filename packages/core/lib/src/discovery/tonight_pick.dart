import '../models/calendar_event.dart';
import '../models/imported_item.dart';
import '../models/item_ref.dart';
import '../models/item_state.dart';
import '../models/media_image.dart';
import '../models/media_kind.dart';

enum TonightReason {
  newEpisode,
  arrivedToday,
  arrivedYesterday,
  airsTonight,
  airedToday,
  releasesToday,
  outDownloaded,
  stillDownloading,
  addedDaysAgo,
}

enum TonightKind {
  both,
  movies,
  series;

  bool admits(MediaKind kind) => switch (this) {
    TonightKind.both => true,
    TonightKind.movies => kind == MediaKind.movie,
    TonightKind.series => kind == MediaKind.series || kind == MediaKind.episode,
  };
}

final class TonightPick {
  const TonightPick({
    required this.instanceId,
    required this.itemRef,
    required this.title,
    required this.images,
    required this.reason,
    required this.available,
    required this.fromImport,
    this.at,
    this.days = 0,
    this.groupTitle,
  });

  final String instanceId;

  final ItemRef itemRef;

  final String title;

  final String? groupTitle;

  final List<MediaImage> images;

  final TonightReason reason;

  final bool available;

  final bool fromImport;

  final DateTime? at;

  final int days;

  int get tier => reason.tier;
}

extension on TonightReason {
  int get tier => switch (this) {
    TonightReason.newEpisode || TonightReason.outDownloaded => 0,
    TonightReason.arrivedToday => 1,
    TonightReason.arrivedYesterday => 2,
    TonightReason.airsTonight ||
    TonightReason.airedToday ||
    TonightReason.releasesToday ||
    TonightReason.stillDownloading => 3,
    TonightReason.addedDaysAgo => 4,
  };
}

const tonightImportDays = 14;

bool _screen(MediaKind kind) =>
    kind == MediaKind.movie ||
    kind == MediaKind.series ||
    kind == MediaKind.episode;

int _dayNumber(DateTime instant) {
  final local = instant.toLocal();
  return DateTime.utc(
        local.year,
        local.month,
        local.day,
      ).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}

int tonightSeed(DateTime today) => _dayNumber(today);

List<TonightPick> tonightPicks({
  required List<({String instanceId, CalendarEvent event})> events,
  required List<({String instanceId, ImportedItem item})> imports,
  required DateTime now,
}) {
  final today = _dayNumber(now);
  final found = <(int, DateTime, int, TonightPick)>[];
  var order = 0;

  for (final (:instanceId, :event) in events) {
    final ref = event.itemRef;
    if (!_screen(ref.kind) || _dayNumber(event.date) != today) {
      order++;
      continue;
    }
    final downloaded = event.state == ItemState.downloaded;
    final dated = ref.kind == MediaKind.movie || event.slot == null;
    final reason = downloaded
        ? (dated ? TonightReason.outDownloaded : TonightReason.newEpisode)
        : event.state == ItemState.downloading
        ? TonightReason.stillDownloading
        : dated
        ? TonightReason.releasesToday
        : event.date.isAfter(now)
        ? TonightReason.airsTonight
        : TonightReason.airedToday;
    if (event.state == ItemState.unmonitored) {
      order++;
      continue;
    }
    found.add((
      reason.tier,
      event.date,
      order++,
      TonightPick(
        instanceId: instanceId,
        itemRef: ref,
        title: event.groupTitle ?? event.title,
        images: event.images,
        reason: reason,
        available: downloaded,
        fromImport: false,
        at: event.slot == null ? null : event.date,
      ),
    ));
  }

  for (final (:instanceId, :item) in imports) {
    final ref = item.itemRef;
    if (ref == null || !_screen(ref.kind)) {
      order++;
      continue;
    }
    final age = today - _dayNumber(item.importedAt);
    if (age < 0 || age > tonightImportDays) {
      order++;
      continue;
    }
    final reason = switch (age) {
      0 => TonightReason.arrivedToday,
      1 => TonightReason.arrivedYesterday,
      _ => TonightReason.addedDaysAgo,
    };
    found.add((
      reason.tier,
      item.importedAt,
      order++,
      TonightPick(
        instanceId: instanceId,
        itemRef: ref,
        title: item.title,
        images: item.images,
        reason: reason,
        available: true,
        fromImport: true,
        at: item.importedAt,
        days: age,
      ),
    ));
  }

  found.sort((a, b) {
    final byTier = a.$1.compareTo(b.$1);
    if (byTier != 0) return byTier;
    final byDate = a.$1 == TonightReason.airsTonight.tier
        ? a.$2.compareTo(b.$2)
        : b.$2.compareTo(a.$2);
    return byDate != 0 ? byDate : a.$3.compareTo(b.$3);
  });

  final seen = <(String, ItemRef)>{};
  return [
    for (final (_, _, _, pick) in found)
      if (seen.add((pick.instanceId, pick.itemRef))) pick,
  ];
}

List<TonightPick> tonightFiltered(
  List<TonightPick> picks, {
  TonightKind kind = TonightKind.both,
  bool availableOnly = false,
}) => [
  for (final pick in picks)
    if (kind.admits(pick.itemRef.kind) && (!availableOnly || pick.available))
      pick,
];

TonightPick? tonightHero(List<TonightPick> picks, int seed) {
  if (picks.isEmpty) return null;
  final tier = picks.first.tier;
  final top = [
    for (final pick in picks)
      if (pick.tier == tier) pick,
  ];
  return top[seed % top.length];
}

List<TonightPick> tonightSuggestions(
  List<TonightPick> picks, {
  required int step,
  int limit = 6,
}) {
  if (picks.isEmpty) return const [];
  final start = step % picks.length;
  final count = picks.length < limit ? picks.length : limit;
  return [for (var i = 0; i < count; i++) picks[(start + i) % picks.length]];
}
