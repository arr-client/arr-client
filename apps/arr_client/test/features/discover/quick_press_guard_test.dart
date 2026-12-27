library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _notDiscoveryOfferedForRequest = {
  'discover_page.dart': 'a poster with Request and Add buttons under it',
  'collection_shelf_rail.dart': 'a film of the library collection, not a title',
};

final _poster = RegExp(r'(?<![A-Za-z])PosterCard\(');

final _discovery = RegExp(r'\bDiscovery(Title|Entry)\b');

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

String _name(File file) => file.uri.pathSegments.last;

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

List<String> unguarded(Map<String, String> sources) {
  final missing = <String>[];
  sources.forEach((name, source) {
    if (_notDiscoveryOfferedForRequest.containsKey(name)) return;
    if (!_discovery.hasMatch(source)) return;
    for (final card in _cards(source)) {
      if (!card.contains('onLongPress:') ||
          !card.contains('longPressLabel:') ||
          !card.contains('onTap:')) {
        missing.add(name);
      }
    }
  });
  return missing;
}

void main() {
  final sources = {
    for (final file in _sources()) _name(file): file.readAsStringSync(),
  };

  test('every discovery poster has a tap, a long press and its label', () {
    expect(unguarded(sources), isEmpty);
  });

  test('the guard sees the five places that offer the quick sheet', () {
    final seen = {
      for (final entry in sources.entries)
        if (_discovery.hasMatch(entry.value) && _cards(entry.value).isNotEmpty)
          entry.key,
    };
    expect(
      seen,
      containsAll([
        'discover_rail_view.dart',
        'discover_because_rail.dart',
        'more_like_this_slot.dart',
        'title_rails.dart',
        'person_credits.dart',
      ]),
    );
  });

  test('a discovery poster with a tap and no long press is reported', () {
    expect(
      unguarded({
        'x.dart': 'DiscoveryTitle t; PosterCard(onTap: () {}, title: foo(1));',
      }),
      ['x.dart'],
    );
    expect(
      unguarded({
        'x.dart':
            'DiscoveryTitle t; PosterCard(onTap: () {}, onLongPress: a, '
            'longPressLabel: b);',
      }),
      isEmpty,
    );
  });
}
