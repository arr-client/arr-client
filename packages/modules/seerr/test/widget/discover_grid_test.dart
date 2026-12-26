import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/src/screens/discover_grid.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart' show StateChip;

import '../contract/support.dart';
import 'support.dart';

const _longTitle =
    'The Extraordinarily Long Adventures of a Name That Must Wrap Onto '
    'Several Lines Without Ever Being Cut Off';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

class _Layout implements DiscoverLayoutScope {
  _Layout([this.saved = LibraryLayout.list]);

  LibraryLayout saved;

  final writes = <LibraryLayout>[];

  @override
  Future<LibraryLayout> read() async => saved;

  @override
  Future<void> save(LibraryLayout layout) async {
    writes.add(layout);
    saved = layout;
  }
}

class _Artwork implements ArtworkLoader {
  _Artwork({required this.allowed});

  final bool allowed;

  final asked = <MediaImage>[];

  final given = Map<ImageProvider<Object>, String>.identity();

  var served = 0;

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    if (!allowed) return null;
    served++;
    final provider = MemoryImage(_png);
    given[provider] = '${image.remoteUrl ?? image.instancePath}';
    return provider;
  }
}

typedef _Look = ({
  String title,
  Map<String, Object?>? info,
  String word,
  String? word4k,
});

final _looks = <_Look>[
  (
    title: 'Metropolis Rising',
    info: {'id': 11, 'status': 5, 'status4k': 1},
    word: 'Available',
    word4k: null,
  ),
  (
    title: 'Night of the Hunter',
    info: {
      'id': 12,
      'status': 2,
      'status4k': 1,
      'requests': [
        {'id': 1, 'status': 1, 'is4k': false},
      ],
    },
    word: 'Waiting for approval',
    word4k: null,
  ),
  (
    title: 'Partly Seen',
    info: {'id': 13, 'status': 4, 'status4k': 1},
    word: 'Partly available',
    word4k: null,
  ),
  (title: 'Plain Title', info: null, word: 'Not available', word4k: null),
  (
    title: 'Both Sizes',
    info: {'id': 15, 'status': 5, 'status4k': 5},
    word: 'Available',
    word4k: '4K: Available',
  ),
];

Map<String, Object?> _entry(
  int index,
  String title,
  Map<String, Object?>? info,
) {
  final base = results('discover_movies_upcoming').first;
  return {
    ...base,
    'id': 5000 + index,
    'title': title,
    'posterPath': '/poster-$index.jpg',
    'mediaInfo': ?info,
  };
}

Map<String, Object?> _page({
  String? first,
  int? totalPages,
  Map<String, Object?> vote = const {},
}) {
  final entries = [
    for (final (index, look) in _looks.indexed)
      {
        ..._entry(
          index,
          index == 0 && first != null ? first : look.title,
          look.info,
        ),
        ...vote,
      },
  ];
  return {
    'page': 1,
    'totalPages': totalPages ?? 154,
    'totalResults': entries.length,
    'results': entries,
  };
}

HeldServer _server({Map<String, Object?>? page}) {
  final answer = page ?? _page();
  final server = HeldServer()
    ..set('GET api/v1/auth/me', ok(fixture('auth_me_member')))
    ..set('GET api/v1/user/2/quota', ok(fixture('quota_used')))
    ..set('GET api/v1/discover/trending', json(answer))
    ..set('GET api/v1/discover/movies/upcoming', json(answer))
    ..set('GET api/v1/genres/movie', ok(fixture('genres_movie')))
    ..set('GET api/v1/genres/tv', ok(fixture('genres_tv')));
  for (final entry in answer['results']! as List<Object?>) {
    final map = entry! as Map<String, Object?>;
    server.set('GET api/v1/movie/${map['id']}', json(map));
  }
  return server;
}

