import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readarr/src/screens/book_detail.dart';
import 'package:readarr/src/screens/more_by_author.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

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

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

class _Server extends FakeReadarr {
  Completer<void>? holdSeries;

  Completer<void>? holdList;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (request.method == HttpMethod.get && request.path == 'api/v1/book') {
      await holdList?.future;
    }
    if (request.method == HttpMethod.get && request.path == 'api/v1/series') {
      await holdSeries?.future;
    }
    return super.send(request);
  }
}

const _rail = ValueKey('more-by-author');

Finder _card(int id) => find.byKey(ValueKey(('more-by-book', id)));

Finder get _seeAll => find.descendant(
  of: find.byKey(_rail),
  matching: find.widgetWithText(TextButton, 'See all'),
);

void _screen(WidgetTester tester, double width, [double height = 4000]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Map<String, Object?> _addBook(
  FakeReadarr server,
  int id,
  String title,
  String? released,
) {
  final copy =
      jsonDecode(jsonEncode(byId(server.books, 1))) as Map<String, Object?>;
  copy
    ..['id'] = id
    ..['title'] = title
    ..['foreignBookId'] = 'f$id'
    ..['releaseDate'] = released;
  server.books.add(copy);
  return copy;
}

int _listReads(FakeReadarr server) => server.requests
    .where(
      (request) =>
          request.method == HttpMethod.get &&
          request.path == 'api/v1/book' &&
          request.query.containsKey('authorId'),
    )
    .length;

void main() {
  late _Server server;
  late Screens screens;

  setUp(() {
    server = _Server();
    byId(server.authors, 1)['authorName'] = 'The Author';
    for (final book in server.books) {
      book['title'] = 'Book ${book['id']}';
    }
    screens = Screens(server: server);
  });

  Future<void> open(
    WidgetTester tester, {
    int id = 19,
    double textScale = 1,
    bool toRail = true,
  }) async {
    await screens.open(
      tester,
      screens.harness.library.detailRoute(bookRef(id)),
      textScale: textScale,
    );
    if (toRail) await scrollTo(tester, find.byKey(_rail));
  }

  void held() {
    server
      ..holdPage()
      ..series.single['title'] = 'Radch Cycle';
    for (final book in server.books) {
      book['title'] = 'Book ${book['id']}';
    }
    byId(server.authors, 1)['authorName'] = 'The Author';
  }

  group('the rail', () {
    testWidgets('lists the other books of the author, newest first, and '
        'never the book of the page', (tester) async {
      _screen(tester, 400);
      await open(tester);

      expect(find.text('More by The Author'), findsOneWidget);
      expect(_card(19), findsNothing);
      expect(tester.widget<PosterRail>(find.byKey(_rail)).itemCount, 8);
      final order = [9, 11, 21];
      for (final (index, id) in order.indexed) {
        if (index == 0) continue;
        expect(
          tester.getTopLeft(_card(order[index - 1])).dx,
          lessThan(tester.getTopLeft(_card(id)).dx),
        );
      }
      expect(find.text('1920'), findsOneWidget);
      expect(find.text('1919'), findsOneWidget);
    });

    testWidgets('the helper drops the current book and the books of the '
        'series, orders newest first with the undated last and stops at the '
        'cap', (tester) async {
      Book make(int id, DateTime? released) => Book(
        ref: bookRef(id),
        title: 'Book $id',
        sortTitle: 'book $id',
        monitored: true,
        state: ItemState.missing,
        releaseDate: released,
      );
      final books = [
        make(1, DateTime.utc(2000)),
        make(2, null),
        make(3, DateTime.utc(1990)),
        make(4, DateTime.utc(2020)),
        make(5, DateTime.utc(2010)),
      ];

      expect(
        [for (final book in moreByAuthor(books, bookRef(1))) book.ref.remoteId],
        [4, 5, 3, 2],
      );
      expect(
        [
          for (final book in moreByAuthor(books, bookRef(1), inSeries: {4, 3}))
            book.ref.remoteId,
        ],
        [5, 2],
      );
      final many = [
        for (var id = 1; id <= moreByLimit + 8; id++)
          make(id, DateTime.utc(1980 + id)),
      ];
      final shown = moreByAuthor(many, bookRef(1));
      expect(shown, hasLength(moreByLimit));
      expect(shown.first.ref.remoteId, moreByLimit + 8);
    });

    testWidgets('keeps both other books that share a title, and drops only '
        'the one of the page by its reference', (tester) async {
      _screen(tester, 400);
      _addBook(server, 200, 'Book 11', '2001-01-01');
      _addBook(server, 201, 'Book 19', '2002-01-01');
      await open(tester);

      expect(_card(19), findsNothing);
      for (final (id, title) in [
        (11, 'Book 11'),
        (200, 'Book 11'),
        (201, 'Book 19'),
      ]) {
        expect(
          find.descendant(of: _card(id), matching: find.text(title)),
          findsWidgets,
          reason: 'book $id',
        );
      }
      expect(tester.widget<PosterRail>(find.byKey(_rail)).itemCount, 10);
    });

    testWidgets('puts books of the same day in the order of their sort '
        'titles', (tester) async {
      Book make(int id, String title, String sort) => Book(
        ref: bookRef(id),
        title: title,
        sortTitle: sort,
        monitored: true,
        state: ItemState.missing,
        releaseDate: DateTime.utc(2001),
      );
      final books = [
        make(1, 'Current', 'current'),
        make(2, 'Zed', 'a first'),
        make(3, 'Alpha', 'b second'),
        make(4, 'Middle', 'a first 2'),
      ];

      expect(
        [for (final book in moreByAuthor(books, bookRef(1))) book.title],
        ['Zed', 'Middle', 'Alpha'],
      );
    });

    testWidgets('says the cap is twelve', (tester) async {
      expect(moreByLimit, 12);
      Book make(int id) => Book(
        ref: bookRef(id),
        title: 'Book $id',
        sortTitle: 'book $id',
        monitored: true,
        state: ItemState.missing,
        releaseDate: DateTime.utc(1980 + id),
      );
      final shown = moreByAuthor([
        for (var id = 1; id <= 30; id++) make(id),
      ], bookRef(1));
      expect(shown, hasLength(12));
    });

    testWidgets('is hidden on saved books while they are read again, and '
        'appears once they are', (tester) async {
      _screen(tester, 400);
      await screens.open(
        tester,
        screens.harness.library.detailRoute(authorRef(1)),
      );
      await screens.back(tester);
      server.holdList = Completer<void>();

      await screens.open(
        tester,
        screens.harness.library.detailRoute(bookRef(19)),
        settle: false,
      );
      for (var step = 0; step < 4; step++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pump(const Duration(seconds: 1));
      }

      expect(find.byKey(_rail), findsNothing);
      expect(find.textContaining('More by'), findsNothing);

      server.holdList!.complete();
      await tester.pumpAndSettle();
      await scrollTo(tester, find.byKey(_rail));
      expect(find.byKey(_rail), findsOneWidget);
    });

    testWidgets('stops at the cap of the newest books', (tester) async {
      _screen(tester, 400);
      for (var id = 100; id < 100 + moreByLimit + 6; id++) {
        _addBook(server, id, 'Book $id', '${1990 + id - 100 + 40}-01-01');
      }
      await open(tester);

      expect(
        tester.widget<PosterRail>(find.byKey(_rail)).itemCount,
        moreByLimit,
      );
      expect(_card(100 + moreByLimit + 5), findsOneWidget);
      await tester.drag(
        find.descendant(
          of: find.byKey(_rail),
          matching: find.byType(Scrollable),
        ),
        const Offset(-20000, 0),
      );
      await tester.pumpAndSettle();
      expect(_card(100 + 6), findsOneWidget);
      expect(_card(100 + 5), findsNothing);
      expect(_card(100), findsNothing);
      expect(_card(9), findsNothing);
    });

    testWidgets('puts a book without a date after the dated ones', (
      tester,
    ) async {
      _screen(tester, 400);
      byId(server.books, 9)['releaseDate'] = null;
      await open(tester);

      expect(_card(9), findsNothing);
      expect(_card(11), findsOneWidget);
      await tester.drag(
        find.descendant(
          of: find.byKey(_rail),
          matching: find.byType(Scrollable),
        ),
        const Offset(-20000, 0),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(_card(18)).dx,
        lessThan(tester.getTopLeft(_card(9)).dx),
      );
    });

    testWidgets('does not repeat the books already shown in the series, and '
        'comes after the series strip', (tester) async {
      _screen(tester, 400);
      held();
      await screens.open(
        tester,
        screens.harness.library.detailRoute(bookRef(1)),
      );
      await scrollTo(tester, find.byKey(_rail));

      expect(find.text('Radch Cycle'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Radch Cycle')).dy,
        lessThan(tester.getTopLeft(find.text('More by The Author')).dy),
      );
      expect(tester.widget<PosterRail>(find.byKey(_rail)).itemCount, 6);
      for (final id in [3, 5, 1, 2, 4, 6, 8, 11]) {
        expect(_card(id), findsNothing, reason: 'book $id');
      }
      expect(_card(12), findsOneWidget);
      await tester.drag(
        find.descendant(
          of: find.byKey(_rail),
          matching: find.byType(Scrollable),
        ),
        const Offset(-20000, 0),
      );
      await tester.pumpAndSettle();
      expect(_card(7), findsOneWidget);
      for (final id in [3, 5, 1, 2, 4, 6, 8, 11]) {
        expect(_card(id), findsNothing, reason: 'book $id');
      }
    });

    testWidgets('does not wait for the series of a book that has no series', (
      tester,
    ) async {
      _screen(tester, 400);
      byId(server.books, 19)['seriesTitle'] = null;
      server.holdSeries = Completer<void>();
      await screens.open(
        tester,
        screens.harness.library.detailRoute(bookRef(19)),
        settle: false,
      );
      for (var step = 0; step < 4; step++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(seconds: 1));
      }

      expect(find.byKey(_rail), findsOneWidget);
      expect(tester.widget<PosterRail>(find.byKey(_rail)).itemCount, 8);
      server.holdSeries!.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('waits for the series of a named series before it shows', (
      tester,
    ) async {
      _screen(tester, 400);
      held();
      server.holdSeries = Completer<void>();
      await screens.open(
        tester,
        screens.harness.library.detailRoute(bookRef(1)),
        settle: false,
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(find.byKey(_rail), findsNothing);

      server.holdSeries!.complete();
      await tester.pumpAndSettle();
      await scrollTo(tester, find.byKey(_rail));
      expect(tester.widget<PosterRail>(find.byKey(_rail)).itemCount, 6);
    });

    testWidgets('is hidden when the author has no other book', (tester) async {
      _screen(tester, 400);
      server.books.removeWhere(
        (book) => book['authorId'] == 2 && book['id'] != 54,
      );
      await open(tester, id: 54, toRail: false);

      expect(find.byKey(_rail), findsNothing);
      expect(find.byType(PosterRail), findsNothing);
      expect(find.textContaining('More by'), findsNothing);
      expect(find.text('See all'), findsNothing);
    });

    testWidgets('is hidden when every other book is in the series', (
      tester,
    ) async {
      _screen(tester, 400);
      held();
      server.books.removeWhere(
        (book) => ![3, 5, 1, 2, 4, 6, 8, 11].contains(book['id']),
      );
      await screens.open(
        tester,
        screens.harness.library.detailRoute(bookRef(1)),
      );

      expect(find.text('Radch Cycle'), findsOneWidget);
      expect(find.byKey(_rail), findsNothing);
    });

    testWidgets('is hidden while the books are being read, and appears once '
        'they are', (tester) async {
      _screen(tester, 400);
      server.holdList = Completer<void>();
      await screens.open(
        tester,
        screens.harness.library.detailRoute(bookRef(19)),
        settle: false,
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(find.byKey(_rail), findsNothing);
      expect(find.textContaining('More by'), findsNothing);

      server.holdList!.complete();
      await tester.pumpAndSettle();
      await scrollTo(tester, find.byKey(_rail));
      expect(find.byKey(_rail), findsOneWidget);
    });

    testWidgets('is hidden, with no error, when the books cannot be read', (
      tester,
    ) async {
      _screen(tester, 400);
      server.overrides['book'] = FakeReadarr.body('{}', status: 500);
      await open(tester, toRail: false);

      expect(find.byKey(_rail), findsNothing);
      expect(find.textContaining('More by'), findsNothing);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('is hidden on saved books that could not be read again, and '
        'the page says so once', (tester) async {
      _screen(tester, 400);
      await open(tester);
      expect(find.byKey(_rail), findsOneWidget);
      await screens.back(tester);
      server.goOffline();

      await screens.open(
        tester,
        screens.harness.library.detailRoute(bookRef(19)),
      );

      expect(find.textContaining('Read at'), findsOneWidget);
      expect(find.byKey(_rail), findsNothing);
      expect(find.text('Book 9'), findsNothing);
      server.always = null;
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      await scrollTo(tester, find.byKey(_rail));
      expect(find.byKey(_rail), findsOneWidget);
      expect(find.textContaining('Read at'), findsNothing);
    });

    testWidgets('reads nothing more when the author page is already open', (
      tester,
    ) async {
      _screen(tester, 400);
      await screens.open(
        tester,
        screens.harness.library.detailRoute(authorRef(1)),
      );
      final before = _listReads(server);
      expect(before, 1);

      await screens.open(
        tester,
        screens.harness.library.detailRoute(bookRef(19)),
      );
      await scrollTo(tester, find.byKey(_rail));

      expect(find.byKey(_rail), findsOneWidget);
      expect(_listReads(server), before);
    });

    testWidgets('reads the books of the author once when it is the first '
        'page', (tester) async {
      _screen(tester, 400);
      await open(tester);

      expect(_listReads(server), 1);
      expect(server.writes, isEmpty);
    });
  });

  group('opening', () {
    testWidgets('a cover opens the page of that book', (tester) async {
      _screen(tester, 400);
      await open(tester);

      await tester.tap(_card(9));
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Book 9')),
        findsOneWidget,
      );
      expect(tester.widget<BookScreen>(find.byType(BookScreen).last).bookId, 9);
    });

    testWidgets('a cover is at least 48 dp in both directions and opens from '
        'one dp inside each corner', (tester) async {
      _screen(tester, 400);
      await open(tester);

      final rect = tester.getRect(_card(9));
      expect(rect.width, greaterThanOrEqualTo(48));
      expect(rect.height, greaterThanOrEqualTo(48));
      for (final point in [
        rect.topLeft + const Offset(1, 1),
        rect.bottomRight - const Offset(1, 1),
      ]) {
        await tester.tapAt(point);
        await tester.pumpAndSettle();
        expect(
          tester.widget<BookScreen>(find.byType(BookScreen).last).bookId,
          9,
          reason: 'tap at $point',
        );
        await screens.back(tester);
        await scrollTo(tester, find.byKey(_rail));
      }
    });

    testWidgets('See all opens the page of the author', (tester) async {
      _screen(tester, 400);
      await open(tester);

      await tester.tap(_seeAll);
      await tester.pumpAndSettle();

      expect(find.byKey(_rail), findsNothing);
      expect(find.text('Books'), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('The Author'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('See all is at least 48 dp in both directions', (tester) async {
      _screen(tester, 400);
      await open(tester);

      final size = tester.getSize(_seeAll);
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
      final rect = tester.getRect(_seeAll);
      await tester.tapAt(Offset(rect.center.dx, rect.top + 1));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('The Author'),
        ),
        findsOneWidget,
      );
    });
  });

  group('the states', () {
    testWidgets('are said in words, with an icon and a colour of their own', (
      tester,
    ) async {
      _screen(tester, 400);
      byId(server.books, 21)['monitored'] = false;
      await open(tester);

      final ui = UiLocalizations.of(tester.element(_card(9)));
      final seen = <ItemState>{};
      final colours = <Color>{};
      for (final id in [9, 21, 10]) {
        final book = await ok(screens.harness.library.item(bookRef(id)));
        seen.add(book.state);
        final accent = ItemStateColors.dark.of(book.state).accent;
        colours.add(accent);
        expect(
          find.descendant(
            of: _card(id),
            matching: find.text(book.state.stateLabel(ui)),
          ),
          findsOneWidget,
          reason: 'book $id',
        );
        final icon = tester.widget<Icon>(
          find.descendant(
            of: _card(id),
            matching: find.byIcon(book.state.stateIcon),
          ),
        );
        expect(icon.color, accent, reason: 'book $id');
        final chip = tester.widget<PosterCard>(_card(id)).chip!;
        expect(chip.label, book.state.stateLabel(ui));
        expect(chip.icon, book.state.stateIcon);
        expect(chip.color, accent);
      }
      expect(seen, {
        ItemState.missing,
        ItemState.unmonitored,
        ItemState.downloaded,
      });
      expect(colours, hasLength(3));
    });
  });

  group('the chip in the light theme', () {
    testWidgets('keeps the colours made for its dark scrim and reads on it', (
      tester,
    ) async {
      _screen(tester, 400);
      byId(server.books, 21)['monitored'] = false;
      await open(tester);

      expect(Theme.of(tester.element(_card(9))).brightness, Brightness.light);
      double contrast(Color a, Color b) {
        final high = a.computeLuminance() > b.computeLuminance() ? a : b;
        final low = identical(high, a) ? b : a;
        return (high.computeLuminance() + 0.05) /
            (low.computeLuminance() + 0.05);
      }

      for (final id in [9, 21, 10]) {
        final book = await ok(screens.harness.library.item(bookRef(id)));
        final icon = tester.widget<Icon>(
          find.descendant(
            of: _card(id),
            matching: find.byIcon(book.state.stateIcon),
          ),
        );
        expect(icon.color, ItemStateColors.dark.of(book.state).accent);
        expect(
          contrast(icon.color!, CinemaColors.dark.scrim),
          greaterThanOrEqualTo(3),
          reason: 'book $id',
        );
      }
    });
  });

  group('the artwork', () {
    testWidgets('is the cover of each book', (tester) async {
      _screen(tester, 400);
      final pictures = _Pictures(allowed: true);
      screens = Screens(server: server, artwork: pictures);
      await open(tester);

      for (final id in [9, 11]) {
        final images = tester
            .widgetList<Image>(
              find.descendant(of: _card(id), matching: find.byType(Image)),
            )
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
          );
        }
      }
    });

    testWidgets('is a typographic tile with no picture asked for or fetched '
        'when artwork is off', (tester) async {
      _screen(tester, 400);
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final pictures = _Pictures(allowed: false);
      screens = Screens(server: server, artwork: pictures);
      await open(tester);

      final rail = find.byKey(_rail);
      expect(rail, findsOneWidget);
      expect(
        find.descendant(of: rail, matching: find.byType(Image)),
        findsNothing,
      );
      expect(
        find.descendant(of: rail, matching: find.byType(FadeInImage)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: rail,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).image != null,
          ),
        ),
        findsNothing,
      );
      expect(pictures.given, isEmpty);
      expect(counter.clients, 0);
      expect(
        find.descendant(of: _card(9), matching: find.text('Book 9')),
        findsWidgets,
      );
    });
  });

  group('the screen reader', () {
    testWidgets('hears the heading, the count and each cover in order', (
      tester,
    ) async {
      _screen(tester, 400);
      final handle = tester.ensureSemantics();
      await open(tester);

      expect(
        tester
            .getSemantics(find.text('More by The Author'))
            .flagsCollection
            .isHeader,
        isTrue,
      );
      expect(
        find.bySemanticsLabel('More by The Author, 8 titles'),
        findsOneWidget,
      );
      final first = find.bySemanticsLabel(
        RegExp(r'^Book 9, Missing, 1920, 1 of 8$'),
      );
      final second = find.bySemanticsLabel(
        RegExp(r'^Book 11, Missing, 1919, 2 of 8$'),
      );
      expect(first, findsOneWidget);
      expect(second, findsOneWidget);
      expect(tester.getSemantics(first).flagsCollection.isButton, isTrue);
      expect(
        tester.getTopLeft(first).dx,
        lessThan(tester.getTopLeft(second).dx),
      );
      expect(
        find.bySemanticsLabel('See all More by The Author'),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('the page edges', () {
    for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
      for (final rtl in [false, true]) {
        testWidgets('start at the page margin at ${width.round()} dp '
            '${rtl ? 'right to left' : 'left to right'}', (tester) async {
          _screen(tester, width);
          screens.textDirection = rtl ? TextDirection.rtl : TextDirection.ltr;
          await open(tester);

          final margin = pageMargin(tester.element(find.byKey(_rail)));
          final heading = find.text('More by The Author');
          final first = _card(9);
          if (rtl) {
            expect(width - tester.getTopRight(heading).dx, margin);
            expect(width - tester.getTopRight(first).dx, margin);
          } else {
            expect(tester.getTopLeft(heading).dx, margin);
            expect(tester.getTopLeft(first).dx, margin);
          }
          expect(
            margin,
            width < 600 ? 16 : (width > 840 ? (width - 840) / 2 : 24),
          );
        });
      }
    }
  });

  group('large text at 320 dp', () {
    for (final (theme, dark, trueBlack) in [
      ('light', false, false),
      ('dark', true, false),
      ('true black', true, true),
    ]) {
      for (final scale in [1.0, 1.3, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('keeps every word and line in its box at '
            '${(scale * 100).round()}% in $theme', (tester) async {
          _screen(tester, narrowWidth, 900);
          useTextScale(tester, scale);
          if (dark) {
            screens.darkTheme = ArrTheme.dark(trueBlack: trueBlack);
            tester.platformDispatcher.platformBrightnessTestValue =
                Brightness.dark;
            addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue,
            );
          }
          await open(tester, textScale: scale);

          expect(tester.takeException(), isNull);
          for (final words in ['More by The Author', 'Book 9']) {
            final painted = tester.renderObjectList<RenderParagraph>(
              find.descendant(
                of: find.byKey(_rail),
                matching: find.text(words),
              ),
            );
            expect(
              painted.map((paragraph) => paragraph.textScaler.scale(100)),
              contains(closeTo(100 * scale, 0.001)),
              reason: '"$words" paints at $scale',
            );
          }
          final texts = find.descendant(
            of: find.byKey(_rail),
            matching: find.byType(Text),
          );
          expect(texts, findsWidgets);
          expectTextFits(texts);
          for (final element in texts.evaluate()) {
            final paragraph = element.renderObject! as RenderParagraph;
            expect(
              paragraph.didExceedMaxLines,
              isFalse,
              reason: '"${paragraph.text.toPlainText()}" at $scale',
            );
          }
          expect(tester.getSize(_seeAll).height, greaterThanOrEqualTo(48));
          final rail = tester.getRect(find.byKey(_rail));
          final card = tester.getRect(_card(9));
          expect(card.bottom, lessThanOrEqualTo(rail.bottom + 0.5));
        });
      }
    }
  });
}

void expectTextFits(Finder text) {
  expect(text, findsWidgets);
  for (final element in text.evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    final plain = paragraph.text.toPlainText();
    var widest = 0.0;
    for (final word in RegExp(r'\S+').allMatches(plain)) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      );
      for (final box in boxes) {
        if (box.right > widest) widest = box.right;
      }
    }
    expect(
      widest,
      lessThanOrEqualTo(paragraph.size.width + 0.5),
      reason:
          'a line of "${paragraph.text.toPlainText()}" is wider than its box',
    );
  }
}
