library;

import 'dart:io';

import 'package:arr_client/features/discover/discover_because_data.dart';
import 'package:arr_client/features/discover/discover_rails_data.dart';
import 'package:arr_client/features/discover/hidden_titles_data.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

DiscoveryTitle _title(
  int id, {
  DiscoveryMediaType type = DiscoveryMediaType.movie,
}) => DiscoveryTitle(
  tmdbId: id,
  mediaType: type,
  title: 'Title $id',
  availability: Availability.unknown,
  availability4k: Availability.unknown,
);

DiscoveryEntry _entry(
  int id, {
  DiscoveryMediaType type = DiscoveryMediaType.movie,
}) => DiscoveryEntry(tmdbId: id, mediaType: type, title: 'Entry $id');

HiddenTitle _hidden(
  int id, {
  DiscoveryMediaType type = DiscoveryMediaType.movie,
}) => HiddenTitle(serviceId: 's', mediaType: type, tmdbId: id, title: 'H $id');

List<File> _sources(String directory) => [
  for (final entity in Directory(directory).listSync(recursive: true))
    if (entity is File &&
        entity.path.endsWith('.dart') &&
        !entity.path.contains('/generated/'))
      entity,
];

int _closing(String source, int open) {
  var depth = 0;
  for (var at = open; at < source.length; at++) {
    if (source[at] == '(') depth++;
    if (source[at] == ')' && --depth == 0) return at + 1;
  }
  return source.length;
}

List<String> rawRailReads(String source) {
  final provider = RegExp(
    r'(discoverRailProvider|discoverExtraProvider|discoverBecauseProvider)\(',
  );
  final reads = RegExp(r'\b(watch|read|listen)\(\s*$');
  final alias = RegExp(r'(\w+)\s*=\s*$');
  final found = <String>[];
  final names = <String>{};
  for (final match in provider.allMatches(source)) {
    final before = source.substring(0, match.start);
    final end = _closing(source, match.end - 1);
    final reload =
        source.startsWith('.notifier', end) ||
        source.startsWith('.exists', end);
    if (reads.hasMatch(before) && !reload) found.add(match.group(1)!);
    if (alias.firstMatch(before) case final named?) names.add(named.group(1)!);
  }
  for (final name in names) {
    final use = RegExp(
      '\\b(watch|read|listen)\\(\\s*$name(?!\\.(notifier|exists)\\b)',
    );
    if (use.hasMatch(source)) found.add(name);
  }
  return found;
}

