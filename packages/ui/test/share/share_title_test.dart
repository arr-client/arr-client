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

Series _series({
  int? tmdb,
  int? tvdb,
  int? year = 2008,
  DateTime? firstAired,
}) => Series(
  ref: _ref(MediaKind.series),
  title: 'Breaking Bad',
  sortTitle: 'breaking bad',
  monitored: true,
  state: ItemState.missing,
  year: year,
  path: _path,
  qualityProfileId: 4,
  firstAired: firstAired,
  ids: SeriesIds(tmdb: tmdb, tvdb: tvdb),
);

Album _album(
  List<ArtistLink> links, {
  int? year = 1998,
  DateTime? releaseDate,
}) => Album(
  ref: _ref(MediaKind.album),
  title: 'Mezzanine',
  sortTitle: 'mezzanine',
  monitored: true,
  state: ItemState.missing,
  year: year,
  path: _path,
  qualityProfileId: 4,
  releaseDate: releaseDate,
  links: links,
);

Book _book(List<ArtistLink> links, {int? year = 1965, DateTime? releaseDate}) =>
    Book(
      ref: _ref(MediaKind.book),
      title: 'Dune',
      sortTitle: 'dune',
      monitored: true,
      state: ItemState.missing,
      year: year,
      path: _path,
      qualityProfileId: 4,
      releaseDate: releaseDate,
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

  testWidgets('only the exact hosts and their www form are trusted', (
    tester,
  ) async {
    for (final (host, path, kind) in [
      ('evilmusicbrainz.org', '/release-group/$_mbid', ShareKind.album),
      ('musicbrainz.org.evil.org', '/release-group/$_mbid', ShareKind.album),
      ('evil.org', '/release-group/$_mbid', ShareKind.album),
      ('evilopenlibrary.org', '/works/OL893415W', ShareKind.book),
      ('evil.org', '/works/OL893415W', ShareKind.book),
      ('evilgoodreads.com', '/book/show/234225', ShareKind.book),
      ('evil.org', '/book/show/234225', ShareKind.book),
    ]) {
      final links = [ArtistLink(name: 'x', url: Uri.https(host, path))];
      final text = await _text(
        tester,
        kind == ShareKind.album
            ? ShareTitle.ofAlbum(_album(links))
            : ShareTitle.ofBook(_book(links)),
      );
      expect(text.contains('\n'), isFalse, reason: '$host$path');
    }
  });

  testWidgets('the bare and www hosts both give the same public page', (
    tester,
  ) async {
    for (final host in ['musicbrainz.org', 'www.musicbrainz.org']) {
      expect(
        await _text(
          tester,
          ShareTitle.ofAlbum(
            _album([
              ArtistLink(name: 'x', url: Uri.https(host, '/release/$_mbid')),
            ]),
          ),
        ),
        'Mezzanine (1998) - an album\nhttps://musicbrainz.org/release/$_mbid',
      );
    }
    for (final host in ['openlibrary.org', 'www.openlibrary.org']) {
      expect(
        await _text(
          tester,
          ShareTitle.ofBook(
            _book([
              ArtistLink(name: 'x', url: Uri.https(host, '/books/OL7353617M')),
            ]),
          ),
        ),
        'Dune (1965) - a book\nhttps://openlibrary.org/books/OL7353617M',
      );
    }
    for (final host in ['goodreads.com', 'www.goodreads.com']) {
      expect(
        await _text(
          tester,
          ShareTitle.ofBook(
            _book([
              ArtistLink(name: 'x', url: Uri.https(host, '/book/show/234225')),
            ]),
          ),
        ),
        'Dune (1965) - a book\nhttps://www.goodreads.com/book/show/234225',
      );
    }
  });

  testWidgets('a link must end where an id page ends', (tester) async {
    for (final (kind, url) in [
      (ShareKind.album, 'https://musicbrainz.org/release-group/$_mbid/edit'),
      (ShareKind.album, 'https://musicbrainz.org/release/$_mbid/x'),
      (ShareKind.book, 'https://openlibrary.org/works/OL893415W/edit'),
      (ShareKind.book, 'https://openlibrary.org/works/OL893415Wx'),
      (ShareKind.book, 'https://openlibrary.org/books/OL1M/edit'),
      (ShareKind.book, 'https://www.goodreads.com/book/show/234225.Dune/edit'),
      (ShareKind.book, 'https://www.goodreads.com/book/show/234225/edit'),
      (ShareKind.book, 'https://www.goodreads.com/book/show/234225x'),
    ]) {
      final links = [ArtistLink(name: 'x', url: Uri.parse(url))];
      final text = await _text(
        tester,
        kind == ShareKind.album
            ? ShareTitle.ofAlbum(_album(links))
            : ShareTitle.ofBook(_book(links)),
      );
      expect(text.contains('\n'), isFalse, reason: url);
    }
  });

  testWidgets('a Goodreads id has no leading zero and at most 12 digits', (
    tester,
  ) async {
    for (final id in ['0', '012', '1234567890123']) {
      final text = await _text(
        tester,
        ShareTitle.ofBook(
          _book([
            ArtistLink(
              name: 'x',
              url: Uri.https('www.goodreads.com', '/book/show/$id'),
            ),
          ]),
        ),
      );
      expect(text.contains('\n'), isFalse, reason: id);
    }
    final text = await _text(
      tester,
      ShareTitle.ofBook(
        _book([
          ArtistLink(
            name: 'x',
            url: Uri.https('www.goodreads.com', '/book/show/123456789012'),
          ),
        ]),
      ),
    );
    expect(text, endsWith('/book/show/123456789012'));
  });

  testWidgets('the first matching link wins', (tester) async {
    final goodreads = await _text(
      tester,
      ShareTitle.ofBook(
        _book([
          ArtistLink(
            name: 'a',
            url: Uri.https('www.goodreads.com', '/book/show/111'),
          ),
          ArtistLink(
            name: 'b',
            url: Uri.https('www.goodreads.com', '/book/show/222'),
          ),
        ]),
      ),
    );
    expect(goodreads, endsWith('/book/show/111'));
    final musicBrainz = await _text(
      tester,
      ShareTitle.ofAlbum(
        _album([
          ArtistLink(
            name: 'a',
            url: Uri.https('musicbrainz.org', '/release/$_mbid'),
          ),
          ArtistLink(
            name: 'b',
            url: Uri.https(
              'musicbrainz.org',
              '/release-group/2e2e5a30-ca7a-3a9b-a1bf-9a1ae1c1a1a1',
            ),
          ),
        ]),
      ),
    );
    expect(musicBrainz, endsWith('/release/$_mbid'));
  });

  testWidgets('an id of zero or less is no public page', (tester) async {
    expect(
      await _text(tester, ShareTitle.ofMovie(_movie(tmdb: 0))),
      'Dune: Part Two (2024)',
    );
    expect(
      await _text(tester, ShareTitle.ofMovie(_movie(tmdb: -5))),
      'Dune: Part Two (2024)',
    );
    expect(
      await _text(tester, ShareTitle.ofSeries(_series(tmdb: 0, tvdb: 0))),
      'Breaking Bad (2008)',
    );
    expect(
      await _text(tester, ShareTitle.ofSeries(_series(tmdb: 0, tvdb: 5))),
      'Breaking Bad (2008) - a show\nhttps://thetvdb.com/dataset/series/5',
    );
    expect(
      await _text(
        tester,
        ShareTitle.ofDiscovery(
          const DiscoveryTitle(
            tmdbId: 0,
            mediaType: DiscoveryMediaType.movie,
            title: 'Zero',
            availability: Availability.unknown,
            availability4k: Availability.unknown,
          ),
        ),
      ),
      'Zero',
    );
  });

  testWidgets('a year outside 1 to 9999 is left out', (tester) async {
    for (final year in [0, -1, 10000, 99999]) {
      expect(
        await _text(tester, ShareTitle.ofMovie(_movie(year: year))),
        'Dune: Part Two',
        reason: '$year',
      );
    }
    expect(
      await _text(tester, ShareTitle.ofMovie(_movie(year: 1))),
      'Dune: Part Two (1)',
    );
    expect(
      await _text(tester, ShareTitle.ofMovie(_movie(year: 9999))),
      'Dune: Part Two (9999)',
    );
  });

  testWidgets('a name is cut to exactly 120 characters', (tester) async {
    final cut = await _text(
      tester,
      ShareTitle.ofMovie(_movie(title: 'x' * 130, year: null)),
    );
    expect(cut, 'x' * 120);
    final exact = await _text(
      tester,
      ShareTitle.ofMovie(_movie(title: 'y' * 120, year: null)),
    );
    expect(exact, 'y' * 120);
  });

  testWidgets('the cut never splits a character in two', (tester) async {
    final cut = await _text(
      tester,
      ShareTitle.ofMovie(_movie(title: '${'a' * 119}😀bbb', year: null)),
    );
    expect(cut, '${'a' * 119}😀');
    expect(cut.runes.length, 120);
  });

  testWidgets('the year falls back to the date the server knows', (
    tester,
  ) async {
    expect(
      await _text(
        tester,
        ShareTitle.ofSeries(
          _series(tmdb: 1, year: null, firstAired: DateTime.utc(2011, 4, 17)),
        ),
      ),
      startsWith('Breaking Bad (2011) - a show'),
    );
    expect(
      await _text(
        tester,
        ShareTitle.ofSeries(
          _series(tmdb: 1, year: 2000, firstAired: DateTime.utc(2011, 4, 17)),
        ),
      ),
      startsWith('Breaking Bad (2000) - a show'),
    );
    expect(
      await _text(
        tester,
        ShareTitle.ofAlbum(
          _album(const [], year: null, releaseDate: DateTime.utc(1997, 5, 5)),
        ),
      ),
      'Mezzanine (1997)',
    );
    expect(
      await _text(
        tester,
        ShareTitle.ofAlbum(
          _album(const [], year: 1998, releaseDate: DateTime.utc(1997, 5, 5)),
        ),
      ),
      'Mezzanine (1998)',
    );
    expect(
      await _text(
        tester,
        ShareTitle.ofBook(
          _book(const [], year: null, releaseDate: DateTime.utc(1966)),
        ),
      ),
      'Dune (1966)',
    );
    expect(
      await _text(
        tester,
        ShareTitle.ofBook(
          _book(const [], year: 1965, releaseDate: DateTime.utc(1966)),
        ),
      ),
      'Dune (1965)',
    );
  });

  testWidgets('a MusicBrainz path is anchored, lower case and may end in /', (
    tester,
  ) async {
    Future<String> album(String path) => _text(
      tester,
      ShareTitle.ofAlbum(
        _album([
          ArtistLink(name: 'x', url: Uri.https('musicbrainz.org', path)),
        ]),
      ),
    );
    expect(await album('/x/release/$_mbid'), 'Mezzanine (1998)');
    expect(await album('/release/${_mbid.toUpperCase()}'), 'Mezzanine (1998)');
    final groups = _mbid.split('-');
    for (var i = 0; i < groups.length; i++) {
      final upper = [
        for (var j = 0; j < groups.length; j++)
          j == i ? groups[j].toUpperCase() : groups[j],
      ].join('-');
      expect(
        await album('/release/$upper'),
        'Mezzanine (1998)',
        reason: 'group $i',
      );
    }
    expect(
      await album('/release-group/$_mbid/'),
      'Mezzanine (1998) - an album\n'
      'https://musicbrainz.org/release-group/$_mbid',
    );
  });

  testWidgets(
    'an Open Library path is anchored and its ids have 1 to 12 digits',
    (tester) async {
      Future<String> book(String path) => _text(
        tester,
        ShareTitle.ofBook(
          _book([
            ArtistLink(name: 'x', url: Uri.https('openlibrary.org', path)),
          ]),
        ),
      );
      expect(await book('/x/works/OL1W'), 'Dune (1965)');
      expect(await book('/x/books/OL1M'), 'Dune (1965)');
      expect(await book('/works/OLW'), 'Dune (1965)');
      expect(await book('/books/OLM'), 'Dune (1965)');
      expect(await book('/works/OL1234567890123W'), 'Dune (1965)');
      expect(await book('/books/OL1234567890123M'), 'Dune (1965)');
      expect(
        await book('/works/OL123456789012W'),
        'Dune (1965) - a book\nhttps://openlibrary.org/works/OL123456789012W',
      );
      expect(
        await book('/books/OL123456789012M'),
        'Dune (1965) - a book\nhttps://openlibrary.org/books/OL123456789012M',
      );
      expect(
        await book('/works/OL1W/'),
        'Dune (1965) - a book\nhttps://openlibrary.org/works/OL1W',
      );
      expect(
        await book('/books/OL1M/'),
        'Dune (1965) - a book\nhttps://openlibrary.org/books/OL1M',
      );
    },
  );

  testWidgets('a Goodreads path is anchored and takes a plain name suffix', (
    tester,
  ) async {
    Future<String> book(String path) => _text(
      tester,
      ShareTitle.ofBook(
        _book([
          ArtistLink(name: 'x', url: Uri.https('www.goodreads.com', path)),
        ]),
      ),
    );
    const page = 'Dune (1965) - a book\nhttps://www.goodreads.com/book/show/1';
    expect(await book('/x/book/show/1'), 'Dune (1965)');
    expect(await book('/book/show/1/'), page);
    expect(await book('/book/show/1.Dune'), page);
    expect(await book('/book/show/1-dune'), page);
    expect(await book('/book/show/1.'), page);
    expect(await book('/book/show/1-'), page);
    expect(await book('/book/show/1.a_b'), page);
    expect(await book('/book/show/1.a1'), page);
    expect(await book('/book/show/1.Dune-2_x'), page);
    expect(await book('/book/show/1.a b'), 'Dune (1965)');
    expect(await book('/book/show/1.a.b'), 'Dune (1965)');
    expect(await book('/book/show/1_x'), 'Dune (1965)');
  });

  testWidgets('a link that is not https does not hide a later good one', (
    tester,
  ) async {
    final text = await _text(
      tester,
      ShareTitle.ofAlbum(
        _album([
          ArtistLink(
            name: 'a',
            url: Uri.parse('http://musicbrainz.org/release/$_mbid'),
          ),
          ArtistLink(
            name: 'b',
            url: Uri.parse('https://musicbrainz.org/release/$_mbid'),
          ),
        ]),
      ),
    );
    expect(text, endsWith('https://musicbrainz.org/release/$_mbid'));
    final book = await _text(
      tester,
      ShareTitle.ofBook(
        _book([
          ArtistLink(
            name: 'a',
            url: Uri.parse('http://openlibrary.org/works/OL1W'),
          ),
          ArtistLink(
            name: 'b',
            url: Uri.parse('https://openlibrary.org/works/OL1W'),
          ),
        ]),
      ),
    );
    expect(book, endsWith('https://openlibrary.org/works/OL1W'));
  });

  testWidgets('TheTVDB id 1 and TMDB id 1 are pages', (tester) async {
    expect(
      await _text(tester, ShareTitle.ofSeries(_series(tvdb: 1))),
      'Breaking Bad (2008) - a show\nhttps://thetvdb.com/dataset/series/1',
    );
    expect(
      await _text(tester, ShareTitle.ofMovie(_movie(tmdb: 1))),
      'Dune: Part Two (2024) - a film\nhttps://www.themoviedb.org/movie/1',
    );
  });

  testWidgets('a name has no space at either end after the cut', (
    tester,
  ) async {
    expect(
      await _text(
        tester,
        ShareTitle.ofMovie(_movie(title: '${'a' * 119} b', year: null)),
      ),
      'a' * 119,
    );
    expect(
      await _text(
        tester,
        ShareTitle.ofMovie(_movie(title: ' ${'a' * 130}', year: null)),
      ),
      'a' * 120,
    );
    expect(
      await _text(tester, ShareTitle.ofMovie(_movie(title: '  Dune  '))),
      'Dune (2024)',
    );
  });

  testWidgets('control characters stop exactly at the edges of their ranges', (
    tester,
  ) async {
    Future<String> named(int unit) => _text(
      tester,
      ShareTitle.ofMovie(
        _movie(title: 'a${String.fromCharCode(unit)}b', year: null),
      ),
    );
    for (final unit in [0x00, 0x1f, 0x7f, 0x80, 0x9f, 0x20, 0xa0]) {
      expect(await named(unit), 'a b', reason: unit.toRadixString(16));
    }
    for (final unit in [0x21, 0x7e, 0xa1]) {
      expect(
        await named(unit),
        'a${String.fromCharCode(unit)}b',
        reason: unit.toRadixString(16),
      );
    }
  });
}
