import 'dart:convert';

import 'package:bazarr/src/screens/browse_view.dart';
import 'package:bazarr/src/screens/list_controllers.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

SubtitleTitle _title(
  int id,
  String title, {
  int missing = 0,
  bool? profile = true,
  String? aired,
}) => SubtitleTitle(
  media: SubtitleMedia.series(id),
  title: title,
  missingCount: missing,
  hasProfile: profile,
  lastAired: aired,
  episodeFileCount: 5,
  monitored: true,
);

List<String> _names(
  List<SubtitleTitle> titles, {
  BrowseSort sort = BrowseSort.name,
  Coverage? coverage,
  String name = '',
}) => [
  for (final title in arrangeTitles(
    titles,
    sort: sort,
    coverage: coverage,
    name: name,
  ))
    title.title,
];

void main() {
  final titles = [
    _title(1, 'Zulu', missing: 2, aired: '2001-05-01'),
    _title(2, 'alpha', aired: '2020-01-01'),
    _title(3, 'Mid', missing: 7),
    _title(4, 'Nope', profile: false, aired: '2010-01-01'),
    _title(5, 'Alpha', missing: 2, aired: '2020-01-01'),
  ];

  group('coverage', () {
    test('puts a title without a profile first, then what is missing', () {
      expect(
        coverageOf(_title(1, 'a', profile: false, missing: 3)),
        Coverage.noProfile,
      );
      expect(coverageOf(_title(1, 'a', missing: 3)), Coverage.missing);
      expect(coverageOf(_title(1, 'a')), Coverage.complete);
    });

    test('does not call a series with no episode files complete', () {
      expect(
        coverageOf(
          const SubtitleTitle(
            media: SubtitleMedia.series(1),
            title: 'a',
            episodeFileCount: 0,
          ),
        ),
        Coverage.noFiles,
      );
      expect(
        coverageOf(_title(1, 'a', profile: false, missing: 0)),
        Coverage.noProfile,
      );
    });

    test('does not call a title with an unknown profile unsearched', () {
      expect(coverageOf(_title(1, 'a', profile: null)), Coverage.complete);
      expect(
        coverageOf(_title(1, 'a', profile: null, missing: 1)),
        Coverage.missing,
      );
    });
  });

  group('arranging', () {
    test('sorts by name without regard to case, then by id', () {
      expect(_names(titles), ['alpha', 'Alpha', 'Mid', 'Nope', 'Zulu']);
    });

    test('sorts the most missing first, then by name', () {
      expect(_names(titles, sort: BrowseSort.missing), [
        'Mid',
        'Alpha',
        'Zulu',
        'alpha',
        'Nope',
      ]);
    });

    test('sorts the latest aired first and a series never aired last', () {
      expect(_names(titles, sort: BrowseSort.aired), [
        'alpha',
        'Alpha',
        'Nope',
        'Zulu',
        'Mid',
      ]);
    });

    test('keeps only the state chosen', () {
      expect(_names(titles, coverage: Coverage.missing), [
        'Alpha',
        'Mid',
        'Zulu',
      ]);
      expect(_names(titles, coverage: Coverage.noProfile), ['Nope']);
      expect(_names(titles, coverage: Coverage.complete), ['alpha']);
    });

    test('finds a name without accents or case', () {
      final accented = [_title(1, 'Amélie'), _title(2, 'Łódź'), _title(3, 'X')];
      expect(_names(accented, name: 'amelie'), ['Amélie']);
      expect(_names(accented, name: 'LODZ'), ['Łódź']);
      expect(_names(accented, name: 'zzz'), isEmpty);
      expect(_names(accented), hasLength(3));
    });

    test('combines the state and the name', () {
      expect(_names(titles, coverage: Coverage.missing, name: 'l'), [
        'Alpha',
        'Zulu',
      ]);
    });

    test('does not change the list it was given', () {
      final before = [for (final title in titles) title.title];
      _names(titles, sort: BrowseSort.missing);
      expect([for (final title in titles) title.title], before);
    });
  });

  group('the saved copy', () {
    test('keeps the facts of a title and nothing of its files', () {
      final pages = Pages(
        items: [
          SubtitleTitle(
            media: const SubtitleMedia.movie(9),
            title: 'Film',
            year: 1999,
            missingCount: 1,
            missing: const [SubtitleLanguage(code: 'fr', forced: true)],
            hasProfile: false,
            monitored: false,
            files: [
              SubtitleFile(
                mediaType: SubtitleMediaType.movie,
                mediaId: 9,
                path: '/secret/place.srt',
                language: const SubtitleLanguage(code: 'en'),
              ),
            ],
          ),
        ],
        pages: 3,
        hasMore: true,
        total: 400,
      );

      final body = encodeTitles(pages);
      final back = decodeTitles(body, SubtitleMediaType.movie)!;

      expect(body, isNot(contains('secret')));
      expect(back.pages, 3);
      expect(back.total, 400);
      expect(back.hasMore, isFalse);
      final title = back.items.single;
      expect(title.media, const SubtitleMedia.movie(9));
      expect(title.title, 'Film');
      expect(title.year, 1999);
      expect(title.missingCount, 1);
      expect(title.missing.single.code, 'fr');
      expect(title.missing.single.forced, isTrue);
      expect(title.hasProfile, isFalse);
      expect(title.monitored, isFalse);
      expect(title.files, isEmpty);
    });

    test('keeps the profile number of a title, and of one saved before', () {
      final pages = Pages(
        items: [
          const SubtitleTitle(
            media: SubtitleMedia.movie(1),
            title: 'a',
            hasProfile: true,
            profileId: 4,
          ),
        ],
        pages: 1,
        hasMore: false,
      );

      final back = decodeTitles(encodeTitles(pages), SubtitleMediaType.movie)!;
      final old = decodeTitles(
        encodeTitles(pages).replaceAll('"profileId":4,', ''),
        SubtitleMediaType.movie,
      )!;

      expect(back.items.single.profileId, 4);
      expect(old.items.single.profileId, isNull);
      expect(old.items.single.hasProfile, isTrue);
    });

    test('keeps a series as a series', () {
      final pages = Pages(
        items: [_title(4, 'Show', aired: '2001-01-01')],
        pages: 1,
        hasMore: false,
      );

      final back = decodeTitles(
        encodeTitles(pages),
        SubtitleMediaType.episode,
      )!;

      expect(back.items.single.media, const SubtitleMedia.series(4));
      expect(back.items.single.lastAired, '2001-01-01');
      expect(back.items.single.episodeFileCount, 5);
      expect(back.total, isNull);
    });

    for (final body in [
      '',
      '[]',
      '{"titles":3}',
      '{"pages":1,"titles":[{"id":"x"}]}',
      jsonEncode({
        'pages': 1,
        'titles': [3],
      }),
    ]) {
      test('is not used when it reads $body', () {
        expect(decodeTitles(body, SubtitleMediaType.movie), isNull);
      });
    }
  });
}