void main() {
  group('the filter', () {
    test('drops a hidden title and keeps the order of the rest', () {
      final kept = withoutHidden(
        [_title(1), _title(2), _title(3)],
        [_hidden(2)],
      );

      expect([for (final title in kept) title.tmdbId], [1, 3]);
    });

    test('tells a film from a series with the same number', () {
      final kept = withoutHidden(
        [_title(1), _title(1, type: DiscoveryMediaType.series)],
        [_hidden(1, type: DiscoveryMediaType.series)],
      );

      expect(kept.single.mediaType, DiscoveryMediaType.movie);
    });

    test('leaves the very list alone when nothing is hidden', () {
      final titles = [_title(1)];

      expect(identical(withoutHidden(titles, const []), titles), isTrue);
    });

    test('drops a hidden entry of the Because you have rail', () {
      final kept = entriesWithoutHidden([_entry(1), _entry(2)], [_hidden(1)]);

      expect([for (final entry in kept) entry.tmdbId], [2]);
    });

    test('keeps the read time, the failure and the loading of a rail', () {
      final at = DateTime(2026, 12, 24);
      final shown = railWithoutHidden(
        DiscoverRail(
          titles: [_title(1), _title(2)],
          readAt: at,
          failure: const Unreachable(),
          reading: true,
        ),
        [_hidden(1)],
      );

      expect([for (final title in shown.titles!) title.tmdbId], [2]);
      expect(shown.readAt, at);
      expect(shown.failure, isA<Unreachable>());
      expect(shown.reading, isTrue);
      expect(shown.withheld, 1);
    });

    test('keeps an unread rail unread', () {
      final shown = railWithoutHidden(const DiscoverRail(reading: true), [
        _hidden(1),
      ]);

      expect(shown.unread, isTrue);
    });

    test('keeps the read time and failure of the Because you have rail', () {
      final at = DateTime(2026, 12, 24);
      final shown = becauseWithoutHidden(
        DiscoverBecause(
          entries: [_entry(1), _entry(2)],
          readAt: at,
          failure: const Unreachable(),
        ),
        [_hidden(2)],
      );

      expect([for (final entry in shown.entries!) entry.tmdbId], [1]);
      expect(shown.readAt, at);
      expect(shown.failure, isA<Unreachable>());
    });
  });

  group('every rail goes through it', () {
    test('no widget watches an unfiltered rail', () {
      final offenders = [
        for (final file in _sources('lib'))
          if (!file.path.endsWith('hidden_titles_data.dart') &&
              rawRailReads(file.readAsStringSync()).isNotEmpty)
            file.path,
      ];

      expect(offenders, isEmpty);
    });

    test('the scan catches every way of reading an unfiltered rail', () {
      for (final read in [
        'ref.watch(discoverRailProvider(key))',
        'ref.read(discoverRailProvider((a, b)))',
        'ref.watch(discoverRailProvider(key).select((s) => s.titles))',
        'ref.watch(\n  discoverExtraProvider((\n  instanceId: id,\n  day: dayOf(now),\n)),\n)',
        'ref.listen(discoverBecauseProvider(key), (a, b) {})',
        'ref.watch(discoverBecauseProvider(key).select((s) => s.entries))',
        'final rail = discoverRailProvider(key);\nref.watch(rail);',
        'final rail = discoverRailProvider(key);\nref.watch(rail.select((s) => s));',
      ]) {
        expect(rawRailReads(read), isNotEmpty, reason: read);
      }
      for (final fine in [
        'ref.read(discoverRailProvider(key).notifier).reload()',
        'final rail = discoverRailProvider(key);\nref.read(rail.exists);',
        'ref.watch(discoverRailShownProvider(key))',
      ]) {
        expect(rawRailReads(fine), isEmpty, reason: fine);
      }
    });

    test('every notifier that reads titles for a rail has a filtered twin', () {
      final notifiers = RegExp(
        r'class \w+ extends Notifier<(DiscoverRail|DiscoverBecause)>',
      );
      final found = <String>[];
      for (final file in _sources('lib')) {
        for (final match in notifiers.allMatches(file.readAsStringSync())) {
          found.add(match.group(0)!);
        }
      }
      final twins = RegExp(r'final \w+ShownProvider\s*=').allMatches(
        File('lib/features/discover/hidden_titles_data.dart')
            .readAsStringSync(),
      );

      expect(found, hasLength(3));
      expect(twins, hasLength(found.length));
    });

    test('the rails on screen use the filtered twins', () {
      const uses = {
        'lib/features/discover/discover_rail_view.dart':
            'discoverRailShownProvider',
        'lib/features/discover/discover_hero.dart': 'discoverRailShownProvider',
        'lib/features/home/home_trending.dart': 'discoverRailShownProvider',
        'lib/features/discover/discover_extra_rail.dart':
            'discoverExtraShownProvider',
        'lib/features/discover/discover_because_rail.dart':
            'discoverBecauseShownProvider',
      };
      for (final MapEntry(key: path, value: twin) in uses.entries) {
        expect(File(path).readAsStringSync(), contains('$twin('), reason: path);
      }
    });

    test('Search Trending is the Discover rail and so filtered with it', () {
      expect(
        File('lib/features/search/search_start.dart').readAsStringSync(),
        contains('DiscoverCategoryRail('),
      );
    });
  });

  group('what is never touched', () {
    test(
      'the library, Calendar and Activity know nothing of hidden titles',
      () {
        for (final area in ['library', 'calendar', 'activity', 'wanted']) {
          for (final file in _sources('lib/features/$area')) {
            final text = file.readAsStringSync();
            expect(
              text,
              isNot(contains('hidden_titles_data')),
              reason: file.path,
            );
            expect(text, isNot(contains('hiddenTitlesProvider')));
          }
        }
      },
    );
  });
}
