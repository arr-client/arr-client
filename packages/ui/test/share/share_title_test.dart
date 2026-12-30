import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/ui.dart';

const _instance = 'Home Server; apikey=SECRET-KEY';
const _path = '/mnt/secret-share/Films/Dune';
const _address = 'http://192.168.7.7:7878/radarr';

ItemRef _ref(MediaKind kind) =>
    ItemRef(instanceId: _instance, kind: kind, remoteId: 1);

Uri _evil(String host) => Uri.parse('https://$host/?apikey=SECRET-KEY');

Movie _movie({String title = 'Dune: Part Two', int? year = 2024, int? tmdb}) =>
    Movie(
      ref: _ref(MediaKind.movie),
      title: title,
      sortTitle: title,
      monitored: true,
      state: ItemState.missing,
      year: year,
      path: _path,
      qualityProfileId: 4,
      ids: MovieIds(tmdb: tmdb, imdb: 'tt1160419'),
    );

Series _series({int? tmdb, int? tvdb, int? year = 2008}) => Series(
  ref: _ref(MediaKind.series),
  title: 'Breaking Bad',
  sortTitle: 'breaking bad',
  monitored: true,
  state: ItemState.missing,
  year: year,
  path: _path,
  qualityProfileId: 4,
  ids: SeriesIds(tmdb: tmdb, tvdb: tvdb),
);

Album _album(List<ArtistLink> links, {int? year = 1998}) => Album(
  ref: _ref(MediaKind.album),
  title: 'Mezzanine',
  sortTitle: 'mezzanine',
  monitored: true,
  state: ItemState.missing,
  year: year,
  path: _path,
  qualityProfileId: 4,
  links: links,
);

Book _book(List<ArtistLink> links, {int? year = 1965}) => Book(
  ref: _ref(MediaKind.book),
  title: 'Dune',
  sortTitle: 'dune',
  monitored: true,
  state: ItemState.missing,
  year: year,
  path: _path,
  qualityProfileId: 4,
  links: links,
);

const _mbid = '1e2e5a30-ca7a-3a9b-a1bf-9a1ae1c1a1a1';

Future<String> _text(WidgetTester tester, ShareTitle shared) async {
  late String text;
  await tester.pumpWidget(
    Localizations(
      locale: const Locale('en'),
      delegates: uiLocalizationsDelegates,
      child: Builder(
        builder: (context) {
          text = shared.text(UiLocalizations.of(context));
          return const SizedBox();
        },
      ),
    ),
  );
  return text;
}

void _expectNoSecrets(String text) {
  for (final secret in [
    _instance,
    'Home Server',
    'SECRET',
    'apikey',
    _path,
    'secret-share',
    _address,
    '192.168',
    '7878',
    'evil',
    'profile',
    'Quality',
  ]) {
    expect(text, isNot(contains(secret)), reason: secret);
  }
}

