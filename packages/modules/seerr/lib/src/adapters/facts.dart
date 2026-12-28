library;

import 'package:core/core.dart';

import 'records.dart';
import 'server.dart';

const _backdropSize = 'w780';

enum TitleStatus {
  released,
  inProduction,
  planned,
  airing,
  ended,
  cancelled,
  unknown,
}

enum VideoKind { trailer, teaser }

final class TitleVideo {
  const TitleVideo({required this.kind, required this.key});

  final VideoKind kind;

  final String key;

  Uri get url => Uri.https('www.youtube.com', 'watch', {'v': key});
}

final class WatchProvider {
  const WatchProvider({required this.id, required this.name, this.logo});

  final int id;

  final String name;

  final MediaImage? logo;
}

final class WatchRegion {
  const WatchRegion({
    required this.code,
    this.link,
    this.stream = const [],
    this.buy = const [],
  });

  final String code;

  final Uri? link;

  final List<WatchProvider> stream;

  final List<WatchProvider> buy;

  bool get isListed => stream.isNotEmpty || buy.isNotEmpty;
}

final class TitleFacts {
  const TitleFacts({
    this.tagline,
    this.overview,
    this.genres = const [],
    this.studios = const [],
    this.networks = const [],
    this.runtimeMinutes,
    this.status = TitleStatus.unknown,
    this.releaseDate,
    this.backdrop,
    this.videos = const [],
    this.watch = const [],
  });

  final String? tagline;

  final String? overview;

  final List<DiscoveryFacet> genres;

  final List<DiscoveryFacet> studios;

  final List<DiscoveryFacet> networks;

  final int? runtimeMinutes;

  final TitleStatus status;

  final DateTime? releaseDate;

  final MediaImage? backdrop;

  final List<TitleVideo> videos;

  final List<WatchRegion> watch;
}

final _lineEnds = RegExp(r'\r\n?|\u0085| | ');

final _tabs = RegExp(r'[\t\v\f]');

final _unprintable = RegExp(r'[\p{Cc}\p{Cf}\p{Co}\p{Cn}]', unicode: true);

final _blankLines = RegExp(r'\n{3,}');

final _videoKey = RegExp(r'^[A-Za-z0-9_-]{6,20}$');

String? _text(Object? value, {int? longest}) {
  if (value is! String) return null;
  var clean = value
      .replaceAll(_lineEnds, '\n')
      .replaceAll(_tabs, ' ')
      .replaceAllMapped(
        _unprintable,
        (match) => match[0] == '\n' ? '\n' : '\u{fffd}',
      )
      .replaceAll(_blankLines, '\n\n')
      .trim();
  if (longest != null && clean.runes.length > longest) {
    clean = '${String.fromCharCodes(clean.runes.take(longest))}…';
  }
  return clean.isEmpty ? null : clean;
}

int? _minutes(Object? value) => switch (value) {
  final int minutes when minutes > 0 => minutes,
  final double minutes when minutes >= 1 => minutes.round(),
  _ => null,
};

TitleStatus _status(Object? value) => switch (value) {
  final String text => switch (text.trim().toLowerCase()) {
    'released' => TitleStatus.released,
    'in production' || 'post production' || 'pilot' => TitleStatus.inProduction,
    'planned' || 'rumored' => TitleStatus.planned,
    'returning series' => TitleStatus.airing,
    'ended' => TitleStatus.ended,
    'canceled' || 'cancelled' => TitleStatus.cancelled,
    _ => TitleStatus.unknown,
  },
  _ => TitleStatus.unknown,
};

DateTime? _day(Object? value) {
  if (value is! String || value.length < 10) return null;
  final parsed = DateTime.tryParse(value.substring(0, 10));
  return parsed == null
      ? null
      : DateTime(parsed.year, parsed.month, parsed.day);
}

List<TitleVideo> _videos(Object? value) {
  if (value is! List<Object?>) return const [];
  final found = <VideoKind, TitleVideo>{};
  for (final entry in value) {
    if (entry is! JsonObject) continue;
    final site = entry['site'];
    final key = entry['key'];
    if (site is! String || site.trim().toLowerCase() != 'youtube') continue;
    if (key is! String || !_videoKey.hasMatch(key)) continue;
    final kind = switch (entry['type']) {
      'Trailer' => VideoKind.trailer,
      'Teaser' => VideoKind.teaser,
      _ => null,
    };
    if (kind != null) {
      found.putIfAbsent(kind, () => TitleVideo(kind: kind, key: key));
    }
  }
  return [for (final kind in VideoKind.values) ?found[kind]];
}

