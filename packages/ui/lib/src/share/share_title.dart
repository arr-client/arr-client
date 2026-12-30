library;

import 'package:core/core.dart';

import '../l10n/generated/ui_localizations.dart';

const shareTitleLimit = 120;

enum ShareKind { film, show, album, book }

final _control = RegExp(r'[\u0000-\u001f\u007f-\u009f]');

final _spaces = RegExp(r'\s+');

final _musicBrainz = RegExp(
  r'^/(release-group|release)/'
  r'([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})/?$',
);

final _openLibrary = RegExp(
  r'^/(works/OL[0-9]{1,12}W|books/OL[0-9]{1,12}M)/?$',
);

final _goodreads = RegExp(
  r'^/book/show/([1-9][0-9]{0,11})(?:[.-][A-Za-z0-9_-]*)?/?$',
);

final class ShareTitle {
  const ShareTitle({
    required this.title,
    required this.kind,
    this.year,
    this.link,
  });

  factory ShareTitle.ofMovie(Movie movie) => ShareTitle(
    title: movie.title,
    kind: ShareKind.film,
    year: movie.year,
    link: _tmdb('movie', movie.ids.tmdb),
  );

  factory ShareTitle.ofSeries(Series series) => ShareTitle(
    title: series.title,
    kind: ShareKind.show,
    year: series.year ?? series.firstAired?.year,
    link: _tmdb('tv', series.ids.tmdb) ?? _tvdb(series.ids.tvdb),
  );

  factory ShareTitle.ofAlbum(Album album) => ShareTitle(
    title: album.title,
    kind: ShareKind.album,
    year: album.year ?? album.releaseDate?.year,
    link: _musicBrainzLink(album.links),
  );

  factory ShareTitle.ofBook(Book book) => ShareTitle(
    title: book.title,
    kind: ShareKind.book,
    year: book.year ?? book.releaseDate?.year,
    link: _bookLink(book.links),
  );

  factory ShareTitle.ofDiscovery(DiscoveryTitle title) {
    final film = title.mediaType == DiscoveryMediaType.movie;
    return ShareTitle(
      title: title.title,
      kind: film ? ShareKind.film : ShareKind.show,
      year: title.year,
      link: _tmdb(film ? 'movie' : 'tv', title.tmdbId),
    );
  }

  final String title;

  final ShareKind kind;

  final int? year;

  final Uri? link;

  String text(UiLocalizations strings) {
    final name = _cleaned(title);
    final year = switch (this.year) {
      final value? when value > 0 && value < 10000 => '$value',
      _ => null,
    };
    final link = this.link;
    if (link == null) {
      return year == null ? name : strings.shareNameYear(name, year);
    }
    final first = year == null
        ? strings.shareLineNoYear(name, kind.name)
        : strings.shareLine(name, year, kind.name);
    return '$first\n$link';
  }
}

String _cleaned(String text) {
  final plain = text.replaceAll(_control, ' ').replaceAll(_spaces, ' ').trim();
  return String.fromCharCodes(plain.runes.take(shareTitleLimit)).trim();
}

Uri? _tmdb(String path, int? id) => id == null || id <= 0
    ? null
    : Uri.https('www.themoviedb.org', '/$path/$id');

Uri? _tvdb(int? id) => id == null || id <= 0
    ? null
    : Uri.https('thetvdb.com', '/dataset/series/$id');

bool _plain(Uri url) =>
    url.scheme == 'https' && !url.hasPort && url.userInfo.isEmpty;

Uri? _musicBrainzLink(List<ArtistLink> links) {
  for (final link in links) {
    final url = link.url;
    if (!_plain(url)) continue;
    if (url.host != 'musicbrainz.org' && url.host != 'www.musicbrainz.org') {
      continue;
    }
    if (_musicBrainz.firstMatch(url.path) case final match?) {
      return Uri.https('musicbrainz.org', '/${match[1]}/${match[2]}');
    }
  }
  return null;
}

Uri? _bookLink(List<ArtistLink> links) {
  Uri? goodreads;
  for (final link in links) {
    final url = link.url;
    if (!_plain(url)) continue;
    switch (url.host) {
      case 'openlibrary.org' || 'www.openlibrary.org':
        if (_openLibrary.firstMatch(url.path) case final match?) {
          return Uri.https('openlibrary.org', '/${match[1]}');
        }
      case 'goodreads.com' || 'www.goodreads.com':
        if (_goodreads.firstMatch(url.path) case final match?) {
          goodreads ??= Uri.https(
            'www.goodreads.com',
            '/book/show/${match[1]}',
          );
        }
    }
  }
  return goodreads;
}
