import 'dart:ui' show SemanticsAction;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _route = ModuleRoute(instanceId: instanceId, path: 'readarr/authors/1');

class _Layout implements CoversLayoutScope {
  CoversLayout saved = CoversLayout.covers;

  final writes = <CoversLayout>[];

  @override
  Future<CoversLayout> read() async => saved;

  @override
  Future<void> save(CoversLayout layout) async {
    writes.add(layout);
    saved = layout;
  }
}

class _Pictures implements ArtworkLoader {
  _Pictures({required this.allowed});

  final bool allowed;

  final asked = <MediaImage>[];

  final given = <String>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    if (!allowed) return null;
    final name = 'picture:${image.instancePath}';
    given.add(name);
    return AssetImage(name);
  }
}

FakeReadarr _held() {
  final server = FakeReadarr()..holdPage();
  for (final book in server.books) {
    book['title'] = 'Book ${book['id']}';
  }
  server.series.single['title'] = 'Radch Cycle';
  return server;
}

void _screen(WidgetTester tester, double width, [double height = 8000]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder _cover(int id) => find.byKey(ValueKey('book-cover-$id'));

Finder _menu(int id) => find.byKey(ValueKey('book-menu-$id'));

Finder _inCover(int id, Finder what) =>
    find.descendant(of: _cover(id), matching: what);

Finder get _tiles => find.byWidgetPredicate((widget) {
  final key = widget.key;
  return key is ValueKey<String> && key.value.startsWith('book-cover-');
});

Finder get _toggle => find.byKey(const ValueKey('books-layout-toggle'));

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;

void main() {
  late FakeReadarr server;
  late _Layout layout;
  late Screens screens;

  setUp(() {
    server = _held();
    layout = _Layout();
    screens = Screens(server: server, booksLayout: layout);
  });

  Future<void> covers(WidgetTester tester, {double textScale = 1}) async {
    await screens.open(tester, _route, textScale: textScale);
  }

  group('the toggle', () {
    testWidgets('starts on the covers beside the order and says what it '
        'switches to', (tester) async {
      _screen(tester, 400);
      final handle = tester.ensureSemantics();
      await screens.open(tester, _route);

      expect(_cover(1), findsOneWidget);
      expect(find.byType(MonitorToggle), findsNothing);
      expect(find.text('By release date'), findsOneWidget);
      expect(find.text('List'), findsOneWidget);
      expect(find.byIcon(Icons.view_list_outlined), findsOneWidget);
      expect(find.byTooltip('Show the books as a list'), findsOneWidget);
      expect(tester.getSize(_toggle).height, greaterThanOrEqualTo(48));
      expect(find.bySemanticsLabel('Show the books as a list'), findsOneWidget);
      expect(layout.writes, isEmpty);
      handle.dispose();
    });

    testWidgets('switches to the list and back', (tester) async {
      _screen(tester, 400);
      await covers(tester);

      await tester.tap(_toggle);
      await tester.pumpAndSettle();

      expect(_cover(1), findsNothing);
      expect(find.byType(MonitorToggle), findsNWidgets(14));
      expect(find.text('Covers'), findsOneWidget);
      expect(find.byIcon(Icons.grid_view), findsOneWidget);
      expect(find.byTooltip('Show the books as covers'), findsOneWidget);

      await tester.tap(_toggle);
      await tester.pumpAndSettle();

      expect(_cover(1), findsOneWidget);
      expect(find.byType(MonitorToggle), findsNothing);
    });

    testWidgets('is remembered, and a saved list is honoured', (tester) async {
      _screen(tester, 400);
      await covers(tester);

      await tester.tap(_toggle);
      await tester.pumpAndSettle();
      expect(layout.writes, [CoversLayout.list]);
      await tester.tap(_toggle);
      await tester.pumpAndSettle();
      expect(layout.writes, [CoversLayout.list, CoversLayout.covers]);

      layout.saved = CoversLayout.list;
      screens = Screens(server: server, booksLayout: layout);
      await screens.open(tester, _route);

      expect(_cover(1), findsNothing);
      expect(find.byType(MonitorToggle), findsNWidgets(14));
      expect(find.text('Covers'), findsOneWidget);
    });

    testWidgets('works when no place to keep the choice is given', (
      tester,
    ) async {
      _screen(tester, 400);
      screens = Screens(server: server);
      await covers(tester);

      expect(_cover(1), findsOneWidget);
      await tester.tap(_toggle);
      await tester.pumpAndSettle();
      expect(_cover(1), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('the filter on the shelf', () {
    testWidgets('keeps Missing working with its count', (tester) async {
      _screen(tester, 400);
      await covers(tester);
      expect(_tiles.evaluate().length, 14);

      await tester.tap(find.byKey(const ValueKey('book-filter-missing')));
      await tester.pumpAndSettle();

      expect(find.text('Missing 9'), findsOneWidget);
      expect(_tiles.evaluate().length, 9);
      for (final element in _tiles.evaluate()) {
        final id = (element.widget.key! as ValueKey<String>).value;
        expect(
          find.descendant(
            of: find.byKey(ValueKey(id)),
            matching: find.text('Missing'),
          ),
          findsOneWidget,
          reason: id,
        );
      }
    });
  });

  group('the order of the covers', () {
    testWidgets('puts the latest release first', (tester) async {
      _screen(tester, 400);
      await covers(tester);

      expect(_tiles.evaluate().length, 14);
      expect(_top(tester, 'Book 11'), lessThan(_top(tester, 'Book 8')));
      expect(_top(tester, 'Book 8'), lessThan(_top(tester, 'Book 3')));
    });

    testWidgets('groups by series under the series name with the position '
        'on each tile', (tester) async {
      _screen(tester, 400);
      await covers(tester);
      await tester.tap(find.text('By series'));
      await tester.pumpAndSettle();

      expect(find.text('Radch Cycle'), findsOneWidget);
      expect(find.text('2 of 8 books on disk'), findsOneWidget);
      expect(find.text('Not in a series'), findsOneWidget);
      expect(find.byType(MonitorToggle), findsNothing);
      for (final (id, position) in [
        (3, '0.5'),
        (5, '0.6'),
        (1, '1'),
        (2, '2'),
        (4, '3'),
      ]) {
        expect(
          _inCover(id, find.textContaining('Book $position of the series')),
          findsOneWidget,
          reason: 'book $id',
        );
      }
      final order = [3, 5, 1, 2, 4];
      for (var i = 1; i < order.length; i++) {
        final first = tester.getTopLeft(_cover(order[i - 1]));
        final second = tester.getTopLeft(_cover(order[i]));
        expect(
          first.dy < second.dy ||
              (first.dy == second.dy && first.dx < second.dx),
          isTrue,
          reason: 'book ${order[i - 1]} before ${order[i]}',
        );
      }
      expect(_top(tester, 'Not in a series'), lessThan(_top(tester, 'Book 7')));
      expect(_inCover(7, find.textContaining('of the series')), findsNothing);
    });

    testWidgets('keeps the covers when the series cannot be read', (
      tester,
    ) async {
      _screen(tester, 400);
      server.overrides['series'] = FakeReadarr.body('', status: 500);
      await covers(tester);
      await tester.tap(find.text('By series'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('The series could not be loaded.'),
        findsOneWidget,
      );
      expect(_tiles.evaluate().length, 14);
    });
  });

  group('a cover', () {
    testWidgets('shows the title, the year and the state of its own book', (
      tester,
    ) async {
      _screen(tester, 400);
      await covers(tester);

      for (final (id, year, state) in [
        (1, '2013', 'Downloaded'),
        (2, '2014', 'Downloaded'),
        (3, '2012', 'Missing'),
        (11, '2026', 'Missing'),
      ]) {
        expect(_inCover(id, find.text('Book $id')), findsOneWidget);
        expect(_inCover(id, find.text(year)), findsOneWidget, reason: '$id');
        expect(_inCover(id, find.text(state)), findsOneWidget, reason: '$id');
      }
    });

    testWidgets('carries its state in a corner chip of its colour, with an '
        'icon, the word and a tooltip', (tester) async {
      _screen(tester, 400);
      await covers(tester);

      for (final (id, state, icon, word) in [
        (1, ItemState.downloaded, Icons.check_circle, 'Downloaded'),
        (3, ItemState.missing, Icons.error_outline, 'Missing'),
      ]) {
        final chip = _inCover(id, find.byType(CoverStateChip));
        expect(chip, findsOneWidget, reason: word);
        expect(tester.widget<CoverStateChip>(chip).state, state);
        final glyph = tester.widget<Icon>(
          find.descendant(of: chip, matching: find.byIcon(icon)),
        );
        expect(glyph.color, ItemStateColors.dark.of(state).accent);
        expect(find.descendant(of: chip, matching: find.text(word)), findsOne);
        expect(
          find.descendant(
            of: chip,
            matching: find.byWidgetPredicate(
              (widget) => widget is Tooltip && widget.message == word,
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: _cover(id), matching: find.byType(StateChip)),
          findsNothing,
        );
      }
    });

    testWidgets('leaves the saying of the state to the tile', (tester) async {
      _screen(tester, 400);
      await covers(tester);

      for (final id in [1, 2, 3]) {
        final chip = tester.widget<CoverStateChip>(
          _inCover(id, find.byType(CoverStateChip)),
        );
        expect(chip.speaks, isFalse, reason: '$id');
        expect(chip.circle, isFalse, reason: '$id');
        expect(chip.fit, CoverStateChipFit.scaleDown, reason: '$id');
      }
    });

    testWidgets('sits in the corner of the cover and never dominates it', (
      tester,
    ) async {
      _screen(tester, 320);
      await covers(tester);

      for (final id in [1, 2, 3]) {
        final poster = tester.getRect(_inCover(id, find.byType(ArtworkPoster)));
        final chip = tester.getRect(_inCover(id, find.byType(CoverStateChip)));
        expect(chip.left, closeTo(poster.left + 4, 1), reason: '$id');
        expect(chip.bottom, closeTo(poster.bottom - 4, 1), reason: '$id');
        expect(chip.width, lessThanOrEqualTo(poster.width * 0.6 + 0.5));
        expect(
          chip.width * chip.height,
          lessThan(poster.width * poster.height * 0.15),
          reason: '$id',
        );
      }
    });

    for (final scale in [1.0, 1.2, 1.3, 2.0, 3.0]) {
      testWidgets('writes the state word under the cover only from 130% '
          'text, at ${scale * 100}%', (tester) async {
        _screen(tester, 320);
        useTextScale(tester, scale);
        await covers(tester, textScale: scale);

        final below = scale >= 1.3;
        final tile = _tiles.first;
        final line = find.descendant(
          of: tile,
          matching: find.byType(StateChip),
        );
        expect(line, below ? findsOneWidget : findsNothing);
        final chip = find.descendant(
          of: tile,
          matching: find.byType(CoverStateChip),
        );
        final word = tester.widget<CoverStateChip>(chip).word;
        expect(tester.widget<CoverStateChip>(chip).withWord, !below);
        expect(
          find.descendant(of: chip, matching: find.text(word)),
          below ? findsNothing : findsOneWidget,
        );
        if (below) {
          expect(
            find.descendant(of: line, matching: find.text(word)),
            findsOneWidget,
          );
        }
      });
    }

    testWidgets('has no menu and no long press while the books are saved '
        'ones', (tester) async {
      _screen(tester, 400);
      final handle = tester.ensureSemantics();
      await covers(tester);
      await screens.back(tester);
      server.goOffline();
      await screens.open(tester, _route);
      await tester.pumpAndSettle();
      expect(find.textContaining('Read at'), findsOneWidget);
      expect(_cover(12), findsOneWidget);

      final button = tester.widget<PopupMenuButton<Object?>>(
        find.descendant(
          of: find.byKey(const ValueKey('book-menu-12')),
          matching: find.byWidgetPredicate((w) => w is PopupMenuButton),
        ),
      );
      expect(button.enabled, isFalse);
      final semantics = tester.getSemantics(
        find.bySemanticsLabel(RegExp('^Book 12, ')),
      );
      expect(
        semantics.getSemanticsData().hasAction(SemanticsAction.longPress),
        isFalse,
      );
      expect(
        semantics.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );
      await tester.longPress(_cover(12));
      await tester.pumpAndSettle();
      expect(find.text('Monitor Book 12'), findsNothing);
      expect(find.text('Search for Book 12'), findsNothing);
      handle.dispose();
    });

    testWidgets('opens the menu of the book on a long press', (tester) async {
      _screen(tester, 400);
      await covers(tester);

      await tester.longPress(_cover(2));
      await tester.pumpAndSettle();

      expect(find.text('Monitor Book 2'), findsOneWidget);
      expect(find.text('Search for Book 2'), findsOneWidget);
    });

    testWidgets('says the book, its author, year and state as one button', (
      tester,
    ) async {
      _screen(tester, 400);
      final handle = tester.ensureSemantics();
      final author = (server.authors.single['authorName'] ?? '') as String;
      await covers(tester);

      for (final label in [
        'Book 1, $author, 2013, Downloaded',
        'Book 3, $author, 2012, Missing',
        'Book 11, $author, 2026, Missing',
      ]) {
        final found = find.bySemanticsLabel(label);
        expect(found, findsOneWidget, reason: label);
        expect(
          tester.getSemantics(found),
          matchesSemantics(
            label: label,
            isButton: true,
            hasTapAction: true,
            hasLongPressAction: true,
          ),
          reason: label,
        );
      }
      handle.dispose();
    });

    testWidgets('opens the page of its own book', (tester) async {
      _screen(tester, 400);
      await covers(tester);
      screens.slots.clear();

      await tester.tap(_cover(3));
      await tester.pumpAndSettle();

      expect(
        {
          for (final slot in screens.slots)
            if (slot.item.kind == MediaKind.book) slot.item,
        },
        {_bookRef(3)},
      );
    });

    testWidgets('keeps the menu at 48 dp with the name of the book', (
      tester,
    ) async {
      _screen(tester, 400);
      final handle = tester.ensureSemantics();
      await covers(tester);

      for (final id in [1, 2, 3]) {
        expect(_menu(id), findsOneWidget);
        final size = tester.getSize(_menu(id));
        expect(size.width, greaterThanOrEqualTo(48), reason: 'book $id');
        expect(size.height, greaterThanOrEqualTo(48), reason: 'book $id');
        expect(find.byTooltip('Options for Book $id'), findsOneWidget);
      }
      handle.dispose();
    });

    testWidgets('monitors and searches only the book whose menu it is', (
      tester,
    ) async {
      _screen(tester, 400);
      await covers(tester);

      await tester.tap(_menu(2));
      await tester.pumpAndSettle();
      expect(find.text('Monitor Book 2'), findsOneWidget);
      expect(find.text('Search for Book 2'), findsOneWidget);
      await tester.tap(find.text('Monitor Book 2'));
      await tester.pumpAndSettle();

      final puts = [
        for (final request in server.writes)
          if (request.path == 'api/v1/book/monitor') sentBody(request),
      ];
      expect(puts, [
        {
          'bookIds': [2],
          'monitored': false,
        },
      ]);

      await tester.tap(_menu(3));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search for Book 3'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Search'));
      await tester.pumpAndSettle();

      final commands = [
        for (final request in server.writes)
          if (request.path == 'api/v1/command') sentBody(request),
      ];
      expect(commands, [
        {
          'name': 'BookSearch',
          'bookIds': [3],
        },
      ]);
    });
  });

  group('the artwork of a cover', () {
    testWidgets('asks for the cover of its own book', (tester) async {
      _screen(tester, 400);
      final pictures = _Pictures(allowed: true);
      screens = Screens(server: server, artwork: pictures, booksLayout: layout);
      await covers(tester);

      for (final id in [1, 2, 3]) {
        final images = tester
            .widgetList<Image>(_inCover(id, find.byType(Image)))
            .toList();
        expect(images, isNotEmpty, reason: 'book $id');
        for (final image in images) {
          final provider = image.image;
          final inner = provider is ResizeImage
              ? provider.imageProvider
              : provider;
          expect(
            inner,
            isA<AssetImage>().having(
              (asset) => asset.assetName,
              'name',
              contains('book/$id/'),
            ),
            reason: 'book $id',
          );
        }
      }
    });

    testWidgets('shows the placeholder and asks for no picture when third '
        'party artwork is off', (tester) async {
      _screen(tester, 400);
      final pictures = _Pictures(allowed: false);
      screens = Screens(server: server, artwork: pictures, booksLayout: layout);
      await covers(tester);

      expect(pictures.given, isEmpty);
      expect(find.byType(Image, skipOffstage: false), findsNothing);
      for (final id in [1, 2, 3]) {
        expect(_inCover(id, find.byType(Image)), findsNothing);
        expect(_inCover(id, find.byIcon(Icons.book_outlined)), findsOneWidget);
      }
    });
  });

  group('the shelf of covers', () {
    List<double> lefts(WidgetTester tester) => {
      for (final element in _tiles.evaluate())
        (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dx,
    }.toList()..sort();

    testWidgets('has portrait covers, two thirds as wide as high, that fill '
        'their tile', (tester) async {
      _screen(tester, 400);
      await covers(tester);

      for (final id in [1, 2, 3]) {
        final size = tester.getSize(_inCover(id, find.byType(ArtworkPoster)));
        expect(size.width / size.height, closeTo(2 / 3, 0.01), reason: '$id');
        expect(size.width, tester.getSize(_cover(id)).width, reason: '$id');
      }
    });

    testWidgets('has two columns at 320 dp', (tester) async {
      _screen(tester, 320);
      await covers(tester);

      expect(lefts(tester).toSet(), hasLength(2));
    });

    testWidgets('has more columns when it is wider', (tester) async {
      _screen(tester, 900);
      await covers(tester);

      expect(lefts(tester).toSet().length, greaterThan(2));
    });

    for (final scale in [2.0, 3.0]) {
      testWidgets('has one column at 320 dp and ${scale * 100}% text', (
        tester,
      ) async {
        _screen(tester, 320);
        useTextScale(tester, scale);
        await covers(tester, textScale: scale);

        expect(lefts(tester).toSet(), hasLength(1));
      });
    }

    testWidgets('builds only the covers that are near the screen', (
      tester,
    ) async {
      _screen(tester, 400, 800);
      final template = byId(server.books, 1);
      for (var id = 100; id < 400; id++) {
        server.books.add({...template, 'id': id, 'title': 'Book $id'});
      }
      await covers(tester);
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -600));
      await tester.pumpAndSettle();

      final everywhere = find.byWidgetPredicate((widget) {
        final key = widget.key;
        return key is ValueKey<String> && key.value.startsWith('book-cover-');
      }, skipOffstage: false);
      expect(everywhere.evaluate().length, lessThan(30));
      expect(everywhere, findsWidgets);
      expect(
        find.byKey(const ValueKey('book-cover-399'), skipOffstage: false),
        findsNothing,
      );
      expect(
        find.byType(CoverStateChip, skipOffstage: false).evaluate().length,
        lessThan(30),
      );
    });
  });

  group('the covers at 320 dp and large text', () {
    void longTitles() {
      byId(server.books, 1)['title'] =
          'A book whose title is long enough to wrap onto many lines';
      byId(server.books, 3)['title'] = 'Supercalifragilisticexpialidocious';
    }

    for (final scale in [1.0, 1.3, 1.5, 2.0, 2.5, 3.0]) {
      for (final theme in ['light', 'dark', 'true black']) {
        testWidgets('fit without overflow at ${scale * 100}% in $theme', (
          tester,
        ) async {
          _screen(tester, 320);
          useTextScale(tester, scale);
          longTitles();
          if (theme != 'light') {
            screens.darkTheme = ArrTheme.dark(trueBlack: theme == 'true black');
            tester.platformDispatcher.platformBrightnessTestValue =
                Brightness.dark;
            addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue,
            );
          }
          await covers(tester, textScale: scale);

          expect(tester.takeException(), isNull);
          expect(_tiles, findsWidgets);
          for (final element in find.byType(CoverStateChip).evaluate()) {
            final chip = tester.getRect(
              find.byElementPredicate((e) => e == element),
            );
            final tile = tester.getRect(
              find
                  .ancestor(
                    of: find.byElementPredicate((e) => e == element),
                    matching: find.byType(ClipRRect),
                  )
                  .first,
            );
            expect(chip.width, lessThanOrEqualTo(tile.width * 0.6 + 0.5));
          }
        });
      }

      testWidgets('show every title and state in full at ${scale * 100}%', (
        tester,
      ) async {
        _screen(tester, 320);
        useTextScale(tester, scale);
        longTitles();
        await covers(tester, textScale: scale);

        expect(tester.takeException(), isNull);
        expectTextFits(
          find.descendant(of: _tiles, matching: find.byType(Text)),
        );
        var checked = 0;
        for (var page = 0; page < 40; page++) {
          for (final tileElement in _tiles.evaluate()) {
            final tileBox = tileElement.renderObject! as RenderBox;
            final tile = tileBox.localToGlobal(Offset.zero) & tileBox.size;
            final texts = find.descendant(
              of: find.byElementPredicate((e) => e == tileElement),
              matching: find.byType(Text),
            );
            for (final element in texts.evaluate()) {
              final box = element.renderObject! as RenderBox;
              final rect = box.localToGlobal(Offset.zero) & box.size;
              expect(rect.bottom, lessThanOrEqualTo(tile.bottom + 0.5));
              checked++;
            }
          }
          await tester.drag(
            find.byType(Scrollable).last,
            const Offset(0, -300),
          );
          await tester.pumpAndSettle();
        }
        expect(checked, greaterThan(14));
      });
    }

    for (final (label, trueBlack) in [
      ('light and dark', false),
      ('true black', true),
    ]) {
      testWidgets('are readable and reachable in $label', (tester) async {
        _screen(tester, 320, 640);
        useTextScale(tester, 3);
        longTitles();
        final handle = tester.ensureSemantics();
        if (trueBlack) {
          screens.darkTheme = ArrTheme.dark(trueBlack: true);
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        await covers(tester, textScale: 3);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(
          tester,
          bothThemes: !trueBlack,
          pages: 150,
        );
        handle.dispose();
      });
    }

    testWidgets('are truly dark in true black', (tester) async {
      _screen(tester, 400);
      screens.darkTheme = ArrTheme.dark(trueBlack: true);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await covers(tester);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
      final background =
          scaffold.backgroundColor ??
          Theme.of(tester.element(_cover(1))).scaffoldBackgroundColor;
      expect(background.computeLuminance(), lessThan(0.01));
    });
  });
}

ItemRef _bookRef(int id) =>
    ItemRef(instanceId: instanceId, kind: MediaKind.book, remoteId: id);