const maxTitleFacets = 24;

List<DiscoveryFacet> _facets(Object? value, DiscoveryFacetKind kind) {
  if (value is! List<Object?>) return const [];
  final seen = <int>{};
  final found = <DiscoveryFacet>[];
  for (final entry in value) {
    if (entry is! JsonObject) continue;
    final id = entry['id'];
    final name = _text(entry['name'], longest: 60);
    if (id is! int || id < 0 || name == null || !seen.add(id)) continue;
    found.add(DiscoveryFacet(kind: kind, id: id, name: name));
    if (found.length == maxTitleFacets) break;
  }
  return found;
}

const maxWatchProviders = 12;

const maxWatchRegions = 300;

const _logoSize = 'w92';

const _tmdbHosts = {'themoviedb.org', 'www.themoviedb.org'};

Uri? _watchLink(Object? value) {
  if (value is! String) return null;
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      !_tmdbHosts.contains(uri.host) ||
      uri.userInfo.isNotEmpty ||
      uri.hasPort) {
    return null;
  }
  return uri;
}

List<WatchProvider> _providers(
  Object? value,
  SeerrServer server,
  bool? cacheImages,
) {
  if (value is! List<Object?>) return const [];
  final seen = <int>{};
  final found = <(int, int, WatchProvider)>[];
  for (final entry in value) {
    if (entry is! JsonObject) continue;
    final id = entry['id'];
    final name = _text(entry['name'], longest: 60);
    if (id is! int || id < 0 || name == null || !seen.add(id)) continue;
    final priority = entry['displayPriority'];
    found.add((
      priority is int ? priority : 1 << 30,
      found.length,
      WatchProvider(
        id: id,
        name: name,
        logo: tmdbPicture(
          MediaImageType.cover,
          entry['logoPath'],
          _logoSize,
          server,
          cacheImages,
        ),
      ),
    ));
  }
  found.sort((a, b) {
    final byPriority = a.$1.compareTo(b.$1);
    return byPriority != 0 ? byPriority : a.$2.compareTo(b.$2);
  });
  return [
    for (final (_, _, provider) in found.take(maxWatchProviders)) provider,
  ];
}

List<WatchRegion> _watchRegions(
  Object? value,
  SeerrServer server,
  bool? cacheImages,
) {
  if (value is! List<Object?>) return const [];
  final seen = <String>{};
  final found = <WatchRegion>[];
  for (final entry in value) {
    if (entry is! JsonObject) continue;
    final code = entry['iso_3166_1'];
    if (code is! String || !isRegionCode(code) || !seen.add(code)) continue;
    final region = WatchRegion(
      code: code,
      link: _watchLink(entry['link']),
      stream: _providers(entry['flatrate'], server, cacheImages),
      buy: _providers(entry['buy'], server, cacheImages),
    );
    if (region.isListed) found.add(region);
    if (found.length == maxWatchRegions) break;
  }
  return found;
}

TitleFacts titleFactsOf(
  JsonObject object,
  DiscoveryMediaType type, {
  required SeerrServer server,
  required bool? cacheImages,
}) {
  final movie = type == DiscoveryMediaType.movie;
  final runtimes = object['episodeRunTime'];
  return TitleFacts(
    tagline: _text(object['tagline'], longest: 300),
    overview: _text(object['overview']),
    genres: _facets(object['genres'], DiscoveryFacetKind.genre),
    studios: movie
        ? _facets(object['productionCompanies'], DiscoveryFacetKind.studio)
        : const [],
    networks: movie
        ? const []
        : _facets(object['networks'], DiscoveryFacetKind.network),
    runtimeMinutes: movie
        ? _minutes(object['runtime'])
        : runtimes is List<Object?> && runtimes.isNotEmpty
        ? _minutes(runtimes.first)
        : null,
    status: _status(object['status']),
    releaseDate: _day(object[movie ? 'releaseDate' : 'firstAirDate']),
    backdrop: tmdbPicture(
      MediaImageType.fanart,
      object['backdropPath'],
      _backdropSize,
      server,
      cacheImages,
    ),
    videos: _videos(object['relatedVideos']),
    watch: _watchRegions(object['watchProviders'], server, cacheImages),
  );
}
