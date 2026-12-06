import 'package:core/core.dart';

enum MovieLinkSite { tmdb, imdb, trakt, trailer }

final class MovieLink {
  const MovieLink(this.site, this.url);

  final MovieLinkSite site;

  final Uri url;
}

List<MovieLink> movieLinks(MovieIds ids) {
  final tmdb = ids.tmdb;
  final imdb = ids.imdb;
  final trailer = ids.trailer;
  return [
    if (tmdb != null)
      MovieLink(
        MovieLinkSite.tmdb,
        Uri.https('www.themoviedb.org', '/movie/$tmdb'),
      ),
    if (imdb != null)
      MovieLink(MovieLinkSite.imdb, Uri.https('www.imdb.com', '/title/$imdb/')),
    if (tmdb != null)
      MovieLink(
        MovieLinkSite.trakt,
        Uri.https('trakt.tv', '/search/tmdb/$tmdb', {'id_type': 'movie'}),
      ),
    if (trailer != null)
      MovieLink(
        MovieLinkSite.trailer,
        Uri.https('www.youtube.com', '/watch', {'v': trailer}),
      ),
  ];
}
