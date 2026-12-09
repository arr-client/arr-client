library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:ui/ui.dart';

import '../models/setup_records.dart';

@immutable
final class ResultFilter {
  const ResultFilter({this.protocol, this.words = ''});

  final DownloadProtocol? protocol;

  final String words;

  bool get active => protocol != null || words.trim().isNotEmpty;

  ResultFilter withProtocol(DownloadProtocol? protocol) =>
      ResultFilter(protocol: protocol, words: words);

  ResultFilter withWords(String words) =>
      ResultFilter(protocol: protocol, words: words);

  List<Release> apply(List<Release> releases) {
    final wanted = [
      for (final word in words.toLowerCase().split(RegExp(r'\s+')))
        if (word.isNotEmpty) word,
    ];
    if (protocol == null && wanted.isEmpty) return releases;
    return [
      for (final release in releases)
        if ((protocol == null || release.protocol == protocol) &&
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
      other.words == words;

  @override
  int get hashCode => Object.hash(protocol, words);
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
