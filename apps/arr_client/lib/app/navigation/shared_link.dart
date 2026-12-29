library;

import 'package:core/core.dart';

import 'locations.dart';

const sharedTextLimit = 4096;

const sharedTermLimit = 120;

enum _Site { imdb, tmdb, tvdb }

const _hosts = {
  'imdb.com': _Site.imdb,
  'www.imdb.com': _Site.imdb,
  'm.imdb.com': _Site.imdb,
  'themoviedb.org': _Site.tmdb,
  'www.themoviedb.org': _Site.tmdb,
  'thetvdb.com': _Site.tvdb,
  'www.thetvdb.com': _Site.tvdb,
};

const _more = r'(?:/[a-z0-9-]{1,30}){0,3}/?$';

final _imdbTitle = RegExp(r'^/title/(tt[0-9]{7,10})(?:/[a-z]{1,20})?/?$');

final _tmdbTitle = RegExp(
  r'^/(movie|tv)/([1-9][0-9]{0,8})(?:-[a-z0-9-]{0,100})?' + _more,
);

final _tvdbDataset = RegExp(r'^/dataset/series/([1-9][0-9]{0,8})/?$');

final _tvdbSlug = RegExp(
  r'^/(series|movies)/([a-z0-9][a-z0-9-]{0,99})' + _more,
);

final _control = RegExp(r'[\u0000-\u001f\u007f-\u009f]');

final _spaces = RegExp(r'\s+');

typedef _Found = ({String term, MediaKind? kind});

String sharedLocation(String shared) {
  final text = shared.length > sharedTextLimit
      ? shared.substring(0, sharedTextLimit)
      : shared;
  final tokens = text.split(_spaces);
  for (final token in tokens) {
    if (_titleOf(token) case final found?) {
      return searchTermLocation(found.term, kind: found.kind);
    }
  }
  final words = [
    for (final token in tokens)
      if (!token.contains('://')) token.replaceAll(_control, ''),
  ].where((word) => word.isNotEmpty).join(' ');
  final term = String.fromCharCodes(words.runes.take(sharedTermLimit)).trim();
  return term.isEmpty ? searchLocation : searchTermLocation(term);
}

_Found? _titleOf(String token) {
  var link = token;
  while (link.isNotEmpty && '([<"\''.contains(link[0])) {
    link = link.substring(1);
  }
  while (link.isNotEmpty && ')]>"\'.,;:!'.contains(link[link.length - 1])) {
    link = link.substring(0, link.length - 1);
  }
  if (!link.toLowerCase().startsWith('https://')) return null;
  final uri = tryReadUri(link);
  if (uri == null || uri.hasPort || uri.userInfo.isNotEmpty) return null;
  final path = uri.path;
  switch (_hosts[uri.host]) {
    case _Site.imdb:
      final match = _imdbTitle.firstMatch(path);
      return match == null ? null : (term: 'imdb:${match[1]}', kind: null);
    case _Site.tmdb:
      final match = _tmdbTitle.firstMatch(path);
      if (match == null) return null;
      return (
        term: 'tmdb:${match[2]}',
        kind: match[1] == 'movie' ? MediaKind.movie : MediaKind.series,
      );
    case _Site.tvdb:
      if (_tvdbDataset.firstMatch(path) case final match?) {
        return (term: 'tvdb:${match[1]}', kind: MediaKind.series);
      }
      final match = _tvdbSlug.firstMatch(path);
      if (match == null) return null;
      return (
        term: match[2]!.replaceAll('-', ' '),
        kind: match[1] == 'movies' ? MediaKind.movie : MediaKind.series,
      );
    case null:
      return null;
  }
}