Future<GoRouter> _open(
  WidgetTester tester,
  HeldServer server, {
  _Layout? layout,
  ArtworkLoader? artwork,
  Size size = const Size(400, 3000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  bool followsPlatform = false,
}) async {
  final router = await openSeerr(
    tester,
    server,
    size: size,
    textScale: textScale,
    brightness: brightness,
    trueBlack: trueBlack,
    followsPlatform: followsPlatform,
    artwork: artwork,
    layout: layout ?? _Layout(LibraryLayout.grid),
  );
  return router;
}

Finder _tile(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(DiscoverTile));

Finder _chipsIn(Finder tile) =>
    find.descendant(of: tile, matching: find.byType(StateChip));

Finder _wordIn(Finder tile, String word) =>
    find.descendant(of: tile, matching: find.text(word));

void main() {
  group('Discover as a poster grid', () {
    testWidgets('is the list until the grid is chosen', (tester) async {
      final layout = _Layout();
      await _open(tester, _server(), layout: layout);
      expect(find.byType(DiscoverTile), findsNothing);
      expect(find.byType(SliverGrid), findsNothing);
      expect(find.byType(ListView), findsWidgets);
      expect(find.byTooltip('Show as a poster grid'), findsOneWidget);
      expect(find.byTooltip('Show as a list'), findsNothing);
      expect(layout.writes, isEmpty);
    });

    testWidgets('is the list when nothing can be kept', (tester) async {
      await openSeerr(tester, _server(), size: const Size(400, 3000));
      expect(find.byType(DiscoverTile), findsNothing);
      expect(find.byTooltip('Show as a poster grid'), findsOneWidget);
    });

    testWidgets('the switch is a labelled control of at least 48 dp', (
      tester,
    ) async {
      await _open(tester, _server(), layout: _Layout());
      final size = tester.getSize(find.byTooltip('Show as a poster grid'));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('choosing the grid shows tiles, keeps the choice and offers '
        'the list', (tester) async {
      final layout = _Layout();
      await _open(tester, _server(), layout: layout);
      await tapOn(tester, find.byTooltip('Show as a poster grid'));
      expect(find.byType(SliverGrid), findsOneWidget);
      expect(find.byType(DiscoverTile), findsNWidgets(_looks.length));
      expect(layout.writes, [LibraryLayout.grid]);
      expect(layout.saved, LibraryLayout.grid);
      expect(find.byTooltip('Show as a list'), findsOneWidget);

      await tapOn(tester, find.byTooltip('Show as a list'));
      expect(find.byType(DiscoverTile), findsNothing);
      expect(layout.writes, [LibraryLayout.grid, LibraryLayout.list]);
    });

    testWidgets('opens in the grid when the grid was chosen before', (
      tester,
    ) async {
      await _open(tester, _server(), layout: _Layout(LibraryLayout.grid));
      expect(find.byType(DiscoverTile), findsNWidgets(_looks.length));
    });

    testWidgets('each tile carries the word of its own title', (tester) async {
      await _open(tester, _server());
      for (final look in _looks) {
        final tile = _tile(look.title);
        expect(tile, findsOneWidget, reason: look.title);
        expect(_wordIn(tile, look.word), findsOneWidget, reason: look.title);
        final others = {
          for (final other in _looks)
            if (other.title != look.title) other.word,
        }..remove(look.word);
        for (final word in others) {
          expect(_wordIn(tile, word), findsNothing, reason: look.title);
        }
        expect(
          _chipsIn(tile),
          findsNWidgets(look.word4k == null ? 1 : 2),
          reason: look.title,
        );
        if (look.word4k case final word?) {
          expect(_wordIn(tile, word), findsOneWidget);
        }
      }
    });

    testWidgets('the badge has an icon as well as the word and a colour', (
      tester,
    ) async {
      await _open(tester, _server());
      final icons = {
        for (final look in _looks)
          look.title: tester
              .widget<StateChip>(_chipsIn(_tile(look.title)).first)
              .icon,
      };
      expect(icons['Metropolis Rising'], Icons.check_circle);
      expect(icons['Night of the Hunter'], Icons.schedule);
      expect(icons['Partly Seen'], Icons.incomplete_circle);
      expect({
        icons['Metropolis Rising'],
        icons['Night of the Hunter'],
      }, hasLength(2));
      final tones = {
        for (final look in _looks.take(3))
          tester
              .widget<StateChip>(_chipsIn(_tile(look.title)).first)
              .tone
              .accent,
      };
      expect(tones, hasLength(3));
    });

    testWidgets('the poster fits the tile and the badge sits on the poster', (
      tester,
    ) async {
      await _open(tester, _server(), size: const Size(400, 3000));
      for (final look in _looks) {
        final tile = _tile(look.title);
        final cell = tester.getRect(tile);
        final poster = tester.getRect(
          find.descendant(of: tile, matching: find.byType(ClipRRect)).first,
        );
        expect(poster.height, closeTo(poster.width * 1.5, 0.5));
        expect(poster.width, lessThanOrEqualTo(cell.width + 0.5));
        expect(poster.left, greaterThanOrEqualTo(cell.left - 0.5));
        expect(poster.right, lessThanOrEqualTo(cell.right + 0.5));
        for (final element in _chipsIn(tile).evaluate()) {
          final badge = tester.getRect(find.byWidget(element.widget));
          expect(badge.left, greaterThanOrEqualTo(poster.left - 0.5));
          expect(badge.right, lessThanOrEqualTo(poster.right + 0.5));
          expect(badge.top, greaterThanOrEqualTo(poster.top - 0.5));
          expect(badge.bottom, lessThanOrEqualTo(poster.bottom + 0.5));
        }
        final name = tester.getRect(
          find.descendant(of: tile, matching: find.text(look.title)),
        );
        expect(name.top, greaterThanOrEqualTo(poster.bottom - 0.5));
        expect(name.bottom, lessThanOrEqualTo(cell.bottom + 0.5));
      }
    });

    testWidgets('a tile is one button read as name, type, year and state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server());
      final year = DateTime.parse(
        results('discover_movies_upcoming').first['releaseDate']! as String,
      ).year;
      for (final look in _looks) {
        final node = tester.getSemantics(_tile(look.title));
        final label = node.label;
        expect(
          label.startsWith('${look.title}, Movie, $year, ${look.word}'),
          isTrue,
          reason: label,
        );
        if (look.word4k case final word?) {
          expect(label, contains(word));
        }
        expect(node, isSemantics(isButton: true, hasTapAction: true));
        var parts = 0;
        node.visitChildren((child) {
          parts++;
          return true;
        });
        expect(parts, 0, reason: 'one node for the whole tile');
      }
      handle.dispose();
    });

    testWidgets('tapping a tile opens the title of that tile', (tester) async {
      final router = await _open(tester, _server());
      for (final (index, look) in _looks.indexed) {
        await tapOn(tester, _tile(look.title));
        expect(
          router.state.uri.toString(),
          contains('${5000 + index}'),
          reason: look.title,
        );
        router.pop();
        await settle(tester);
      }
    });

    testWidgets('a tile opens the same title page as the row of the list', (
      tester,
    ) async {
      final layout = _Layout();
      final router = await _open(tester, _server(), layout: layout);
      await tapOn(tester, find.text(_looks[1].title));
      final fromList = router.state.uri.toString();
      router.pop();
      await settle(tester);
      await tapOn(tester, find.byTooltip('Show as a poster grid'));
      await tapOn(tester, _tile(_looks[1].title));
      expect(router.state.uri.toString(), fromList);
    });

    testWidgets('the status of a title is read once and the badge follows it', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server);
      expect(server.reads('movie/5001'), hasLength(1));
      expect(server.reads('movie/5003'), isEmpty);
    });

    testWidgets('a status that could not be read is said on the tile', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/movie/5001', answered(500, '{}'));
      await _open(tester, server);
      final tile = _tile(_looks[1].title);
      expect(_wordIn(tile, 'Status not read'), findsOneWidget);
      expect(_wordIn(_tile(_looks[0].title), 'Status not read'), findsNothing);
    });

    testWidgets('only the tiles near the screen are built', (tester) async {
      final base = results('discover_movies_upcoming', Product.jellyseerr);
      final many = {
        'page': 1,
        'totalPages': 5,
        'results': [
          for (var i = 0; i < 60; i++)
            {...base.first, 'id': 7000 + i, 'title': 'Title number $i'},
        ],
      };
      await _open(tester, _server(page: many), size: const Size(400, 640));
      expect(find.text('Title number 0'), findsOneWidget);
      expect(find.text('Title number 59'), findsNothing);
      expect(
        find.byType(DiscoverTile, skipOffstage: false).evaluate().length,
        lessThan(20),
      );
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -60000));
      await settle(tester);
      expect(find.text('Title number 59'), findsOneWidget);
      expect(find.text('Title number 0'), findsNothing);
    });

    testWidgets('Show more reads the next page in the grid', (tester) async {
      final server = _server();
      await _open(tester, server);
      await tester.ensureVisible(find.text('Show more'));
      await tapOn(tester, find.text('Show more'));
      expect(server.reads('discover/trending').last.query['page'], ['2']);
    });

    testWidgets('the place in the list is kept when the layout changes', (
      tester,
    ) async {
      final base = results('discover_movies_upcoming', Product.jellyseerr);
      final many = {
        'page': 1,
        'totalPages': 5,
        'results': [
          for (var i = 0; i < 40; i++)
            {...base.first, 'id': 7000 + i, 'title': 'Title number $i'},
        ],
      };
      await _open(
        tester,
        _server(page: many),
        layout: _Layout(),
        size: const Size(400, 640),
      );
      await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
      await settle(tester);
      await tapOn(tester, find.byTooltip('Show as a poster grid'));
      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).last,
      );
      expect(scrollable.position.pixels, greaterThan(0));
    });
  });

  group('Discover grid with a state that only the read of the title gives', () {
    HeldServer thin() {
      final full = _page();
      final entries = [
        for (final entry in full['results']! as List<Object?>)
          {
            ...(entry! as Map<String, Object?>),
            if ((entry as Map<String, Object?>)['mediaInfo']
                case final Map<String, Object?> info)
              'mediaInfo': {'id': info['id']},
          },
      ];
      final server = _server(page: {...full, 'results': entries});
      final detail = {
        ...(full['results']! as List<Object?>)[1]! as Map<String, Object?>,
        'mediaInfo': {
          'id': 12,
          'status': 2,
          'status4k': 2,
          'requests': [
            {'id': 1, 'status': 1, 'is4k': false},
            {'id': 2, 'status': 1, 'is4k': true},
          ],
        },
      };
      server.set('GET api/v1/movie/5001', json(detail));
      return server;
    }

    for (final scale in [1.2, 2.0, 3.0]) {
      testWidgets(
        'keeps every badge inside its tile at ${(scale * 100).round()}% text',
        (tester) async {
          await _open(
            tester,
            thin(),
            size: const Size(320, 12000),
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          final tile = _tile(_looks[1].title);
          expect(_wordIn(tile, 'Waiting for approval'), findsOneWidget);
          expect(_wordIn(tile, '4K: Waiting for approval'), findsOneWidget);
          final cell = tester.getRect(tile);
          for (final look in _looks) {
            final box = tester.getRect(_tile(look.title));
            for (final chip in _chipsIn(_tile(look.title)).evaluate()) {
              final rect = tester.getRect(find.byWidget(chip.widget));
              expect(rect.bottom, lessThanOrEqualTo(box.bottom + 0.5));
            }
          }
          expect(cell.height, greaterThan(0));
        },
      );
    }

    for (final width in [320.0, 360.0]) {
      for (final scale in [1.0, 1.05, 1.1, 1.15, 1.2, 1.3, 1.5, 2.0, 3.0]) {
        testWidgets('overflows nowhere at ${width.round()} dp and '
            '${(scale * 100).round()}% text with 4K, a failed read and the '
            'longest word', (tester) async {
          final server = thin();
          for (final index in [0, 1, 4]) {
            final full = _page()['results']! as List<Object?>;
            server.set(
              'GET api/v1/movie/${5000 + index}',
              json({
                ...(full[index]! as Map<String, Object?>),
                'mediaInfo': {
                  'id': 11 + index,
                  'status': 2,
                  'status4k': 2,
                  'requests': [
                    {'id': 1, 'status': 1, 'is4k': false},
                    {'id': 2, 'status': 1, 'is4k': true},
                  ],
                },
              }),
            );
          }
          server.set('GET api/v1/movie/5002', answered(500, '{}'));
          await _open(
            tester,
            server,
            size: Size(width, 12000),
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          for (final look in _looks) {
            final tile = _tile(look.title);
            final box = tester.getRect(tile);
            final chips = _chipsIn(tile);
            expect(chips, findsWidgets, reason: look.title);
            for (final chip in chips.evaluate()) {
              final rect = tester.getRect(find.byWidget(chip.widget));
              expect(rect.left, greaterThanOrEqualTo(box.left - 0.5));
              expect(rect.right, lessThanOrEqualTo(box.right + 0.5));
              expect(rect.bottom, lessThanOrEqualTo(box.bottom + 0.5));
            }
            expectTextFits(
              find.descendant(of: tile, matching: find.byType(StateChip)),
            );
          }
          expect(
            _wordIn(_tile(_looks[2].title), 'Status not read'),
            findsOneWidget,
          );
        });
      }
    }

    testWidgets('has the same height whether the list or the read gives it', (
      tester,
    ) async {
      await _open(
        tester,
        _server(),
        size: const Size(320, 12000),
        textScale: 2,
      );
      final listed = tester.getSize(_tile(_looks[1].title)).height;
      await _open(tester, thin(), size: const Size(320, 12000), textScale: 2);
      expect(tester.getSize(_tile(_looks[1].title)).height, listed);
    });
  });

  group('Discover grid rating', () {
    const rated = {'voteAverage': 8.14, 'voteCount': 120};

    Finder caption(String title) => find.descendant(
      of: _tile(title),
      matching: find.textContaining('out of 10', findRichText: true),
    );

    testWidgets('is added to the facts with a star', (tester) async {
      await _open(tester, _server(page: _page(vote: rated)));
      final facts = tester.widget<RichText>(caption(_looks[3].title));
      final shown = facts.text.toPlainText(includeSemanticsLabels: false);
      expect(shown, contains(String.fromCharCode(Icons.star.codePoint)));
      expect(shown, startsWith('Movie · 2026 · '));
      expect(shown, endsWith(' 8.1'));
    });

    testWidgets('is said in words to a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server(page: _page(vote: rated)));
      final label = tester.getSemantics(_tile(_looks[3].title)).label;
      expect(label, contains('8.1 out of 10'));
      expect(label, isNot(contains(String.fromCharCode(Icons.star.codePoint))));
      expect(label.indexOf('8.1 out of 10'), lessThan(label.indexOf('Not')));
      handle.dispose();
    });

    testWidgets('is left out when the server sent none', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _server());
      expect(caption(_looks[3].title), findsNothing);
      final facts = tester.widget<RichText>(
        find.descendant(
          of: _tile(_looks[3].title),
          matching: find.textContaining('Movie', findRichText: true),
        ),
      );
      expect(
        facts.text.toPlainText(includeSemanticsLabels: false),
        'Movie · 2026',
      );
      final label = tester.getSemantics(_tile(_looks[3].title)).label;
      expect(label, isNot(contains('out of 10')));
      expect(label, isNot(contains('0.0')));
      handle.dispose();
    });

    testWidgets('is left out for a title nobody voted on', (tester) async {
      await _open(
        tester,
        _server(page: _page(vote: const {'voteAverage': 8.1, 'voteCount': 0})),
      );
      expect(caption(_looks[3].title), findsNothing);
    });

    testWidgets('is left out for a vote average of zero', (tester) async {
      await _open(
        tester,
        _server(page: _page(vote: const {'voteAverage': 0, 'voteCount': 50})),
      );
      expect(caption(_looks[3].title), findsNothing);
    });

    testWidgets('is left out for a vote average above ten', (tester) async {
      await _open(
        tester,
        _server(page: _page(vote: const {'voteAverage': 11, 'voteCount': 50})),
      );
      expect(caption(_looks[3].title), findsNothing);
    });

    testWidgets('leaves the state chips as they were', (tester) async {
      await _open(tester, _server(page: _page(vote: rated)));
      for (final look in _looks) {
        expect(
          _wordIn(_tile(look.title), look.word),
          findsOneWidget,
          reason: look.title,
        );
      }
    });

    testWidgets('asks for no picture when artwork is off', (tester) async {
      final artwork = _Artwork(allowed: false);
      await _open(
        tester,
        _server(page: _page(vote: rated)),
        artwork: artwork,
      );
      expect(caption(_looks[3].title), findsOneWidget);
      expect(artwork.served, 0);
      expect(find.byType(Image), findsNothing);
    });

    for (final (name, brightness, black) in [
      ('light', Brightness.light, false),
      ('dark', Brightness.dark, false),
      ('true black', Brightness.dark, true),
    ]) {
      for (final scale in [1.0, 1.3, 2.0, 3.0]) {
        testWidgets('fits a tile at 320 dp, ${scale * 100}% text, $name', (
          tester,
        ) async {
          await _open(
            tester,
            _server(
              page: _page(first: _longTitle, vote: rated),
            ),
            size: const Size(320, 12000),
            textScale: scale,
            brightness: brightness,
            trueBlack: black,
          );
          expect(tester.takeException(), isNull);
          for (final look in _looks) {
            final title = look == _looks.first ? _longTitle : look.title;
            final facts = caption(title);
            expectCaptionFits(facts);
            final cell = tester.getRect(_tile(title));
            expect(
              tester.getRect(facts).bottom,
              lessThanOrEqualTo(cell.bottom + 0.5),
            );
            expect(
              tester.getRect(facts).right,
              lessThanOrEqualTo(cell.right + 0.5),
            );
          }
        });
      }
    }
  });

  group('Discover grid caption height with the rating', () {
    const tenOutOfTen = {'voteAverage': 10, 'voteCount': 9000};

    final fullest = <(String, Map<String, Object?>)>[
      ('Partly Both', {'id': 21, 'status': 4, 'status4k': 4}),
      (
        'Waiting Both',
        {
          'id': 22,
          'status': 2,
          'status4k': 2,
          'requests': [
            {'id': 1, 'status': 1, 'is4k': false},
            {'id': 2, 'status': 1, 'is4k': true},
          ],
        },
      ),
      ('Available Both', {'id': 23, 'status': 5, 'status4k': 5}),
      ('Processing Both', {'id': 24, 'status': 3, 'status4k': 3}),
    ];

    Map<String, Object?> onlyTheLast() {
      final results = [
        for (final (index, (title, info)) in fullest.indexed)
          {..._entry(100 + index, title, info), ...tenOutOfTen},
      ];
      return {
        'page': 1,
        'totalPages': 1,
        'totalResults': results.length,
        'results': results,
      };
    }

    for (final scale in [1.0, 1.15, 1.3, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('keeps tiles with the fullest chips whole at 320 dp, '
          '${scale * 100}% text', (tester) async {
        await _open(
          tester,
          _server(page: onlyTheLast()),
          size: const Size(320, 12000),
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        for (final (title, _) in fullest) {
          final facts = find.descendant(
            of: _tile(title),
            matching: find.textContaining('out of 10', findRichText: true),
          );
          expectCaptionFits(facts);
          final cell = tester.getRect(_tile(title));
          expect(
            tester.getRect(facts).bottom,
            lessThanOrEqualTo(cell.bottom + 0.5),
            reason: title,
          );
        }
      });
    }
  });

  group('Discover grid artwork', () {
    testWidgets('shows the poster when artwork is on', (tester) async {
      final artwork = _Artwork(allowed: true);
      await _open(tester, _server(), artwork: artwork);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      expect(artwork.served, greaterThan(0));
      expect(find.byType(Image), findsWidgets);
      expect(find.text('MR'), findsNothing);
      for (final (index, look) in _looks.indexed) {
        final images = find.descendant(
          of: _tile(look.title),
          matching: find.byType(Image),
        );
        expect(images, findsOneWidget, reason: look.title);
        final shown = tester.widget<Image>(images).image;
        final source = shown is ResizeImage ? shown.imageProvider : shown;
        expect(
          artwork.given.entries
              .where((entry) => identical(entry.key, source))
              .single
              .value,
          contains('poster-$index'),
          reason: look.title,
        );
      }
    });

    testWidgets('shows the initials and asks for no image when it is off', (
      tester,
    ) async {
      final artwork = _Artwork(allowed: false);
      await _open(tester, _server(), artwork: artwork);
      expect(artwork.served, 0);
      expect(find.byType(Image), findsNothing);
      for (final (title, initials) in [
        ('Metropolis Rising', 'MR'),
        ('Night of the Hunter', 'NO'),
        ('Partly Seen', 'PS'),
        ('Plain Title', 'PT'),
      ]) {
        expect(
          find.descendant(of: _tile(title), matching: find.text(initials)),
          findsOneWidget,
          reason: title,
        );
      }
    });
  });

  group('Discover grid layout', () {
    int columns(WidgetTester tester) => {
      for (final look in _looks.skip(1))
        tester.getTopLeft(_tile(look.title)).dx.round(),
    }.length;

    testWidgets('has two columns at 320 dp', (tester) async {
      await _open(tester, _server(), size: const Size(320, 3000));
      expect(columns(tester), 2);
    });

    testWidgets('has more columns on a wide screen', (tester) async {
      await _open(tester, _server(), size: const Size(1000, 3000));
      expect(columns(tester), greaterThan(2));
    });

    for (final scale in [1.0, 1.2, 1.5, 2.0, 3.0]) {
      final percent = (scale * 100).round();

      testWidgets('shows whole names at 320 dp and $percent% text', (
        tester,
      ) async {
        await _open(
          tester,
          _server(page: _page(first: _longTitle)),
          size: const Size(320, 12000),
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        expect(columns(tester), scale <= 1.3 ? 2 : 1);
        final name = find.descendant(
          of: _tile(_longTitle),
          matching: find.text(_longTitle),
        );
        expectTextFits(name);
        final paragraph = tester.renderObject<RenderParagraph>(name);
        expect(paragraph.didExceedMaxLines, isFalse);
        final cell = tester.getRect(_tile(_longTitle));
        expect(tester.getRect(name).bottom, lessThanOrEqualTo(cell.bottom));
        expectTextFits(find.byType(StateChip).first.hitTestable());
        for (final look in _looks.skip(1)) {
          final tile = _tile(look.title);
          for (final chip in _chipsIn(tile).evaluate()) {
            final box = tester.getRect(find.byWidget(chip.widget));
            expect(
              box.bottom,
              lessThanOrEqualTo(tester.getRect(tile).bottom + 0.5),
            );
          }
        }
        for (final look in _looks.skip(1)) {
          final word = find.descendant(
            of: _tile(look.title),
            matching: find.text(look.word),
          );
          expectTextFits(word);
          expect(
            tester.getRect(word).right,
            lessThanOrEqualTo(tester.getRect(_tile(look.title)).right + 0.5),
          );
        }
      });

      testWidgets('is accessible in three themes at $percent% text', (
        tester,
      ) async {
        await _open(
          tester,
          _server(page: _page(first: _longTitle)),
          size: const Size(320, 640),
          textScale: scale,
          followsPlatform: true,
        );
        await expectAccessible(tester);
      });
    }

    for (final (label, black) in [('dark', false), ('true black', true)]) {
      testWidgets('is drawn on a truly dark page in $label', (tester) async {
        await _open(
          tester,
          _server(),
          size: const Size(320, 3000),
          brightness: Brightness.dark,
          trueBlack: black,
        );
        final page = Theme.of(tester.element(find.byType(Scaffold).first));
        expect(page.brightness, Brightness.dark);
        final luminance = page.colorScheme.surface.computeLuminance();
        expect(black ? luminance == 0 : luminance < 0.05, isTrue);
        expect(_tile('Plain Title'), findsOneWidget);
        expectTextFits(find.text('Plain Title'));
      });
    }
  });
}
