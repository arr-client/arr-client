library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

typedef HeaderException = ({int headers, String why});

const _screenOwn =
    'a heading of a detail, list or settings screen that is not Home, '
    'Discover, the welcome or the service page; moves to SectionHeading '
    'when that screen is reworked';

const _seerrOwn =
    'a heading of a Seerr title, request, issue, person or account screen; '
    'moves to SectionHeading when that screen is reworked';

const _headerExceptions = <String, HeaderException>{
  'apps/arr_client/lib/app/slots/download_progress_slot.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/app/slots/subtitles_slot.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/features/calendar/calendar_search.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/features/calendar/downloaded_view.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/features/calendar/month_view.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/features/calendar/week_view.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/features/discover/discover_facets.dart': (
    headers: 1,
    why: 'the heading of a facet sheet, not a Discover rail',
  ),
  'apps/arr_client/lib/features/import_existing/import_screen.dart': (
    headers: 2,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/features/onboarding/form_fields.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/features/onboarding/service_choices.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/features/search/add/add_screen.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/features/server_commands/server_commands_page.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/features/statistics/chart_card.dart': (
    headers: 1,
    why: 'the title of a chart card',
  ),
  'apps/arr_client/lib/features/status/event_details.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/features/status/service_health_screen.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/features/status/updates_screen.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'apps/arr_client/lib/features/wanted/wanted_view.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'packages/modules/bazarr/lib/src/screens/subtitle_series_screen.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'packages/modules/bazarr/lib/src/screens/subtitle_title_screen.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'packages/modules/bazarr/lib/src/screens/wanted_board.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'packages/modules/lidarr/lib/src/screens/album_detail.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'packages/modules/lidarr/lib/src/screens/detail_parts.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'packages/modules/radarr/lib/src/screens/collections_screen.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'packages/modules/radarr/lib/src/screens/movie_collection.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'packages/modules/readarr/lib/src/screens/author_books.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'packages/modules/readarr/lib/src/screens/detail_parts.dart': (
    headers: 1,
    why: _screenOwn,
  ),
  'packages/modules/seerr/lib/src/screens/account_screen.dart': (
    headers: 1,
    why: _seerrOwn,
  ),
  'packages/modules/seerr/lib/src/screens/collection_screen.dart': (
    headers: 1,
    why: _seerrOwn,
  ),
  'packages/modules/seerr/lib/src/screens/destination_choice.dart': (
    headers: 1,
    why: _seerrOwn,
  ),
  'packages/modules/seerr/lib/src/screens/manage/issue_screen.dart': (
    headers: 1,
    why: _seerrOwn,
  ),
  'packages/modules/seerr/lib/src/screens/person_screen.dart': (
    headers: 2,
    why: _seerrOwn,
  ),
  'packages/modules/seerr/lib/src/screens/request_screen.dart': (
    headers: 1,
    why: _seerrOwn,
  ),
  'packages/modules/seerr/lib/src/screens/season_screen.dart': (
    headers: 1,
    why: _seerrOwn,
  ),
  'packages/modules/seerr/lib/src/screens/title_extras.dart': (
    headers: 1,
    why: _seerrOwn,
  ),
  'packages/modules/seerr/lib/src/screens/title_facts.dart': (
    headers: 1,
    why: _seerrOwn,
  ),
  'packages/modules/seerr/lib/src/screens/title_screen.dart': (
    headers: 1,
    why: _seerrOwn,
  ),
  'packages/modules/seerr/lib/src/screens/title_standing.dart': (
    headers: 2,
    why: _seerrOwn,
  ),
  'packages/modules/seerr/lib/src/screens/title_watch.dart': (
    headers: 2,
    why: _seerrOwn,
  ),
  'packages/modules/sonarr/lib/src/screens/detail_parts.dart': (
    headers: 1,
    why: _screenOwn,
  ),
};

