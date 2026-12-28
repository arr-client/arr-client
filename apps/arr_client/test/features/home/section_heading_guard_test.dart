library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _allowedTitleMedium = <String, ({int uses, String why})>{
  'apps/arr_client/lib/features/home/service_page.dart': (
    uses: 1,
    why: 'the name of the service, not a section heading',
  ),
  'apps/arr_client/lib/features/home/dashboard/week_block.dart': (
    uses: 1,
    why: 'the label of a count tile, not a section heading',
  ),
  'apps/arr_client/lib/features/home/tonight_sheet.dart': (
    uses: 2,
    why: 'the title of a pick in a row',
  ),
  'apps/arr_client/lib/features/onboarding/service_welcome_screen.dart': (
    uses: 1,
    why: 'the counts line under the service name',
  ),
};

final _titleMedium = RegExp(r'textTheme\.titleMedium');

final _headerSemantics = RegExp(r'header:\s*true,');

List<File> _sources() => [
  for (final entity in Directory('lib/features/home').listSync(recursive: true))
    if (entity is File && entity.path.endsWith('.dart')) entity,
  File('lib/features/onboarding/service_welcome_screen.dart'),
];

String _path(File file) {
  final parts = file.absolute.uri.pathSegments;
  return parts.sublist(parts.lastIndexOf('apps')).join('/');
}

List<String> rawHeadings(
  Map<String, String> sources, {
  Map<String, ({int uses, String why})> allowed = _allowedTitleMedium,
}) {
  final found = <String>[];
  sources.forEach((path, source) {
    final uses = _titleMedium.allMatches(source).length;
    final permitted = allowed[path]?.uses ?? 0;
    if (uses != permitted) {
      found.add('$path uses titleMedium $uses times, $permitted allowed');
    }
    for (final header in _headerSemantics.allMatches(source)) {
      final end = (header.end + 260).clamp(0, source.length);
      if (source.substring(header.end, end).contains('titleMedium')) {
        found.add('$path has a header with a titleMedium text');
      }
    }
  });
  return found;
}

List<String> _marginDefinitions(Map<String, String> sources) => [
  for (final entry in sources.entries)
    if (RegExp(r'static const margin\b').hasMatch(entry.value) ||
        entry.value.contains('PosterRail.margin'))
      entry.key,
];

Map<String, String> _read(Iterable<File> files) => {
  for (final file in files) _path(file): file.readAsStringSync(),
};

void main() {
  final sources = _read(_sources());

  test('the screens read are the ones that hold the sections', () {
    expect(sources.length, greaterThan(20));
    expect(
      sources.keys,
      contains('apps/arr_client/lib/features/home/home_section.dart'),
    );
    expect(
      sources.keys,
      contains(
        'apps/arr_client/lib/features/onboarding/service_welcome_screen.dart',
      ),
    );
  });

  test('no section heading is a raw titleMedium', () {
    expect(rawHeadings(sources), isEmpty);
  });

  test('a new raw titleMedium heading is found', () {
    final added = {
      ...sources,
      'apps/arr_client/lib/features/home/home_section.dart':
          'Text(title, style: Theme.of(context).textTheme.titleMedium)',
    };
    expect(rawHeadings(added), isNotEmpty);
  });

  test('a header with a titleMedium text is found', () {
    final added = {
      ...sources,
      'apps/arr_client/lib/features/home/home_section.dart':
          'Semantics(header: true, child: Text(t, style: x.titleMedium))',
    };
    expect(rawHeadings(added, allowed: const {}), isNotEmpty);
  });

  test('the heading widgets are used where the sections are', () {
    for (final name in [
      'lib/features/home/home_section.dart',
      'lib/features/home/service_page.dart',
      'lib/features/home/dashboard/book_rails.dart',
    ]) {
      expect(File(name).readAsStringSync(), contains('SectionHeading('));
    }
  });

  test('the poster rail margin constant is gone from every source', () {
    final all = {
      for (final root in [
        Directory('lib'),
        Directory('../../packages/ui/lib'),
        Directory('../../packages/modules'),
      ])
        for (final entity in root.listSync(recursive: true))
          if (entity is File &&
              entity.path.endsWith('.dart') &&
              !entity.path.contains('/test/'))
            entity.path: entity.readAsStringSync(),
    };
    expect(all.length, greaterThan(200));
    expect(_marginDefinitions(all), isEmpty);
  });

  test('a returned PosterRail margin constant is found', () {
    expect(_marginDefinitions({'a.dart': 'static const margin = 16.0;'}), [
      'a.dart',
    ]);
    expect(_marginDefinitions({'b.dart': 'x: PosterRail.margin'}), ['b.dart']);
  });
}
