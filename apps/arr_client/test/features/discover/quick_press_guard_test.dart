library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _notAnythingToRequest = <String, ({int cards, String why})>{
  'apps/arr_client/lib/features/home/dashboard/book_rails.dart': (
    cards: 2,
    why: 'books of the library, not titles to request',
  ),
  'apps/arr_client/lib/features/home/dashboard/subtitle_waiting_rail.dart': (
    cards: 1,
    why: 'a title of the library that lacks subtitles, not a title to request',
  ),
  'apps/arr_client/lib/features/home/dashboard/music_rails.dart': (
    cards: 2,
    why: 'music of the library, not titles to request',
  ),
  'apps/arr_client/lib/features/home/service_browse.dart': (
    cards: 3,
    why: 'library items and releases of one service, not titles to request',
  ),
  'apps/arr_client/lib/features/home/explore_page.dart': (
    cards: 1,
    why: 'a title already in the library, not a title to request',
  ),
  'apps/arr_client/lib/features/home/quiet_home.dart': (
    cards: 1,
    why: 'a library item on the quiet Home',
  ),
  'apps/arr_client/lib/features/onboarding/service_welcome_screen.dart': (
    cards: 1,
    why: 'a library item of the service just added, not a title to request',
  ),
  'apps/arr_client/lib/features/home/tonight_feed.dart': (
    cards: 2,
    why: 'library episodes and releases, not titles to request',
  ),
  'apps/arr_client/lib/features/home/coming_rail.dart': (
    cards: 1,
    why: 'a title already downloading, nothing left to request',
  ),
  'apps/arr_client/lib/features/home/new_since_rail.dart': (
    cards: 1,
    why: 'a title that just arrived in the library, nothing left to request',
  ),
  'apps/arr_client/lib/features/discover/music_more_rail.dart': (
    cards: 1,
    why: 'a music lookup result, not a Seerr title',
  ),
  'apps/arr_client/lib/features/discover/book_discover_rail.dart': (
    cards: 1,
    why: 'a book lookup result, not a Seerr title',
  ),
  'apps/arr_client/lib/features/discover/import_list_view.dart': (
    cards: 1,
    why: 'an import list entry, added not requested',
  ),
  'apps/arr_client/lib/features/discover/book_discover_page.dart': (
    cards: 1,
    why: 'a book lookup result, not a Seerr title',
  ),
  'apps/arr_client/lib/features/discover/series_facet_page.dart': (
    cards: 1,
    why: 'a series lookup result, not a Seerr title',
  ),
  'apps/arr_client/lib/features/discover/music_genre_page.dart': (
    cards: 1,
    why: 'a music lookup result, not a Seerr title',
  ),
  'apps/arr_client/lib/features/discover/series_discover_view.dart': (
    cards: 1,
    why: 'a series lookup result, not a Seerr title',
  ),
  'apps/arr_client/lib/features/discover/discover_page.dart': (
    cards: 1,
    why: 'a poster with Request and Add buttons under it',
  ),
  'apps/arr_client/lib/features/discover/collection_shelf_rail.dart': (
    cards: 1,
    why: 'a film of the library collection, not a title',
  ),
};

final _poster = RegExp(r'(?<![A-Za-z])PosterCard(\.named)?\(');

List<File> _sources() {
  final roots = [
    Directory('lib'),
    Directory('../../packages/modules/seerr/lib'),
  ];
  return [
    for (final root in roots)
      for (final entity in root.listSync(recursive: true))
        if (entity is File && entity.path.endsWith('.dart')) entity,
  ];
}

String _path(File file) {
  final parts = file.absolute.uri.pathSegments;
  final from = parts.lastIndexOf('apps') >= 0
      ? parts.lastIndexOf('apps')
      : parts.lastIndexOf('packages');
  return parts.sublist(from).join('/');
}