const _homeTitleMedium = <String, ({int uses, String why})>{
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

final _titleMedium = RegExp('titleMedium');

final _headerMarker = RegExp('header:true|headingLevel:');

List<String> _headerCalls(String squeezed) {
  final starts = <int>{};
  for (final marker in _headerMarker.allMatches(squeezed)) {
    var depth = 0;
    for (var at = marker.start - 1; at >= 0; at--) {
      final char = squeezed[at];
      if (char == ')') {
        depth++;
      } else if (char == '(') {
        if (depth == 0) {
          if (squeezed.substring(0, at).endsWith('Semantics')) {
            starts.add(at);
            break;
          }
        } else {
          depth--;
        }
      }
    }
  }
  return [
    for (final start in starts)
      squeezed.substring(start, _closing(squeezed, start)),
  ];
}

int _closing(String source, int open) {
  var depth = 0;
  for (var at = open; at < source.length; at++) {
    if (source[at] == '(') depth++;
    if (source[at] == ')') {
      depth--;
      if (depth == 0) return at + 1;
    }
  }
  return source.length;
}

String _squeezed(String source) => source.replaceAll(RegExp(r'\s+'), '');

bool _underHome(String path) =>
    path.startsWith('apps/arr_client/lib/features/home/') ||
    path ==
        'apps/arr_client/lib/features/onboarding/service_welcome_screen.dart';

List<String> rawHeadings(
  Map<String, String> sources, {
  Map<String, HeaderException> exceptions = _headerExceptions,
  Map<String, ({int uses, String why})> homeAllowed = _homeTitleMedium,
}) {
  final found = <String>[];
  sources.forEach((path, source) {
    final squeezed = _squeezed(source);
    final headers = _headerCalls(squeezed)
        .where((call) => call.contains('titleMedium'))
        .length;
    final permitted = exceptions[path]?.headers ?? 0;
    if (headers != permitted) {
      found.add(
        '$path has $headers headers drawn in titleMedium, $permitted allowed',
      );
    }
    if (_underHome(path)) {
      final uses = _titleMedium.allMatches(squeezed).length;
      final allowed = homeAllowed[path]?.uses ?? 0;
      if (uses != allowed) {
        found.add('$path uses titleMedium $uses times, $allowed allowed');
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

String _path(File file) {
  final parts = file.absolute.uri.pathSegments;
  final from = parts.lastIndexOf('apps') >= 0
      ? parts.lastIndexOf('apps')
      : parts.lastIndexOf('packages');
  return parts.sublist(from).join('/');
}

Iterable<File> _dartFiles(Directory root) => [
  for (final entity in root.listSync(recursive: true))
    if (entity is File &&
        entity.path.endsWith('.dart') &&
        !entity.path.contains('/generated/'))
      entity,
];

Map<String, String> _screens() => {
  for (final file in [
    ..._dartFiles(Directory('lib')),
    for (final module in Directory('../../packages/modules').listSync())
      if (module is Directory && Directory('${module.path}/lib').existsSync())
        ..._dartFiles(Directory('${module.path}/lib')),
  ])
    _path(file): file.readAsStringSync(),
};

void main() {
  final sources = _screens();

  test('the scan reaches the app, Discover and every module', () {
    expect(sources.length, greaterThan(500));
    for (final path in [
      'apps/arr_client/lib/features/home/home_section.dart',
      'apps/arr_client/lib/features/discover/discover_page.dart',
      'apps/arr_client/lib/features/onboarding/service_welcome_screen.dart',
      'packages/modules/seerr/lib/src/screens/title_rails.dart',
      'packages/modules/radarr/lib/src/screens/movie_detail_sections.dart',
    ]) {
      expect(sources.keys, contains(path));
    }
  });

  test('no section heading is a raw titleMedium', () {
    expect(rawHeadings(sources).join('\n'), isEmpty);
  });

  test('a raw titleMedium heading in Home is found', () {
    final added = {
      ...sources,
      'apps/arr_client/lib/features/home/home_section.dart':
          'Text(title, style: Theme.of(context).textTheme.titleMedium)',
    };
    expect(rawHeadings(added), isNotEmpty);
  });

  const header =
      'Semantics(header: true, child: Text(t, style: Theme.of(context).textTheme.titleMedium))';

  test('a header in titleMedium in Discover is found', () {
    expect(
      rawHeadings({
        'apps/arr_client/lib/features/discover/new_rail.dart': header,
      }),
      isNotEmpty,
    );
  });

  test('a header in titleMedium in a module is found', () {
    expect(
      rawHeadings({
        'packages/modules/seerr/lib/src/screens/new_screen.dart': header,
      }),
      isNotEmpty,
    );
  });

  test('a header drawn through an alias of the text theme is found', () {
    const aliased = '''
final tm = Theme.of(context).textTheme;
return Semantics(
  header: true,
  child: Text(t, style: tm.titleMedium),
);
''';
    expect(
      rawHeadings({
        'apps/arr_client/lib/features/library/new_screen.dart': aliased,
      }),
      isNotEmpty,
    );
  });

  test('a header written over several lines is found', () {
    const split = '''
Semantics(
  header:
      true,
  child: Text(
    t,
    style: Theme.of(context)
        .textTheme
        .titleMedium,
  ),
)
''';
    expect(
      rawHeadings({
        'apps/arr_client/lib/features/statistics/new_screen.dart': split,
      }),
      isNotEmpty,
    );
  });

  test('a header with the text written before the flag is found', () {
    const reversed = '''
Semantics(
  child: Text(t, style: Theme.of(context).textTheme.titleMedium),
  header: true,
)
''';
    expect(
      rawHeadings({
        'apps/arr_client/lib/features/discover/reversed.dart': reversed,
      }),
      isNotEmpty,
    );
  });

  test('a header with a long chain of wrappers before the text is found', () {
    final wrappers = StringBuffer();
    for (var i = 0; i < 40; i++) {
      wrappers.write('Padding(padding: const EdgeInsets.all(1), child: ');
    }
    final source =
        'Semantics(header: true, child: $wrappers'
        'Text(t, style: Theme.of(context).textTheme.titleMedium)'
        '${')' * 40})';
    expect(
      rawHeadings({'packages/modules/seerr/lib/src/screens/deep.dart': source}),
      isNotEmpty,
    );
  });

  test('a heading level in titleMedium is found', () {
    const level = '''
Semantics(
  headingLevel: 2,
  child: Text(t, style: Theme.of(context).textTheme.titleMedium),
)
''';
    expect(
      rawHeadings({'apps/arr_client/lib/features/library/level.dart': level}),
      isNotEmpty,
    );
  });

  test('a header in an unrelated call after it is not flagged', () {
    const apart = '''
Column(children: [
  Semantics(header: true, child: SectionHeading(t)),
  ListTile(title: Text(r, style: Theme.of(context).textTheme.titleMedium)),
])
''';
    expect(
      rawHeadings({'apps/arr_client/lib/features/library/apart.dart': apart}),
      isEmpty,
    );
  });

  test('a header drawn in the shared heading style is not flagged', () {
    expect(
      rawHeadings({
        'apps/arr_client/lib/features/discover/ok.dart': 'Semantics(header: true, child: Text(t, style: CinemaText.railHeading(context)))',
      }),
      isEmpty,
    );
  });

  test('an excepted file may keep exactly the headers it was given', () {
    const path = 'packages/modules/seerr/lib/src/screens/one.dart';
    final exceptions = {path: (headers: 1, why: 'a row title')};
    expect(rawHeadings({path: header}, exceptions: exceptions), isEmpty);
    expect(
      rawHeadings({path: '$header$header'}, exceptions: exceptions),
      isNotEmpty,
    );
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
        for (final file in _dartFiles(root)) file.path: file.readAsStringSync(),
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
