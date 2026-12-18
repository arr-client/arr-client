library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:ui/ui.dart';

import '../models/setup_records.dart';
import 'result_kind.dart';
import 'swarm.dart';

@immutable
final class ResultFilter {
  const ResultFilter({
    this.protocol,
    this.words = '',
    this.hideDead = false,
    this.kind,
  });

  final DownloadProtocol? protocol;

  final String words;

  final bool hideDead;

  final ResultKind? kind;

  bool get active =>
      protocol != null || words.trim().isNotEmpty || hideDead || kind != null;

  ResultFilter withProtocol(DownloadProtocol? protocol) => ResultFilter(
    protocol: protocol,
    words: words,
    hideDead: hideDead,
    kind: kind,
  );

  ResultFilter withWords(String words) => ResultFilter(
    protocol: protocol,
    words: words,
    hideDead: hideDead,
    kind: kind,
  );

  ResultFilter withHideDead({required bool hide}) => ResultFilter(
    protocol: protocol,
    words: words,
    hideDead: hide,
    kind: kind,
  );

  ResultFilter withKind(ResultKind? kind) => ResultFilter(
    protocol: protocol,
    words: words,
    hideDead: hideDead,
    kind: kind,
  );

  int deadHidden(List<Release> releases) => hideDead
      ? withHideDead(hide: false).apply(releases).length -
            apply(releases).length
      : 0;

  List<Release> apply(List<Release> releases) {
    final wanted = [
      for (final word in words.toLowerCase().split(RegExp(r'\s+')))
        if (word.isNotEmpty) word,
    ];
    if (protocol == null && wanted.isEmpty && !hideDead && kind == null) {
      return releases;
    }
    return [
      for (final release in releases)
        if ((protocol == null || release.protocol == protocol) &&
            (kind == null || kindOf(release) == kind) &&
            !(hideDead && swarmOf(release) == Swarm.dead) &&
            _holdsAll(release, wanted))
          release,
    ];
  }

  static bool _holdsAll(Release release, List<String> wanted) {
    final text = [
      release.title,
      ?releaseIndexerName(release),
    ].join(' ').toLowerCase();
    return wanted.every(text.contains);
  }

  @override
  bool operator ==(Object other) =>
      other is ResultFilter &&
      other.protocol == protocol &&
      other.words == words &&
      other.hideDead == hideDead &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(protocol, words, hideDead, kind);
}

List<ProwlarrDownloadClient> clientsFor(
  List<ProwlarrDownloadClient> clients,
  DownloadProtocol protocol,
) {
  if (protocol == DownloadProtocol.unknown) return const [];
  return [
    for (final client in clients)
      if (client.enabled && client.protocol == protocol) client,
  ]..sort((a, b) {
    final byPriority = (a.priority ?? 1 << 30).compareTo(b.priority ?? 1 << 30);
    return byPriority != 0 ? byPriority : a.name.compareTo(b.name);
  });
}