List<String> _cards(String source) {
  final cards = <String>[];
  for (final start in _poster.allMatches(source)) {
    var depth = 0;
    var end = start.end - 1;
    for (; end < source.length; end++) {
      final char = source[end];
      if (char == '(') depth++;
      if (char == ')') depth--;
      if (depth == 0) break;
    }
    cards.add(source.substring(start.start, end + 1));
  }
  return cards;
}

bool _guarded(String card) =>
    card.contains('onLongPress:') &&
    card.contains('longPressLabel:') &&
    card.contains('onTap:');

List<String> unguarded(
  Map<String, String> sources, {
  Map<String, ({int cards, String why})> exempt = _notAnythingToRequest,
}) {
  final missing = <String>[];
  sources.forEach((path, source) {
    final loose = _cards(source).where((card) => !_guarded(card)).length;
    final allowed = exempt[path]?.cards ?? 0;
    if (loose > allowed) missing.add(path);
  });
  return missing;
}

void main() {
  final sources = {
    for (final file in _sources()) _path(file): file.readAsStringSync(),
  };

  test('every poster has a tap, a long press and its label', () {
    expect(unguarded(sources), isEmpty);
  });

  test('the guard sees the places that offer the quick sheet', () {
    final seen = {
      for (final entry in sources.entries)
        if (_cards(entry.value).any(_guarded)) entry.key,
    };
    expect(
      seen,
      containsAll([
        'apps/arr_client/lib/features/discover/discover_rail_view.dart',
        'apps/arr_client/lib/features/discover/discover_because_rail.dart',
        'apps/arr_client/lib/features/home/home_trending.dart',
        'apps/arr_client/lib/app/slots/more_like_this_slot.dart',
        'packages/modules/seerr/lib/src/screens/title_rails.dart',
        'packages/modules/seerr/lib/src/screens/person_credits.dart',
      ]),
    );
  });

  test('the exemptions are real cards that still lack a long press', () {
    for (final path in _notAnythingToRequest.keys) {
      final source = sources[path];
      expect(source, isNotNull, reason: path);
      final loose = _cards(source!).where((card) => !_guarded(card)).length;
      expect(loose, _notAnythingToRequest[path]!.cards, reason: path);
    }
  });

  test('a poster with a tap and no long press is reported', () {
    expect(
      unguarded({
        'x.dart': 'PosterCard(onTap: () {}, title: foo(1));',
      }, exempt: const {}),
      ['x.dart'],
    );
  });

  test('a named constructor poster is reported', () {
    expect(
      unguarded({
        'x.dart': 'PosterCard.named(onTap: () {}, title: foo(1));',
      }, exempt: const {}),
      ['x.dart'],
    );
  });

  test('a poster with a long press and its label is accepted', () {
    expect(
      unguarded({
        'x.dart':
            'PosterCard(onTap: () {}, onLongPress: a, '
            'longPressLabel: b);',
      }, exempt: const {}),
      isEmpty,
    );
  });

  test('a file with no discovery token is still checked', () {
    expect(
      unguarded({
        'x.dart': 'Widget w() => PosterCard(onTap: open, title: "a");',
      }, exempt: const {}),
      ['x.dart'],
    );
  });

  test('an exemption covers its own path only', () {
    const exempt = {'a/discover_page.dart': (cards: 1, why: 'x')};
    expect(
      unguarded({
        'b/discover_page.dart': 'PosterCard(onTap: open);',
      }, exempt: exempt),
      ['b/discover_page.dart'],
    );
    expect(
      unguarded({
        'a/discover_page.dart': 'PosterCard(onTap: open);',
      }, exempt: exempt),
      isEmpty,
    );
  });

  test('an exemption covers its own card only, not a second one', () {
    const exempt = {'a/discover_page.dart': (cards: 1, why: 'x')};
    expect(
      unguarded({
        'a/discover_page.dart':
            'PosterCard(onTap: open); PosterCard(onTap: other);',
      }, exempt: exempt),
      ['a/discover_page.dart'],
    );
  });
}
