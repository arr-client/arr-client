library;

import 'package:flutter/foundation.dart';
import 'package:ui/ui.dart' show foldName;

import 'torrent.dart';

enum TorrentSort { name, added, progress, speed, size, timeLeft, ratio, seeds }

@immutable
final class TorrentView {
  const TorrentView({
    this.sort = TorrentSort.name,
    this.group,
    this.category,
    this.tag,
  });

  final TorrentSort sort;

  final TorrentGroup? group;

  final String? category;

  final String? tag;

  bool get filtered => group != null || category != null || tag != null;

  TorrentView copyWith({
    TorrentSort? sort,
    ({TorrentGroup? value})? group,
    ({String? value})? category,
    ({String? value})? tag,
  }) => TorrentView(
    sort: sort ?? this.sort,
    group: group == null ? this.group : group.value,
    category: category == null ? this.category : category.value,
    tag: tag == null ? this.tag : tag.value,
  );

  @override
  bool operator ==(Object other) =>
      other is TorrentView &&
      other.sort == sort &&
      other.group == group &&
      other.category == category &&
      other.tag == tag;

  @override
  int get hashCode => Object.hash(sort, group, category, tag);
}

int _byName(Torrent a, Torrent b) {
  final order = a.lowerName.compareTo(b.lowerName);
  return order != 0 ? order : a.hash.compareTo(b.hash);
}

int _fastest(Torrent a, Torrent b) {
  final order = (b.downSpeed + b.upSpeed).compareTo(a.downSpeed + a.upSpeed);
  return order != 0 ? order : _byName(a, b);
}

int _newest(Torrent a, Torrent b) {
  final left = a.addedOn;
  final right = b.addedOn;
  if (left == right) return _byName(a, b);
  if (left == null) return 1;
  if (right == null) return -1;
  return right.compareTo(left);
}

int _furthest(Torrent a, Torrent b) {
  final order = b.progress.compareTo(a.progress);
  return order != 0 ? order : _byName(a, b);
}

int _biggest(Torrent a, Torrent b) {
  final order = b.size.compareTo(a.size);
  return order != 0 ? order : _byName(a, b);
}

int _soonest(Torrent a, Torrent b) {
  final left = a.timeLeft;
  final right = b.timeLeft;
  if (left == null && right == null) return _byName(a, b);
  if (left == null) return 1;
  if (right == null) return -1;
  final order = left.compareTo(right);
  return order != 0 ? order : _byName(a, b);
}

int _bestShared(Torrent a, Torrent b) {
  final left = a.ratio;
  final right = b.ratio;
  if ((left < 0) != (right < 0)) return left < 0 ? 1 : -1;
  final order = right.compareTo(left);
  return order != 0 ? order : _byName(a, b);
}

int _mostSeeds(Torrent a, Torrent b) {
  final order = b.seeds.compareTo(a.seeds);
  return order != 0 ? order : _byName(a, b);
}

bool _inGroup(Torrent torrent, TorrentGroup? group) => switch (group) {
  null => true,
  TorrentGroup.seeding => torrent.seeding,
  _ => torrent.group == group,
};

List<Torrent> arrangeTorrents(
  List<Torrent> torrents, {
  required TorrentView view,
  required String name,
}) {
  final wanted = foldName(name);
  final kept = [
    for (final torrent in torrents)
      if (_inGroup(torrent, view.group) &&
          (view.category == null || torrent.category == view.category) &&
          (view.tag == null || torrent.tags.contains(view.tag)) &&
          (wanted.isEmpty || torrent.folded.contains(wanted)))
        torrent,
  ];
  return kept..sort(switch (view.sort) {
    TorrentSort.name => _byName,
    TorrentSort.added => _newest,
    TorrentSort.progress => _furthest,
    TorrentSort.speed => _fastest,
    TorrentSort.size => _biggest,
    TorrentSort.timeLeft => _soonest,
    TorrentSort.ratio => _bestShared,
    TorrentSort.seeds => _mostSeeds,
  });
}
