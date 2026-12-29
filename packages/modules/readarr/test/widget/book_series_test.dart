import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _order = [3, 5, 1, 2, 4, 6, 8, 11];

class _Pictures implements ArtworkLoader {
  _Pictures({required this.allowed});

  final bool allowed;

  final given = <String>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    if (!allowed) return null;
    final name = 'picture:${image.instancePath}';
    given.add(name);
    return AssetImage(name);
  }
}

FakeReadarr _held() {
  final server = FakeReadarr()..holdPage();
  server.books.removeWhere((book) => !_order.contains(book['id']));
  for (final book in server.books) {
    book['title'] = 'Title ${book['id']}';
  }
  server.series.single['title'] = 'Radch Cycle';
  (byId(server.books, 3)['statistics']!
          as Map<String, Object?>)['bookFileCount'] =
      1;
  (byId(server.books, 2)['statistics']!
          as Map<String, Object?>)['bookFileCount'] =
      0;
  byId(server.books, 2)['monitored'] = false;
  byId(server.books, 4)['releaseDate'] = '2090-01-01T00:00:00Z';
  return server;
}

List<Map<String, Object?>> _links(Iterable<int> ids) => [
  for (final (index, id) in ids.indexed)
    {
      'position': '${index + 1}',
      'seriesPosition': index + 1,
      'seriesId': 1,
      'bookId': id,
      'id': 100 + index,
    },
];

int _reads(FakeReadarr server, String path) =>
    server.requests.where((request) => request.path == 'api/v1/$path').length;

void _view(WidgetTester tester, [double width = 1600, double height = 4000]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

final _horizontal = find
    .byWidgetPredicate(
      (widget) => widget is Scrollable && widget.axis == Axis.horizontal,
    )
    .first;

final _vertical = find.byType(Scrollable).first;

Future<Screens> _open(
  WidgetTester tester,
  FakeReadarr server, {
  int bookId = 1,
  double textScale = 1,
  Duration age = Duration.zero,
  ArtworkLoader? artwork,
  bool trueBlack = false,
  bool dark = false,
  bool cached = true,
}) async {
  final screens = Screens(server: server, artwork: artwork);
  if (cached) await ok(screens.harness.library.children(authorRef(1)));
  screens.harness.cache.age = age;
  if (trueBlack) {
    screens.darkTheme = ArrTheme.dark(trueBlack: true);
  }
  if (trueBlack || dark) {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }
  await screens.open(
    tester,
    ModuleRoute(instanceId: instanceId, path: 'readarr/books/$bookId'),
    textScale: textScale,
  );
  return screens;
}

Future<void> _toStrip(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('Radch Cycle'),
    200,
    scrollable: _vertical,
  );
  await tester.pumpAndSettle();
}

Finder _title(int id) => find.descendant(
  of: find.byType(ListView),
  matching: find.text('Title $id'),
);

Finder _tile(int id) =>
    find.ancestor(of: _title(id), matching: find.byType(DecoratedBox));

