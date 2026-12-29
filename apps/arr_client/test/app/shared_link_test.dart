library;

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/navigation/shared_link.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

(String?, String?) read(String shared) {
  final location = sharedLocation(shared);
  if (location == null) return (null, null);
  final uri = Uri.parse(location);
  expect(uri.path, searchLocation);
  expect(
    uri.queryParameters.keys.toSet().difference({'term', 'kind'}),
    isEmpty,
  );
  return (uri.queryParameters['term'], uri.queryParameters['kind']);
}

void main() {
  group('an IMDb link', () {
    for (final host in ['imdb.com', 'www.imdb.com', 'm.imdb.com']) {
      test('on $host gives the id and no kind', () {
        expect(read('https://$host/title/tt0133093/'), (
          'imdb:tt0133093',
          null,
        ));
      });
    }

    test('without the trailing slash, with a query, a fragment or a page', () {
      for (final link in [
        'https://www.imdb.com/title/tt0133093',
        'https://www.imdb.com/title/tt0133093/?ref_=fn_al_tt_1',
        'https://www.imdb.com/title/tt0133093/#cast',
        'https://www.imdb.com/title/tt0133093/reference',
        'https://www.imdb.com/title/tt0133093/reference/',
        'HTTPS://WWW.IMDB.COM/title/tt0133093/',
      ]) {
        expect(read(link), ('imdb:tt0133093', null), reason: link);
      }
    });

    test('takes ids of seven to ten digits and no others', () {
      expect(read('https://imdb.com/title/tt1234567'), (
        'imdb:tt1234567',
        null,
      ));
      expect(read('https://imdb.com/title/tt1234567890'), (
        'imdb:tt1234567890',
        null,
      ));
      for (final id in [
        'tt123456',
        'tt12345678901',
        'tt',
        'tt12a4567',
        'nm0000206',
        'TT0133093',
      ]) {
        expect(
          read('https://imdb.com/title/$id/').$1,
          isNot(startsWith('imdb:')),
          reason: id,
        );
      }
    });

    test('takes a page of up to twenty lowercase letters', () {
      expect(read('https://imdb.com/title/tt0133093/${'a' * 20}'), (
        'imdb:tt0133093',
        null,
      ));
      expect(
        read('https://imdb.com/title/tt0133093/${'a' * 21}').$1,
        isNot(startsWith('imdb:')),
      );
      expect(
        read('https://imdb.com/title/tt0133093/a').$1,
        startsWith('imdb:'),
      );
      expect(
        read('https://imdb.com/title/tt0133093/A').$1,
        isNot(startsWith('imdb:')),
      );
    });

    test('of anything but a title is not a title link', () {
      for (final path in [
        '/name/nm0000206/',
        '/title/',
        '/title',
        '/chart/top/',
        '/title/tt0133093/a/b',
        '/title/tt0133093/reference/extra',
        '/title/tt0133093/ref%5F',
        '/title/tt0133093/9',
        '/xtitle/tt0133093/',
        '/title/tt0133093x',
      ]) {
        expect(
          read('https://www.imdb.com$path').$1,
          isNot(startsWith('imdb:')),
          reason: path,
        );
      }
    });
  });

  group('a TMDB link', () {
    for (final host in ['themoviedb.org', 'www.themoviedb.org']) {
      test('on $host to a movie gives the id and the movie kind', () {
        expect(read('https://$host/movie/603'), ('tmdb:603', 'movie'));
      });

      test('on $host to a show gives the id and the series kind', () {
        expect(read('https://$host/tv/1399'), ('tmdb:1399', 'series'));
      });
    }

    test('with a slug, a slash, a query or a page of the title', () {
      for (final (link, term, kind) in [
        (
          'https://www.themoviedb.org/movie/603-the-matrix',
          'tmdb:603',
          'movie',
        ),
        (
          'https://www.themoviedb.org/movie/603-the-matrix/',
          'tmdb:603',
          'movie',
        ),
        ('https://www.themoviedb.org/movie/603/', 'tmdb:603', 'movie'),
        (
          'https://www.themoviedb.org/movie/603?language=fr-FR',
          'tmdb:603',
          'movie',
        ),
        (
          'https://www.themoviedb.org/tv/1399-game-of-thrones',
          'tmdb:1399',
          'series',
        ),
        ('https://www.themoviedb.org/tv/1399/season/1', 'tmdb:1399', 'series'),
        (
          'https://www.themoviedb.org/tv/1399-game-of-thrones/seasons',
          'tmdb:1399',
          'series',
        ),
        ('https://www.themoviedb.org/movie/603#cast', 'tmdb:603', 'movie'),
      ]) {
        expect(read(link), (term, kind), reason: link);
      }
    });

    test('takes ids of one to nine digits without a leading zero', () {
      expect(read('https://themoviedb.org/movie/1'), ('tmdb:1', 'movie'));
      expect(read('https://themoviedb.org/movie/999999999'), (
        'tmdb:999999999',
        'movie',
      ));
      for (final id in ['0', '01', '1000000000', 'abc', '-5', '603x']) {
        expect(
          read('https://themoviedb.org/movie/$id').$1,
          isNot(startsWith('tmdb:')),
          reason: id,
        );
      }
    });

    test('with more than one slash at the end is not a title link', () {
      for (final link in [
        'https://www.themoviedb.org/movie/603//',
        'https://www.themoviedb.org/tv/1399/season//',
        'https://www.imdb.com/title/tt0133093//',
        'https://www.imdb.com/title/tt0133093/reference//',
        'https://thetvdb.com/dataset/series/81189//',
      ]) {
        expect(read(link).$1, isNull, reason: link);
      }
    });

    test('with an escape or an underscore in a page is not a title link', () {
      for (final page in ['a%20b', 'a_b', 'A', '%41', 'a.b', 'a+b']) {
        expect(
          read('https://www.themoviedb.org/tv/1399/$page').$1,
          isNot(startsWith('tmdb:')),
          reason: page,
        );
      }
      expect(read('https://www.themoviedb.org/tv/1399/a-b0').$1, 'tmdb:1399');
    });

    test('of anything but a movie or a show is not a title link', () {
      for (final path in [
        '/person/6384',
        '/movie',
        '/movie/',
        '/tv',
        '/movies/603',
        '/collection/2344',
        '/movie/603/a/b/c/d',
        '/movie/603-The-Matrix',
        '/movie/603-the_matrix',
        '/movie/603-%C3%A9',
        '/movie/603/season/%00',
        '/en/movie/603',
        '/MOVIE/603',
      ]) {
        expect(
          read('https://www.themoviedb.org$path').$1,
          isNot(startsWith('tmdb:')),
          reason: path,
        );
      }
    });
  });

  group('a TheTVDB link', () {
    for (final host in ['thetvdb.com', 'www.thetvdb.com']) {
      test('on $host to a dataset series gives the id and the series kind', () {
        expect(read('https://$host/dataset/series/81189'), (
          'tvdb:81189',
          'series',
        ));
      });

      test('on $host to a series names the series by its slug', () {
        expect(read('https://$host/series/breaking-bad'), (
          'breaking bad',
          'series',
        ));
      });

      test('on $host to a movie names the movie by its slug', () {
        expect(read('https://$host/movies/the-matrix'), (
          'the matrix',
          'movie',
        ));
      });
    }

    test('with a slash, a query or a page of the series', () {
      for (final (link, term, kind) in [
        ('https://thetvdb.com/series/breaking-bad/', 'breaking bad', 'series'),
        (
          'https://thetvdb.com/series/breaking-bad?tab=seasons',
          'breaking bad',
          'series',
        ),
        (
          'https://thetvdb.com/series/breaking-bad/seasons/official/1',
          'breaking bad',
          'series',
        ),
        ('https://thetvdb.com/movies/the-matrix/', 'the matrix', 'movie'),
        ('https://thetvdb.com/dataset/series/81189/', 'tvdb:81189', 'series'),
        ('https://thetvdb.com/series/24', '24', 'series'),
      ]) {
        expect(read(link), (term, kind), reason: link);
      }
    });

    test('takes dataset ids of one to nine digits without a leading zero', () {
      expect(read('https://thetvdb.com/dataset/series/999999999'), (
        'tvdb:999999999',
        'series',
      ));
      expect(read('https://thetvdb.com/dataset/series/1'), (
        'tvdb:1',
        'series',
      ));
      for (final id in ['0', '01', '1000000000', 'abc', '8x']) {
        expect(
          read('https://thetvdb.com/dataset/series/$id').$1,
          isNot(startsWith('tvdb:')),
          reason: id,
        );
      }
    });

    test('of anything but a series or a movie is not a title link', () {
      for (final path in [
        '/',
        '/people/123',
        '/people/some-name',
        '/dataset/movies/123',
        '/series',
        '/series/',
        '/series/-leading',
        '/series/Breaking-Bad',
        '/series/breaking_bad',
        '/series/breaking%20bad',
        '/movie/the-matrix',
      ]) {
        expect(read('https://thetvdb.com$path').$1, isNull, reason: path);
      }
    });
  });

  group('a link that is not trusted', () {
    test('on any other host is not followed', () {
      for (final host in [
        'evil.com',
        'imdb.com.evil.com',
        'evilimdb.com',
        'notimdb.com',
        'imdb.org',
        'a.imdb.com',
        'api.themoviedb.org',
        'themoviedb.org.evil.com',
        'thetvdb.net',
        'xthetvdb.com',
        'imdb.com.',
        'localhost',
        '127.0.0.1',
        '[::1]',
      ]) {
        final (term, kind) = read(
          'https://$host/title/tt0133093/ https://$host/movie/603 https://$host/series/dune',
        );
        expect(term, isNull, reason: host);
        expect(kind, isNull, reason: host);
      }
    });

    test('with a name before the host is not followed', () {
      for (final link in [
        'https://themoviedb.org@evil.com/movie/603',
        'https://imdb.com@evil.com/title/tt0133093/',
        'https://thetvdb.com:x@evil.com/dataset/series/81189',
        'https://user@www.imdb.com/title/tt0133093/',
        'https://user:pass@www.imdb.com/title/tt0133093/',
        'https://:@www.imdb.com/title/tt0133093/',
        'https://imdb.com%40evil.com/title/tt0133093/',
        r'https://evil.com\@imdb.com/title/tt0133093/',
        r'https://evil.com\.imdb.com/title/tt0133093/',
        'https://evil.com#@imdb.com/title/tt0133093/',
        'https://evil.com?@imdb.com/title/tt0133093/',
      ]) {
        expect(read(link).$1, isNot(startsWith('imdb:')), reason: link);
        expect(read(link).$1, isNot(startsWith('tmdb:')), reason: link);
        expect(read(link).$1, isNot(startsWith('tvdb:')), reason: link);
      }
    });

    test('with a port is not followed', () {
      for (final link in [
        'https://www.imdb.com:8443/title/tt0133093/',
        'https://www.themoviedb.org:80/movie/603',
        'https://thetvdb.com:1/dataset/series/81189',
        'https://www.imdb.com:99999999999999999999/title/tt0133093/',
      ]) {
        expect(read(link).$1, isNot(startsWith('imdb:')), reason: link);
        expect(read(link).$1, isNot(startsWith('tmdb:')), reason: link);
        expect(read(link).$1, isNot(startsWith('tvdb:')), reason: link);
      }
    });

    test('on the port of https is the same as none, and an escape of a '
        'letter is the letter', () {
      expect(read('https://www.imdb.com:443/title/tt0133093/'), (
        'imdb:tt0133093',
        null,
      ));
      expect(read('https://www.imdb.com/%74itle/tt0133093/'), (
        'imdb:tt0133093',
        null,
      ));
    });

    test('on another scheme is not followed', () {
      for (final link in [
        'http://www.imdb.com/title/tt0133093/',
        'ftp://www.imdb.com/title/tt0133093/',
        'javascript://www.imdb.com/title/tt0133093/',
        'intent://www.imdb.com/title/tt0133093/',
        'file://www.imdb.com/title/tt0133093/',
        'data://www.imdb.com/title/tt0133093/',
        'httpss://www.imdb.com/title/tt0133093/',
        'xhttps://www.imdb.com/title/tt0133093/',
        '//www.imdb.com/title/tt0133093/',
        'www.imdb.com/title/tt0133093/',
        'imdb.com/title/tt0133093/',
        'https:/www.imdb.com/title/tt0133093/',
        'https:www.imdb.com/title/tt0133093/',
      ]) {
        expect(read(link).$1, isNot(startsWith('imdb:')), reason: link);
      }
    });

    test('that does not parse is not followed', () {
      for (final link in [
        'https://',
        'https://[',
        'https://%',
        'https://www.imdb.com/%zz/title/tt0133093/',
        'https://[v1.é]/title/tt0133093/',
        'https://www.imdb.com/title/tt0133093/%',
      ]) {
        final (term, _) = read(link);
        expect(term, isNot(startsWith('imdb:')), reason: link);
      }
    });

    test('with escapes in its path is not followed', () {
      for (final link in [
        'https://www.imdb.com/title/tt0133093%2F',
        'https://www.imdb.com/title%2Ftt0133093/',
        'https://www.imdb.com/title/tt0133093%2f',
        'https://www.themoviedb.org/movie/603%2Fseason',
        'https://thetvdb.com/dataset/series/81189%00',
      ]) {
        final (term, _) = read(link);
        expect(
          term,
          isNot(
            anyOf(
              startsWith('imdb:'),
              startsWith('tmdb:'),
              startsWith('tvdb:'),
            ),
          ),
          reason: link,
        );
      }
    });
  });

  group('a shared text', () {
    test('around a link gives the link', () {
      expect(
        read(
          'The Matrix (1999) https://www.imdb.com/title/tt0133093/ via IMDb',
        ),
        ('imdb:tt0133093', null),
      );
      expect(
        read(
          'Look at this:\nhttps://www.themoviedb.org/tv/1399-game-of-thrones\nso good',
        ),
        ('tmdb:1399', 'series'),
      );
    });

    test('with the link in marks or ending a sentence gives the link', () {
      for (final text in [
        '(https://www.imdb.com/title/tt0133093/)',
        '<https://www.imdb.com/title/tt0133093/>',
        '"https://www.imdb.com/title/tt0133093/"',
        "'https://www.imdb.com/title/tt0133093/'",
        '[https://www.imdb.com/title/tt0133093/]',
        'https://www.imdb.com/title/tt0133093/.',
        'https://www.imdb.com/title/tt0133093/,',
        'https://www.imdb.com/title/tt0133093/!',
        'https://www.imdb.com/title/tt0133093/?',
        'https://www.imdb.com/title/tt0133093/;',
        'https://www.imdb.com/title/tt0133093/:',
        '("https://www.imdb.com/title/tt0133093/").',
        '\thttps://www.imdb.com/title/tt0133093/\n',
        ' https://www.imdb.com/title/tt0133093/ ',
      ]) {
        expect(read(text), ('imdb:tt0133093', null), reason: text);
      }
    });

    test('with more than one link gives the first that is supported', () {
      expect(
        read(
          'https://www.imdb.com/name/nm0000206/ https://www.themoviedb.org/movie/603 https://www.imdb.com/title/tt0133093/',
        ),
        ('tmdb:603', 'movie'),
      );
      expect(
        read(
          'https://evil.com/x https://www.imdb.com/title/tt0133093/ https://www.themoviedb.org/movie/603',
        ),
        ('imdb:tt0133093', null),
      );
      expect(
        read(
          'https://themoviedb.org@evil.com/movie/1 https://www.themoviedb.org/movie/2',
        ),
        ('tmdb:2', 'movie'),
      );
    });

    test('with a link stuck to a word is not a link', () {
      expect(
        read('linkhttps://www.imdb.com/title/tt0133093/').$1,
        isNot(startsWith('imdb:')),
      );
    });

    test('without a link becomes the term of a search, as it is', () {
      expect(read('Dune'), ('Dune', null));
      expect(read('  Dune   Part   Two  '), ('Dune Part Two', null));
      expect(read('Amélie 千と千尋の神隠し'), ('Amélie 千と千尋の神隠し', null));
      expect(read('Dune\nPart Two'), ('Dune Part Two', null));
    });

    test('without a link or a word opens Search with no term', () {
      for (final text in ['', ' ', '\n\t', '\u0000', '\u0007\u0085', ' ']) {
        expect(sharedLocation(text), searchLocation, reason: text);
      }
    });

    test('drops control characters from the term', () {
      expect(read('Du\u0000ne\u0007'), ('Dune', null));
      expect(read('Du\u007fne\u0085'), ('Dune', null));
      expect(read('Du\u001fne\u009f'), ('Dune', null));
      expect(read('Du\u0080ne\u008f'), ('Dune', null));
      expect(read('Du¡ne'), ('Du¡ne', null));
      expect(read('Du~ne'), ('Du~ne', null));
    });

    test('keeps a link to another site out of the term', () {
      expect(read('https://example.com/watch?v=1'), (null, null));
      expect(read('Dune https://example.com/secret?token=abc'), ('Dune', null));
      expect(read('http://www.imdb.com/title/tt0133093/'), (null, null));
      expect(read('Dune https://themoviedb.org@evil.com/movie/603 Part Two'), (
        'Dune Part Two',
        null,
      ));
    });

    test('is cut to a term of $sharedTermLimit characters', () {
      final term = read('a' * 5000).$1!;
      expect(term.length, sharedTermLimit);
      expect(read('ab ' * 100).$1!.length, lessThanOrEqualTo(sharedTermLimit));
    });

    test('is cut without breaking a character', () {
      final text = '😀' * 300;
      final term = read(text).$1!;
      expect(term.runes.length, sharedTermLimit);
      expect(term.runes.every((rune) => rune == 0x1F600), isTrue);
    });

    test('is read only up to $sharedTextLimit characters', () {
      const link = 'https://www.imdb.com/title/tt0133093/';
      expect(read('${'a ' * 1000}$link'), ('imdb:tt0133093', null));
      expect(read('${' ' * sharedTextLimit}$link'), (null, null));
      expect(
        read('${'a' * sharedTextLimit}$link').$1,
        isNot(startsWith('imdb:')),
      );
      expect(read('${' ' * (sharedTextLimit - link.length)}$link'), (
        'imdb:tt0133093',
        null,
      ));
      expect(
        read('${' ' * (sharedTextLimit - link.length + 10)}$link').$1,
        isNull,
      );
      const bare = 'https://www.imdb.com/title/tt0133093';
      expect(read('${' ' * (sharedTextLimit - bare.length)}$bare'), (
        'imdb:tt0133093',
        null,
      ));
      expect(
        read('${' ' * (sharedTextLimit - bare.length + 1)}$bare').$1,
        isNull,
      );
      expect(read('${' ' * (sharedTextLimit - bare.length)}$bare tail'), (
        'imdb:tt0133093',
        null,
      ));
    });

    test('drops a word of nothing but control characters', () {
      expect(read('Dune \u0007 Part \u0000\u0001 Two'), (
        'Dune Part Two',
        null,
      ));
    });

    test('has no space at the end of the term it was cut to', () {
      final term = read('${'a' * (sharedTermLimit - 1)} b').$1!;
      expect(term, 'a' * (sharedTermLimit - 1));
    });

    test('is cut to the term limit and not one more', () {
      expect(read('a' * (sharedTermLimit + 1)).$1, 'a' * sharedTermLimit);
      expect(read('a' * sharedTermLimit).$1, 'a' * sharedTermLimit);
      expect(read('a' * (sharedTermLimit - 1)).$1, 'a' * (sharedTermLimit - 1));
    });

    test('of a very long link does not slow down or give a title', () {
      final long = 'https://www.themoviedb.org/movie/603-${'a' * 4000}';
      final watch = Stopwatch()..start();
      final found = read(long);
      expect(watch.elapsedMilliseconds, lessThan(1000));
      expect(found.$1, isNot(startsWith('tmdb:')));
      final deep = 'https://www.themoviedb.org/movie/603${'/a' * 1500}';
      expect(read(deep).$1, isNot(startsWith('tmdb:')));
    });

    test('with a slug too long is not a title link', () {
      final slug = 'a' * 101;
      expect(read('https://thetvdb.com/series/$slug').$1, isNot('a' * 101));
      expect(read('https://thetvdb.com/series/${'a' * 100}').$1, 'a' * 100);
      expect(
        read('https://www.themoviedb.org/movie/603-${'a' * 101}').$1,
        isNot(startsWith('tmdb:')),
      );
      expect(
        read('https://www.themoviedb.org/movie/603-${'a' * 100}').$1,
        'tmdb:603',
      );
    });

    test('with a path of more than three more pages is not a title link', () {
      expect(read('https://www.themoviedb.org/tv/1399/a/b/c').$1, 'tmdb:1399');
      expect(
        read('https://www.themoviedb.org/tv/1399/a/b/c/d').$1,
        isNot(startsWith('tmdb:')),
      );
      expect(
        read('https://www.themoviedb.org/tv/1399/${'a' * 30}').$1,
        'tmdb:1399',
      );
      expect(
        read('https://www.themoviedb.org/tv/1399/${'a' * 31}').$1,
        isNot(startsWith('tmdb:')),
      );
    });
  });

  test('the limits are 4096 and 120 characters', () {
    expect(sharedTextLimit, 4096);
    expect(sharedTermLimit, 120);
    expect(read('a' * 4096).$1, 'a' * 120);
    expect(read('${'a' * 4095} https://themoviedb.org/movie/1').$1, 'a' * 120);
  });

  group('a link to a trusted site that is not a title', () {
    test('is ignored and opens nothing', () {
      for (final link in [
        'https://www.imdb.com/title/tt0133093/reviews/x',
        'https://www.imdb.com/name/nm0000206/',
        'https://www.imdb.com/',
        'https://www.themoviedb.org/movie/top-rated',
        'https://www.themoviedb.org/person/6384',
        'https://www.themoviedb.org/list/1',
        'https://thetvdb.com/people/123',
        'https://thetvdb.com/series/the-wire/seasons/1/a/b/c',
        'https://themoviedb.org',
      ]) {
        expect(sharedLocation(link), isNull, reason: link);
        expect(sharedLocation('Look at $link now'), isNull, reason: link);
        expect(sharedLocation('Dune $link'), isNull, reason: link);
      }
    });

    test('does not hide a title link that follows it', () {
      expect(
        read(
          'https://www.imdb.com/name/nm0000206/ https://www.imdb.com/title/tt0133093/',
        ).$1,
        'imdb:tt0133093',
      );
    });

    test('is not met when the host only looks like a trusted one', () {
      for (final link in [
        'https://themoviedb.org.evil.com/person/1',
        'https://themoviedb.org@evil.com/person/1',
        'https://evil.com/person/1',
        'https://www.imdb.com:8443/name/nm1/',
        'http://www.imdb.com/name/nm1/',
      ]) {
        expect(sharedLocation(link), searchLocation, reason: link);
      }
    });
  });

  test('searchTermLocation names the kind only when it is given', () {
    expect(searchTermLocation('Dune'), '/search?term=Dune');
    expect(
      Uri.parse(searchTermLocation('tmdb:1', kind: MediaKind.movie))
          .queryParameters,
      {'term': 'tmdb:1', 'kind': 'movie'},
    );
  });
}
