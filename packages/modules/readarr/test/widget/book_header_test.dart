import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readarr/src/screens/book_file_card.dart';
import 'package:readarr/src/screens/book_header.dart';
import 'package:readarr/src/screens/detail_parts.dart' show Artwork;
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _title = 'Held Book';

const _author = 'The Author';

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
    book['title'] = 'Title ${book['id']}';
  }
  byId(server.books, 1)['title'] = _title;
  byId(server.authors, 1)['authorName'] = _author;
  server.series.single['title'] = 'Radch Cycle';
  return server;
}

Map<String, Object?> _statistics(FakeReadarr server, int id) =>
    byId(server.books, id)['statistics']! as Map<String, Object?>;

void _missing(FakeReadarr server) {
  _statistics(server, 1)['bookFileCount'] = 0;
  server.bookFiles.removeWhere((file) => file['bookId'] == 1);
  server.queue.clear();
}

Book _book(ItemState state, {DateTime? releaseDate}) => Book(
  ref: bookRef(1),
  title: _title,
  sortTitle: 'held',
  monitored: true,
  state: state,
  releaseDate: releaseDate,
);

void _screen(WidgetTester tester, double width, [double height = 640]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

final _page = find
    .byWidgetPredicate(
      (widget) => widget is Scrollable && widget.axis == Axis.vertical,
    )
    .first;

Finder get _search => find.widgetWithText(FilledButton, 'Search for it');

Finder get _automatic =>
    find.widgetWithText(FilledButton, 'Search automatically');

double _top(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder.first).dy;

double _bottom(WidgetTester tester, Finder finder) =>
    tester.getBottomLeft(finder.first).dy;

MediaFile _file(String? quality) => MediaFile(
  id: 1,
  path: '/a.epub',
  size: 1,
  quality: quality == null ? null : Quality(id: 1, name: quality),
);

void main() {
  group('what the page offers first', () {
    test(
      'a missing, partial, unmonitored or troubled book offers a search',
      () {
        for (final state in [
          ItemState.missing,
          ItemState.partial,
          ItemState.unmonitored,
          ItemState.needsAttention,
        ]) {
          expect(
            bookPrimaryOf(_book(state), canSearch: true),
            BookPrimary.search,
            reason: '$state',
          );
          expect(
            bookPrimaryOf(_book(state), canSearch: false),
            isNull,
            reason: '$state',
          );
        }
      },
    );

    test(
      'downloading, on the shelf and unreleased are words, not a search',
      () {
        expect(
          bookPrimaryOf(_book(ItemState.downloading), canSearch: true),
          BookPrimary.downloading,
        );
        expect(
          bookPrimaryOf(_book(ItemState.downloaded), canSearch: true),
          BookPrimary.onShelf,
        );
        expect(
          bookPrimaryOf(_book(ItemState.unreleased), canSearch: true),
          BookPrimary.unreleased,
        );
      },
    );

    test('a format is named only when every file read shares one', () {
      ViewState<List<MediaFile>> data(List<MediaFile> files) => ViewData(files);
      expect(sharedFormat(data([_file('EPUB')])), 'EPUB');
      expect(sharedFormat(data([_file('EPUB'), _file('EPUB')])), 'EPUB');
      expect(sharedFormat(data([_file('EPUB'), _file('MOBI')])), isNull);
      expect(sharedFormat(data([_file('EPUB'), _file(null)])), 'EPUB');
      expect(sharedFormat(data([_file(null)])), isNull);
      expect(sharedFormat(data([_file('')])), isNull);
      expect(sharedFormat(data(const [])), isNull);
      expect(sharedFormat(const ViewLoading()), isNull);
      expect(
        sharedFormat(const ViewError(ServerError(statusCode: 500))),
        isNull,
      );
    });
  });

  group('the book page', () {
    late FakeReadarr server;
    late Screens screens;

    setUp(() {
      server = _held();
      screens = Screens(server: server);
    });

    Future<void> open(
      WidgetTester tester, {
      double scale = 1,
      bool settle = true,
    }) async {
      await ok(screens.harness.library.children(authorRef(1)));
      await screens.open(
        tester,
        screens.harness.library.detailRoute(bookRef(1)),
        textScale: scale,
        settle: settle,
      );
    }

    testWidgets('at 320 dp the first screen has the cover, the title, the '
        'author, the action and the start of the series', (tester) async {
      _screen(tester, 320);
      _missing(server);
      await open(tester);

      final cover = find.byType(BookCover);
      final art = tester.getSize(find.byType(Artwork));
      expect(art.height, closeTo(art.width * 1.5, 0.01));
      expect(art.width, closeTo(tester.getSize(cover).width * 0.5, 0.01));
      expect(_top(tester, cover), lessThan(640));
      expect(find.text(_title), findsWidgets);
      expect(find.text('2013 · 386 pages'), findsOneWidget);
      expect(find.widgetWithText(InkWell, _author), findsOneWidget);
      expect(
        _bottom(tester, find.widgetWithText(InkWell, _author)),
        lessThanOrEqualTo(640),
      );
      expect(_search, findsOneWidget);
      expect(_bottom(tester, _search), lessThanOrEqualTo(640));
      expect(find.text('Radch Cycle'), findsOneWidget);
      expect(_top(tester, find.text('Radch Cycle')), lessThan(640));
      expect(
        _top(tester, find.text('Radch Cycle')),
        greaterThan(_bottom(tester, _search)),
      );
      expect(find.byType(BookFileCard), findsNothing);
    });

    testWidgets('the cover is half the width and never over 200 dp, 2:3', (
      tester,
    ) async {
      _screen(tester, 1000, 1400);
      await open(tester);
      expect(tester.getSize(find.byType(Artwork)), const Size(200, 300));

      _screen(tester, 340, 1400);
      await tester.pumpAndSettle();
      final narrow = tester.getSize(find.byType(Artwork));
      expect(narrow.width, lessThan(200));
      expect(narrow.height, closeTo(narrow.width * 1.5, 0.01));
      expect(
        narrow.width,
        closeTo(tester.getSize(find.byType(BookCover)).width * 0.5, 0.01),
      );
    });

    testWidgets('the author is a button that opens the author', (tester) async {
      _screen(tester, 400, 1400);
      await open(tester);

      final link = find.widgetWithText(InkWell, _author);
      expect(link, findsOneWidget);
      expect(tester.getSize(link).height, greaterThanOrEqualTo(48));
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(
        server.requests.map((request) => request.path),
        contains('api/v1/author/1'),
      );
    });

    testWidgets('a missing book offers Search for it in red and sends the '
        'existing book search once', (tester) async {
      _screen(tester, 400, 1400);
      _missing(server);
      server.command = record(commandFixtures['BookSearch']!);
      await open(tester);

      expect(find.text('Missing'), findsWidgets);
      expect(find.byIcon(ItemState.missing.stateIcon), findsWidgets);
      expect(_search, findsOneWidget);

      await tester.tap(_search);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(server.writes, hasLength(1));
      expect(sentBody(server.writes.single), {
        'name': 'BookSearch',
        'bookIds': [1],
      });
    });

    testWidgets('a book on the shelf says so with its format and a check, '
        'not a button', (tester) async {
      _screen(tester, 400, 1400);
      server.queue.clear();
      await open(tester);

      expect(find.textContaining('On your shelf, '), findsOneWidget);
      expect(find.byIcon(ItemState.downloaded.stateIcon), findsWidgets);
      expect(_search, findsNothing);
      expect(
        find.ancestor(
          of: find.textContaining('On your shelf'),
          matching: find.byType(FilledButton),
        ),
        findsNothing,
      );
    });

    testWidgets('names no format when the files do not share one', (
      tester,
    ) async {
      _screen(tester, 400, 1400);
      server.queue.clear();
      final first = Map<String, Object?>.of(
        server.bookFiles.firstWhere((file) => file['bookId'] == 1),
      );
      first['id'] = 99999;
      first['quality'] = {
        'quality': {'id': 99, 'name': 'MOBI'},
      };
      server.bookFiles.add(first);
      await open(tester);

      expect(find.text('On your shelf'), findsOneWidget);
      expect(find.textContaining('On your shelf, '), findsNothing);
    });

    testWidgets('names no format while the files are loading or failed', (
      tester,
    ) async {
      _screen(tester, 400, 1400);
      server.queue.clear();
      final gate = Completer<void>();
      server
        ..holdPath = 'bookfile'
        ..holdRead = gate;
      await open(tester, settle: false);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('On your shelf'), findsOneWidget);
      expect(find.textContaining('On your shelf, '), findsNothing);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.textContaining('On your shelf, '), findsOneWidget);
    });

    testWidgets('a book being downloaded says Downloading, not a button', (
      tester,
    ) async {
      _screen(tester, 400, 1400);
      _missing(server);
      server.queue.addAll(pageRecords('activity_queue'));
      server.queue.first.addAll({
        'authorId': 1,
        'bookId': 1,
        'status': 'downloading',
        'errorMessage': null,
      });
      await open(tester);

      expect(find.text('Downloading'), findsWidgets);
      expect(find.byIcon(ItemState.downloading.stateIcon), findsWidgets);
      expect(_search, findsNothing);
    });

    testWidgets('an unreleased book comes out on the day, not a button', (
      tester,
    ) async {
      _screen(tester, 400, 1400);
      _missing(server);
      byId(server.books, 1)['releaseDate'] = '2999-03-05T00:00:00Z';
      await open(tester);

      expect(find.text('Out Mar 5'), findsOneWidget);
      expect(find.byIcon(ItemState.unreleased.stateIcon), findsWidgets);
      expect(_search, findsNothing);
    });

    testWidgets('keeps Search automatically, interactive search and the '
        'monitor switch below the series for every state', (tester) async {
      _screen(tester, 400, 3000);
      final prepare = <void Function(FakeReadarr)>[
        (server) => server.queue.clear(),
        _missing,
        (server) {
          _missing(server);
          byId(server.books, 1)['releaseDate'] = '2999-03-05T00:00:00Z';
        },
      ];
      for (final change in prepare) {
        server = _held();
        screens = Screens(server: server);
        change(server);
        server.command = record(commandFixtures['BookSearch']!);
        await open(tester);

        expect(_automatic, findsOneWidget);
        expect(tester.widget<FilledButton>(_automatic).onPressed, isNotNull);
        expect(find.text('Interactive search'), findsOneWidget);
        expect(find.byType(SwitchListTile), findsOneWidget);
        expect(
          _top(tester, _automatic),
          greaterThan(_bottom(tester, find.text('Radch Cycle'))),
        );
        await tester.tap(_automatic);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(sentBody(server.writes.single), {
          'name': 'BookSearch',
          'bookIds': [1],
        });
      }
    });

    testWidgets('the files, their delete and the editions are below the '
        'series and the actions, not above', (tester) async {
      _screen(tester, 320);
      server.queue.clear();
      await open(tester);

      expect(find.byType(BookFileCard), findsNothing);
      await scrollTo(tester, find.byType(BookFileCard));
      expect(find.byType(BookFileCard), findsWidgets);
      expect(find.byTooltip(RegExp(r'^Delete the file ')), findsWidgets);
    });

    testWidgets('the action and the automatic search are off while the page '
        'shows saved data', (tester) async {
      _screen(tester, 400, 3000);
      _missing(server);
      await open(tester);
      await screens.back(tester);
      server.goOffline();
      await screens.open(
        tester,
        screens.harness.library.detailRoute(bookRef(1)),
      );

      expect(find.textContaining('Saved data from'), findsOneWidget);
      expect(tester.widget<FilledButton>(_search).onPressed, isNull);
      expect(tester.widget<FilledButton>(_automatic).onPressed, isNull);
      expect(server.writes, isEmpty);
    });

    testWidgets('the overview is cut at four lines with More and opens in '
        'full', (tester) async {
      _screen(tester, 320, 1400);
      final text = List.filled(
        60,
        'a long sentence about this book',
      ).join('. ');
      byId(server.books, 1)['overview'] = text;
      await open(tester);

      expect(find.text('More'), findsOneWidget);
      final shown = tester.renderObject<RenderParagraph>(find.text(text));
      expect(shown.didExceedMaxLines, isTrue);
      await scrollTo(tester, find.text('More'));
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Less'), findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(find.text(text)).didExceedMaxLines,
        isFalse,
      );
    });

    testWidgets('the size on disk and the details are kept below', (
      tester,
    ) async {
      _screen(tester, 400, 3000);
      server.queue.clear();
      await open(tester);

      expect(find.text('On disk'), findsOneWidget);
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Pages'), findsOneWidget);
    });

    testWidgets('builds only the files near the screen', (tester) async {
      _screen(tester, 320);
      server.queue.clear();
      final template = server.bookFiles.firstWhere(
        (file) => file['bookId'] == 1,
      );
      for (var i = 0; i < 60; i++) {
        server.bookFiles.add({
          ...template,
          'id': 70000 + i,
          'path': '/redacted/more-${i.toString().padLeft(2, '0')}.epub',
        });
      }
      await open(tester);

      final built = find.byType(BookFileCard, skipOffstage: false);
      expect(built.evaluate().length, lessThan(20));
      expect(find.textContaining('more-59', skipOffstage: false), findsNothing);
    });

    testWidgets('the artwork is the cover with a faint blurred copy behind '
        'it', (tester) async {
      _screen(tester, 400, 1400);
      final pictures = _Pictures(allowed: true);
      screens = Screens(server: server, artwork: pictures);
      await open(tester);

      expect(pictures.given, isNotEmpty);
      expect(
        find.descendant(
          of: find.byType(BookCover),
          matching: find.byType(ImageFiltered),
        ),
        findsOneWidget,
      );
    });

    testWidgets('with artwork off the placeholder shows, no picture is given '
        'and no image is built', (tester) async {
      _screen(tester, 400, 1400);
      final pictures = _Pictures(allowed: false);
      screens = Screens(server: server, artwork: pictures)
        ..artworkAllowed.value = false;
      await open(tester);

      expect(pictures.given, isEmpty);
      expect(find.byType(Image), findsNothing);
      expect(find.byType(ImageFiltered), findsNothing);
      expect(
        find.descendant(
          of: find.byType(BookCover),
          matching: find.byIcon(Icons.menu_book_outlined),
        ),
        findsOneWidget,
      );
    });

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('fits 320 dp at ${(scale * 100).round()}% text in $name', (
          tester,
        ) async {
          _screen(tester, 320);
          useTextScale(tester, scale);
          final semantics = tester.ensureSemantics();
          if (name != 'light') {
            tester.platformDispatcher.platformBrightnessTestValue =
                Brightness.dark;
            addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue,
            );
          }
          _missing(server);
          screens = Screens(server: server)
            ..theme = theme
            ..darkTheme = theme;
          await open(tester, scale: scale);

          expect(tester.takeException(), isNull);
          expectTextFits(find.text(_title));
          expectTextFits(find.text('Search for it'));
          expect(tester.getSize(_search).height, greaterThanOrEqualTo(48));
          await expectAccessibleThroughout(
            tester,
            scrollable: _page,
            bothThemes: false,
            pages: 200,
          );
          expect(tester.takeException(), isNull);
          semantics.dispose();
        });
      }
    }
  });
}