void main() {
  group('the series of a book', () {
    testWidgets('names the series, the place and every book with its state', (
      tester,
    ) async {
      _view(tester);
      final server = _held();
      final screens = await _open(tester, server);

      expect(find.text('Radch Cycle'), findsOneWidget);
      expect(find.text('Book 3 of 8'), findsOneWidget);
      for (final id in _order) {
        expect(_title(id), findsOneWidget, reason: '$id');
      }
      expect(find.text('This book'), findsOneWidget);
      final states = {
        for (final id in [2, 3, 4, 5])
          id: (await ok(screens.harness.library.item(bookRef(id)))).state,
      };
      expect(states.values.toSet().length, greaterThan(2));
      expect(find.text('Downloaded'), findsWidgets);
      expect(find.text('Unmonitored'), findsOneWidget);
      expect(find.text('Unreleased'), findsOneWidget);
      expect(find.text('Missing'), findsWidgets);
    });

    testWidgets('each state wears its colour, an icon and a word', (
      tester,
    ) async {
      _view(tester);
      final screens = await _open(tester, _held());
      final colors = ItemStateColors.ofContext(
        tester.element(find.text('Radch Cycle')),
      );
      screens.server.requests.clear();

      Color? chip(String word, int id) {
        final found = find.descendant(
          of: _tile(id).first,
          matching: find.byType(StateChip),
        );
        expect(
          find.descendant(of: found, matching: find.text(word)),
          findsOneWidget,
        );
        return ((tester.widget<StateChip>(found).tone).container);
      }

      expect(chip('Downloaded', 3), colors.downloaded.container);
      expect(chip('Missing', 5), colors.missing.container);
      expect(chip('Unmonitored', 2), colors.unmonitored.container);
      expect(chip('Unreleased', 4), colors.unreleased.container);
      expect(
        find.descendant(
          of: _tile(5).first,
          matching: find.byIcon(ItemState.missing.stateIcon),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _tile(3).first,
          matching: find.byIcon(ItemState.downloaded.stateIcon),
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows the current book in its place, marked', (tester) async {
      _view(tester);
      await _open(tester, _held());

      double left(int id) => tester.getTopLeft(_title(id)).dx;
      expect(left(3), lessThan(left(5)));
      expect(left(5), lessThan(left(1)));
      expect(left(1), lessThan(left(2)));
      final marked = find.descendant(
        of: _tile(1).first,
        matching: find.text('This book'),
      );
      expect(marked, findsOneWidget);
      expect(find.text('This book'), findsOneWidget);
    });

    testWidgets('reads the series once, writes nothing and asks for no '
        'book of its own', (tester) async {
      _view(tester);
      final server = _held();
      await _open(tester, server);

      expect(_reads(server, 'series'), 1);
      expect(server.writes, isEmpty);
      final single = server.requests.where(
        (request) => RegExp(r'^api/v1/book/\d+$').hasMatch(request.path),
      );
      expect({for (final request in single) request.path}, {'api/v1/book/1'});
    });

    testWidgets('opens a book of the library on tap', (tester) async {
      _view(tester);
      final server = _held();
      await _open(tester, server);

      await tester.tap(_title(2));
      await tester.pumpAndSettle();

      expect(
        server.requests.map((request) => request.path),
        contains('api/v1/book/2'),
      );
      expect(find.text('Radch Cycle'), findsOneWidget);
    });

    testWidgets('does not open the book of the page again', (tester) async {
      _view(tester);
      final server = _held();
      await _open(tester, server);
      server.requests.clear();

      await tester.tap(_title(1));
      await tester.pumpAndSettle();

      expect(server.requests, isEmpty);
    });

    testWidgets('a book the phone has not saved shows its place and a state '
        'not read, and opens', (tester) async {
      _view(tester);
      final server = _held();
      server.series.single['links'] = _links([..._order, 90]);
      await _open(tester, server);

      expect(find.text('State not read'), findsOneWidget);
      expect(find.textContaining('library'), findsNothing);
      await tester.tap(find.text('State not read'));
      await tester.pumpAndSettle();
      expect(
        server.requests.map((request) => request.path),
        contains('api/v1/book/90'),
      );
    });

    testWidgets('a book opened with nothing saved shows every place, opens '
        'its siblings and asks for no book of its own', (tester) async {
      _view(tester);
      final server = _held();
      await _open(tester, server, cached: false);

      expect(find.text('Book 3 of 8'), findsOneWidget);
      expect(find.text('State not read'), findsNWidgets(7));
      expect(find.text('This book'), findsOneWidget);
      expect(find.textContaining('library'), findsNothing);
      expect(_reads(server, 'series'), 1);
      expect(
        [
          for (final request in server.requests)
            if (request.path == 'api/v1/book') request.query,
        ],
        [
          {
            'authorId': ['1'],
          },
        ],
      );
      final single = {
        for (final request in server.requests)
          if (RegExp(r'^api/v1/book/\d+$').hasMatch(request.path)) request.path,
      };
      expect(single, {'api/v1/book/1'});

      await tester.tap(find.text('Book 0.6'));
      await tester.pumpAndSettle();
      expect(
        server.requests.map((request) => request.path),
        contains('api/v1/book/5'),
      );
      expect(server.writes, isEmpty);
    });

    testWidgets('a book listed twice is one tile and one place', (
      tester,
    ) async {
      _view(tester);
      final server = _held();
      server.series.single['links'] = _links([3, 5, 1, 5, 2, 1]);
      await _open(tester, server);

      expect(find.text('Book 3 of 4'), findsOneWidget);
      expect(find.text('This book'), findsOneWidget);
      expect(_title(5), findsOneWidget);
      expect(_title(1), findsOneWidget);
    });

    testWidgets('the open book listed first is that book', (tester) async {
      _view(tester);
      final server = _held();
      server.series.single['links'] = _links([1, 3, 1]);
      await _open(tester, server);

      expect(find.text('Book 1 of 2'), findsOneWidget);
      expect(find.text('This book'), findsOneWidget);
    });

    testWidgets('a series of several authors keeps the books of others in '
        'place', (tester) async {
      _view(tester);
      final server = _held();
      server.series.single['links'] = _links([91, 1, 92]);
      await _open(tester, server);

      expect(find.text('Book 2 of 3'), findsOneWidget);
      expect(find.text('State not read'), findsNWidgets(2));
      expect(_title(1), findsOneWidget);
    });

    testWidgets('the first and the last book of a series', (tester) async {
      _view(tester);
      final first = await _open(tester, _held(), bookId: 3);
      expect(find.text('Book 1 of 8'), findsOneWidget);
      expect(find.text('This book'), findsOneWidget);
      expect(first.server.writes, isEmpty);

      final last = await _open(tester, _held(), bookId: 11);
      expect(find.text('Book 8 of 8'), findsOneWidget);
      expect(find.text('This book'), findsOneWidget);
      expect(last.server.writes, isEmpty);
    });

    testWidgets('a book of no series shows no section', (tester) async {
      _view(tester);
      final server = _held();
      await _open(tester, server, bookId: 7);

      expect(find.text('Radch Cycle'), findsNothing);
      expect(find.text('Series'), findsNothing);
      expect(find.text('This book'), findsNothing);
    });

    testWidgets('a book named in a series Readarr does not list says so', (
      tester,
    ) async {
      _view(tester);
      final server = _held()..series = [];
      await _open(tester, server);

      expect(find.text('Series'), findsNWidgets(2));
      expect(
        find.text('Readarr does not list this book in a series.'),
        findsOneWidget,
      );
    });

    testWidgets('names the books beyond the strip', (tester) async {
      _view(tester);
      final server = _held();
      server.series.single['links'] = _links([
        1,
        for (var index = 0; index < 44; index++) 5000 + index,
      ]);
      await _open(tester, server);

      expect(find.text('Book 1 of 45'), findsOneWidget);
      expect(find.text('5 more books in the series'), findsOneWidget);
    });

    testWidgets('keeps the current book when it sits past the limit', (
      tester,
    ) async {
      _view(tester);
      final server = _held();
      server.series.single['links'] = _links([
        for (var index = 0; index < 44; index++) 5000 + index,
        1,
      ]);
      await _open(tester, server);
      await tester.scrollUntilVisible(_title(1), 300, scrollable: _horizontal);

      expect(_title(1), findsOneWidget);
      expect(find.text('This book'), findsOneWidget);
      expect(find.text('Book 45 of 45'), findsOneWidget);
      expect(find.text('5 more books in the series'), findsOneWidget);
    });

    testWidgets('exactly forty books are all shown with no count of more', (
      tester,
    ) async {
      _view(tester);
      final server = _held();
      server.series.single['links'] = _links([
        1,
        for (var index = 0; index < 39; index++) 5000 + index,
      ]);
      await _open(tester, server);

      expect(find.textContaining('more book'), findsNothing);
    });

    testWidgets('builds only the tiles that are on screen', (tester) async {
      _view(tester, 400);
      final server = _held();
      server.series.single['links'] = _links([
        1,
        for (var index = 0; index < 200; index++) 5000 + index,
      ]);
      await _open(tester, server);
      await _toStrip(tester);

      final built = find.byType(ArtworkPoster, skipOffstage: false);
      expect(built.evaluate().length, greaterThan(0));
      expect(built.evaluate().length, lessThan(12));
      expect(find.text('Book 40', skipOffstage: false), findsNothing);
    });
  });

  group('the age of the saved books', () {
    testWidgets('books saved over a day ago leave the states out', (
      tester,
    ) async {
      _view(tester);
      final server = _held();
      await _open(tester, server, age: const Duration(hours: 25));

      expect(find.text('Unmonitored'), findsNothing);
      expect(find.text('Unreleased'), findsNothing);
      expect(find.text('In your library'), findsNWidgets(7));
      expect(find.textContaining('more than a day old'), findsOneWidget);
      await tester.tap(_title(5));
      await tester.pumpAndSettle();
      expect(
        server.requests.map((request) => request.path),
        contains('api/v1/book/5'),
      );
    });

    testWidgets('books saved today keep the states and no note', (
      tester,
    ) async {
      _view(tester);
      await _open(tester, _held(), age: const Duration(hours: 23));

      expect(find.text('Unmonitored'), findsOneWidget);
      expect(find.textContaining('more than a day old'), findsNothing);
    });
  });

  group('when the read is slow or fails', () {
    testWidgets('a slow read does not hold the book page', (tester) async {
      _view(tester);
      final server = _held();
      final gate = Completer<void>();
      server
        ..holdPath = 'series'
        ..holdRead = gate;
      final screens = Screens(server: server);
      await ok(screens.harness.library.children(authorRef(1)));
      await screens.open(
        tester,
        const ModuleRoute(instanceId: instanceId, path: 'readarr/books/1'),
        settle: false,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Details'), findsOneWidget);
      expect(_title(5), findsNothing);
      gate.complete();
      await tester.pumpAndSettle();
      expect(_title(5), findsOneWidget);
    });

    testWidgets('a failed read says why, offers Retry and keeps the page', (
      tester,
    ) async {
      _view(tester);
      final server = _held();
      server.overrides['series'] = FakeReadarr.body('', status: 500);
      await _open(tester, server);

      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('This book'), findsNothing);

      server.overrides.remove('series');
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsNothing);
      expect(_title(5), findsOneWidget);
    });

    testWidgets('a failed refresh keeps the strip and shows its age', (
      tester,
    ) async {
      _view(tester);
      final server = _held();
      await _open(tester, server);
      expect(find.byType(QuietStaleNotice), findsNothing);

      server.overrides['series'] = FakeReadarr.body('', status: 500);
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump();
      await tester.pump();

      expect(_title(5), findsOneWidget);
      expect(find.byType(QuietStaleNotice), findsWidgets);
      expect(server.writes, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the covers', () {
    testWidgets('are asked for from their own book', (tester) async {
      _view(tester);
      final pictures = _Pictures(allowed: true);
      await _open(tester, _held(), artwork: pictures);

      for (final id in [3, 5, 2]) {
        expect(
          pictures.given.where((name) => name.contains('book/$id/')),
          isNotEmpty,
          reason: '$id',
        );
      }
    });

    testWidgets('with artwork off show the position and ask for no picture', (
      tester,
    ) async {
      _view(tester);
      final pictures = _Pictures(allowed: false);
      await _open(tester, _held(), artwork: pictures);

      expect(pictures.given, isEmpty);
      expect(find.byType(Image), findsNothing);
      final posters = find.byType(ArtworkPoster);
      expect(posters, findsNWidgets(8));
      for (final number in [1, 2, 3, 4, 5, 6, 7, 8]) {
        expect(
          find.descendant(of: posters, matching: find.text('$number')),
          findsOneWidget,
          reason: '$number',
        );
      }
      expect(_title(5), findsOneWidget);
    });

    testWidgets('fit a portrait frame two by three', (tester) async {
      _view(tester);
      await _open(tester, _held());

      final size = tester.getSize(find.byType(ArtworkPoster).first);
      expect(size.width * 3, closeTo(size.height * 2, 0.5));
      final tile = tester.getRect(_tile(5).first);
      final poster = tester.getRect(
        find
            .descendant(
              of: _tile(5).first,
              matching: find.byType(ArtworkPoster),
            )
            .first,
      );
      expect(tile.contains(poster.topLeft), isTrue);
      expect(tile.contains(poster.bottomRight), isTrue);
    });
  });

  group('for TalkBack', () {
    testWidgets('a cover is one stop saying its place, title and state', (
      tester,
    ) async {
      _view(tester);
      final semantics = tester.ensureSemantics();
      await _open(tester, _held());

      expect(
        find.bySemanticsLabel(RegExp(r'^Book 0\.5, Title 3, Downloaded$')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Book 0\.6, Title 5, Missing$')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Book 2, Title 2, Unmonitored$')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Book 1, Title 1, .*, This book$')),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp(r'^Book 2, Title 2'))),
        isSemantics(isButton: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp(r'^Book 1, Title 1'))),
        isNot(isSemantics(isButton: true)),
      );
      semantics.dispose();
    });

    testWidgets('a book the phone has not saved says its state is not read', (
      tester,
    ) async {
      _view(tester);
      final semantics = tester.ensureSemantics();
      final server = _held();
      server.series.single['links'] = _links([1, 90]);
      await _open(tester, server);

      expect(
        find.bySemanticsLabel(RegExp(r'^Book 2, State not read$')),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(
          find.bySemanticsLabel(RegExp(r'^Book 2, State not read$')),
        ),
        isSemantics(isButton: true, hasTapAction: true),
      );
      semantics.dispose();
    });
  });

  for (final (label, trueBlack, dark) in [
    ('light', false, false),
    ('dark', false, true),
    ('true black', true, true),
  ]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      group('at ${(scale * 100).round()}% text on 320 dp in $label', () {
        for (final title in [
          'Short',
          'A Very Long Book Title That Keeps Going On And On',
        ]) {
          testWidgets('with the title $title', (tester) async {
            _view(tester, narrowWidth, 640);
            final semantics = tester.ensureSemantics();
            final server = _held();
            byId(server.books, 1)['title'] = title;
            byId(server.books, 5)['title'] = title;
            await _open(
              tester,
              server,
              textScale: scale,
              trueBlack: trueBlack,
              dark: dark,
            );
            await _toStrip(tester);

            expect(tester.takeException(), isNull);
            await expectAccessibleThroughout(
              tester,
              scrollable: _vertical,
              bothThemes: false,
              pages: 120,
            );
            semantics.dispose();
          });
        }

        testWidgets('with nothing saved', (tester) async {
          _view(tester, narrowWidth, 640);
          final semantics = tester.ensureSemantics();
          final server = _held();
          byId(server.books, 1)['title'] =
              'A Very Long Book Title That Keeps Going On And On';
          await _open(
            tester,
            server,
            textScale: scale,
            trueBlack: trueBlack,
            dark: dark,
            cached: false,
          );
          await _toStrip(tester);

          expect(find.text('Book 3 of 8'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(
            tester,
            scrollable: _vertical,
            bothThemes: false,
            pages: 120,
          );
          semantics.dispose();
        });

        testWidgets('with saved books over a day old and a book not saved', (
          tester,
        ) async {
          _view(tester, narrowWidth, 640);
          final semantics = tester.ensureSemantics();
          final server = _held();
          byId(server.books, 1)['title'] =
              'A Very Long Book Title That Keeps Going On And On';
          server.series.single['links'] = _links([..._order, 90]);
          await _open(
            tester,
            server,
            textScale: scale,
            trueBlack: trueBlack,
            dark: dark,
            age: const Duration(hours: 25),
          );
          await _toStrip(tester);

          expect(find.textContaining('more than a day old'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(
            tester,
            scrollable: _vertical,
            bothThemes: false,
            pages: 120,
          );
          semantics.dispose();
        });
      });
    }
  }

  for (var step = 0; step <= 8; step++) {
    final scale = 1 + step * 0.25;
    testWidgets('fits 320 dp at $scale times the text size', (tester) async {
      _view(tester, narrowWidth, 640);
      final server = _held();
      byId(server.books, 5)['title'] =
          'A Very Long Book Title That Keeps Going On And On';
      await _open(tester, server, textScale: scale);
      await _toStrip(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Book 3 of 8'), findsOneWidget);
      await tester.ensureVisible(find.byType(ListView));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(_title(1), 100, scrollable: _horizontal);
      await tester.pumpAndSettle();
      final tile = tester.getRect(_tile(1).first);
      for (final element
          in find
              .descendant(of: _tile(1).first, matching: find.byType(Text))
              .evaluate()) {
        final box = element.renderObject! as RenderBox;
        final rect = box.localToGlobal(Offset.zero) & box.size;
        expect(rect.bottom, lessThanOrEqualTo(tile.bottom + 0.5));
        expect(rect.right, lessThanOrEqualTo(tile.right + 0.5));
      }
    });
  }

  testWidgets('is truly dark in true black', (tester) async {
    _view(tester, 400);
    await _open(tester, _held(), trueBlack: true);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
    final background =
        scaffold.backgroundColor ??
        Theme.of(tester.element(find.text('Radch Cycle')))
            .scaffoldBackgroundColor;
    expect(background.computeLuminance(), lessThan(0.01));
  });
}