void main() {
  testWidgets('a film is its name, year and kind, then the TMDB page', (
    tester,
  ) async {
    final text = await _text(tester, ShareTitle.ofMovie(_movie(tmdb: 693134)));

    expect(
      text,
      'Dune: Part Two (2024) - a film\n'
      'https://www.themoviedb.org/movie/693134',
    );
    _expectNoSecrets(text);
  });

  testWidgets('a show uses TMDB, then TheTVDB, then no link', (tester) async {
    expect(
      await _text(
        tester,
        ShareTitle.ofSeries(_series(tmdb: 1396, tvdb: 81189)),
      ),
      'Breaking Bad (2008) - a show\nhttps://www.themoviedb.org/tv/1396',
    );
    expect(
      await _text(tester, ShareTitle.ofSeries(_series(tvdb: 81189))),
      'Breaking Bad (2008) - a show\nhttps://thetvdb.com/dataset/series/81189',
    );
    final bare = await _text(tester, ShareTitle.ofSeries(_series()));
    expect(bare, 'Breaking Bad (2008)');
    _expectNoSecrets(bare);
  });

  testWidgets('an album takes its MusicBrainz page from the server links', (
    tester,
  ) async {
    final text = await _text(
      tester,
      ShareTitle.ofAlbum(
        _album([
          ArtistLink(name: 'evil', url: _evil('evil.example')),
          ArtistLink(
            name: 'musicbrainz',
            url: Uri.parse(
              'https://musicbrainz.org/release-group/$_mbid?apikey=SECRET-KEY',
            ),
          ),
        ]),
      ),
    );

    expect(
      text,
      'Mezzanine (1998) - an album\n'
      'https://musicbrainz.org/release-group/$_mbid',
    );
    _expectNoSecrets(text);
  });

  testWidgets('a book takes Open Library first, then Goodreads', (
    tester,
  ) async {
    final both = await _text(
      tester,
      ShareTitle.ofBook(
        _book([
          ArtistLink(
            name: 'goodreads',
            url: Uri.parse('https://www.goodreads.com/book/show/234225.Dune'),
          ),
          ArtistLink(
            name: 'openlibrary',
            url: Uri.parse('https://openlibrary.org/works/OL893415W?x=SECRET'),
          ),
        ]),
      ),
    );
    expect(
      both,
      'Dune (1965) - a book\nhttps://openlibrary.org/works/OL893415W',
    );
    final goodreads = await _text(
      tester,
      ShareTitle.ofBook(
        _book([
          ArtistLink(
            name: 'goodreads',
            url: Uri.parse('https://www.goodreads.com/book/show/234225.Dune'),
          ),
        ]),
      ),
    );
    expect(
      goodreads,
      'Dune (1965) - a book\nhttps://www.goodreads.com/book/show/234225',
    );
    _expectNoSecrets(both + goodreads);
  });

  testWidgets('links that are not a public page of the title are dropped', (
    tester,
  ) async {
    for (final url in [
      'http://musicbrainz.org/release-group/$_mbid',
      'https://musicbrainz.org:8443/release-group/$_mbid',
      'https://user@musicbrainz.org/release-group/$_mbid',
      'https://musicbrainz.org.evil.example/release-group/$_mbid',
      'https://musicbrainz.org/artist/$_mbid',
      'https://musicbrainz.org/release-group/not-an-id',
      'https://192.168.7.7:8686/album/1',
    ]) {
      final text = await _text(
        tester,
        ShareTitle.ofAlbum(
          _album([ArtistLink(name: 'x', url: Uri.parse(url))]),
        ),
      );
      expect(text, 'Mezzanine (1998)', reason: url);
    }
  });

  testWidgets('a title with no year and no public page is its name alone', (
    tester,
  ) async {
    final text = await _text(tester, ShareTitle.ofMovie(_movie(year: null)));

    expect(text, 'Dune: Part Two');
    _expectNoSecrets(text);
  });

  testWidgets('a title with a link but no year leaves the year out', (
    tester,
  ) async {
    final text = await _text(
      tester,
      ShareTitle.ofMovie(_movie(year: null, tmdb: 693134)),
    );

    expect(
      text,
      'Dune: Part Two - a film\nhttps://www.themoviedb.org/movie/693134',
    );
  });

  testWidgets('a discovery title is shared by its TMDB id and kind', (
    tester,
  ) async {
    for (final (type, kind, path) in [
      (DiscoveryMediaType.movie, 'a film', 'movie'),
      (DiscoveryMediaType.series, 'a show', 'tv'),
    ]) {
      final text = await _text(
        tester,
        ShareTitle.ofDiscovery(
          DiscoveryTitle(
            tmdbId: 603,
            mediaType: type,
            title: 'The Matrix',
            availability: Availability.unknown,
            availability4k: Availability.unknown,
            year: 1999,
          ),
        ),
      );
      expect(
        text,
        'The Matrix (1999) - $kind\nhttps://www.themoviedb.org/$path/603',
      );
    }
  });

  testWidgets('control characters go and a long name is cut', (tester) async {
    final text = await _text(
      tester,
      ShareTitle.ofMovie(
        _movie(title: 'Dune\n\u0000  Two\t${'x' * 300}', tmdb: 1),
      ),
    );

    final first = text.split('\n').first;
    expect(first, startsWith('Dune Two xxx'));
    expect(first, isNot(contains('\u0000')));
    expect(first.length, lessThan(shareTitleLimit + 30));
    expect(text.split('\n'), hasLength(2));
  });

  test('the name limit is the one a received share is read to', () {
    expect(shareTitleLimit, 120);
  });
}
