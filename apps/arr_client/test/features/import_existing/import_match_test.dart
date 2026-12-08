library;

import 'package:arr_client/features/import_existing/import_match.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  group('folder names', () {
    test('keep the title and take a trailing year', () {
      expect(folderTitle('Andor (2022)'), (title: 'Andor', year: 2022));
      expect(folderTitle('Andor [2022]'), (title: 'Andor', year: 2022));
      expect(folderTitle('Andor.2022'), (title: 'Andor', year: 2022));
      expect(folderTitle('Andor'), (title: 'Andor', year: null));
      expect(folderTitle('  Andor  '), (title: 'Andor', year: null));
    });

    test('are not only a year', () {
      expect(folderTitle('1923'), (title: '1923', year: null));
      expect(folderTitle('2012 (2009)'), (title: '2012', year: 2009));
    });

    test('compare without case, punctuation or underscores', () {
      expect(normalisedName('Doctor_Who'), 'doctor who');
      expect(
        normalisedName("Marvel's  Agents: of S.H.I.E.L.D."),
        'marvel s agents of s h i e l d',
      );
    });
  });

  group('the best match', () {
    test('is nothing when the lookup found nothing', () {
      expect(bestMatch('Andor', const []), (best: null, kind: null));
    });

    test('is the one with the folder name, even when it is not first', () {
      final candidates = [
        series('Severance Rebooted', tvdbId: 2),
        series('Severance', tvdbId: 3),
      ];

      final found = bestMatch('Severance', candidates);

      expect(found.best, candidates[1]);
      expect(found.kind, MatchKind.exact);
    });

    test(
      'keeps the year of the folder apart from a series of the same name',
      () {
        final candidates = [
          series('Doctor Who', tvdbId: 1, year: 1963),
          series('Doctor Who', tvdbId: 2, year: 2005),
        ];

        expect(bestMatch('Doctor Who (2005)', candidates).best, candidates[1]);
        expect(bestMatch('Doctor Who', candidates).best, candidates[0]);
      },
    );

    test('takes a title that contains its own year', () {
      final candidates = [
        series('Doctor Who (2023)', tvdbId: 1, year: 2024),
        series('Doctor Who', tvdbId: 2, year: 1963),
      ];

      final found = bestMatch('Doctor Who (2023)', candidates);

      expect(found.best, candidates[0]);
      expect(found.kind, MatchKind.exact);
    });

    test('is the first result, as a guess, when no name is the same', () {
      final candidates = [
        series('The Looney Tunes Show', tvdbId: 1),
        series('The Secret Show', tvdbId: 2),
      ];

      final found = bestMatch('Nonexistent Show', candidates);

      expect(found.best, candidates.first);
      expect(found.kind, MatchKind.guess);
    });

    test('knows a series the library holds', () {
      expect(inLibrary(series('A', tvdbId: 1, held: true)), isTrue);
      expect(inLibrary(series('A', tvdbId: 1)), isFalse);
    });
  });

  group('the best match for movies', () {
    test('a name two movies share is a guess, never a sure match', () {
      final candidates = [
        movie('Big Buck Bunny', tmdbId: 1, year: 2008),
        movie('Big Buck Bunny', tmdbId: 2),
      ];

      final found = bestMatch(
        'Big Buck Bunny',
        candidates,
        unclearIsGuess: true,
      );

      expect(found.best, candidates.first);
      expect(found.kind, MatchKind.guess);
    });

    test('the series rule is unchanged when it is not asked for', () {
      final candidates = [
        movie('Big Buck Bunny', tmdbId: 1, year: 2008),
        movie('Big Buck Bunny', tmdbId: 2),
      ];

      expect(bestMatch('Big Buck Bunny', candidates).kind, MatchKind.exact);
    });

    test('the year of the folder settles a shared name', () {
      final candidates = [
        movie('Big Buck Bunny', tmdbId: 2),
        movie('Big Buck Bunny', tmdbId: 1, year: 2008),
      ];

      final found = bestMatch(
        'Big Buck Bunny (2008)',
        candidates,
        unclearIsGuess: true,
      );

      expect(found.best, candidates[1]);
      expect(found.kind, MatchKind.exact);
    });

    test('a different year is only a guess', () {
      final candidates = [movie('Sintel', tmdbId: 1, year: 2010)];

      final found = bestMatch(
        'Sintel (2015)',
        candidates,
        unclearIsGuess: true,
      );

      expect(found.kind, MatchKind.guess);
    });

    test('a movie is known by its TMDb number', () {
      expect(identityOf(movie('A', tmdbId: 5)), 5);
      expect(identityOf(series('A', tvdbId: 6)), 6);
    });

    test('an artist is known by its MusicBrainz id', () {
      expect(identityOf(artist('A', mbid: 'abc')), 'abc');
    });

    test('several artists of one name are a guess, one is clear', () {
      final many = [artist('Nirvana', mbid: 'a'), artist('Nirvana', mbid: 'b')];

      expect(
        bestMatch('Nirvana', many, unclearIsGuess: true).kind,
        MatchKind.guess,
      );
      expect(
        bestMatch('Nirvana', [many.first], unclearIsGuess: true).kind,
        MatchKind.exact,
      );
    });
  });
}
