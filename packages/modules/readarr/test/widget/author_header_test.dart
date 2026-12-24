import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readarr/src/screens/author_header.dart';
import 'package:readarr/src/screens/book_row.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _title = 'Held Author';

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
  byId(server.authors, 1)['authorName'] = _title;
  for (final book in server.books) {
    book['title'] = 'Title ${book['id']}';
  }
  return server;
}

Map<String, Object?> _statistics(FakeReadarr server) =>
    byId(server.authors, 1)['statistics']! as Map<String, Object?>;

Author _author(ItemState state, {List<MediaImage> images = const []}) => Author(
  ref: authorRef(1),
  title: _title,
  sortTitle: 'held',
  monitored: true,
  state: state,
  images: images,
);

void _screen(WidgetTester tester, double width, [double height = 640]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder get _search =>
    find.widgetWithText(FilledButton, 'Search for missing books');

double _top(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder.first).dy;

double _bottom(WidgetTester tester, Finder finder) =>
    tester.getBottomLeft(finder.first).dy;

void main() {
  group('what the page offers first', () {
    test(
      'a missing, partial, unmonitored or troubled author offers a search',
      () {
        for (final state in [
          ItemState.missing,
          ItemState.partial,
          ItemState.unmonitored,
          ItemState.needsAttention,
        ]) {
          expect(
            authorPrimaryOf(_author(state), canSearch: true),
            AuthorPrimary.search,
            reason: '$state',
          );
          expect(
            authorPrimaryOf(_author(state), canSearch: false),
            isNull,
            reason: '$state',
          );
        }
      },
    );

    test('downloading, complete and unreleased are words, not a search', () {
      expect(
        authorPrimaryOf(_author(ItemState.downloading), canSearch: true),
        AuthorPrimary.downloading,
      );
      expect(
        authorPrimaryOf(_author(ItemState.downloaded), canSearch: true),
        AuthorPrimary.haveAll,
      );
      expect(
        authorPrimaryOf(_author(ItemState.unreleased), canSearch: true),
        AuthorPrimary.unreleased,
      );
    });

    test('the downloading count is only given for books that were read', () {
      Book book(int id, ItemState state, [String? series]) => Book(
        ref: bookRef(id),
        title: 'Book $id',
        sortTitle: 'book $id',
        monitored: true,
        state: state,
        seriesTitle: series,
      );
      expect(downloadingBooks(null), isNull);
      expect(downloadingBooks([book(1, ItemState.missing)]), isNull);
      expect(
        downloadingBooks([
          book(1, ItemState.downloading),
          book(2, ItemState.missing),
          book(3, ItemState.downloading),
        ]),
        2,
      );
      expect(
        seriesCountOf([
          book(1, ItemState.missing, 'A'),
          book(2, ItemState.missing, 'A'),
          book(3, ItemState.missing, 'B'),
          book(4, ItemState.missing),
          book(5, ItemState.missing, ''),
        ]),
        2,
      );
    });
  });

  group('the author page', () {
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
    }) => screens.open(
      tester,
      screens.harness.library.detailRoute(authorRef(1)),
      textScale: scale,
      settle: settle,
    );

    testWidgets('at 320 dp the first screen has the name, the facts, the '
        'action and the top of the books', (tester) async {
      _screen(tester, 320);
      await open(tester);

      expect(find.text(_title), findsWidgets);
      expect(find.textContaining('11 books'), findsOneWidget);
      expect(_search, findsOneWidget);
      expect(find.text('Books'), findsOneWidget);
      expect(_top(tester, find.text('Books')), lessThan(640));
      expect(
        _top(tester, find.text('Books')),
        greaterThan(_bottom(tester, _search)),
      );
      expect(find.text('Needs attention'), findsOneWidget);
      expect(find.text('Details'), findsNothing);
      expect(find.text('Interactive search'), findsNothing);
    });

    testWidgets('the actions, steps and facts that moved are still reached '
        'after the books', (tester) async {
      _screen(tester, 320);
      await open(tester);

      await scrollTo(tester, find.text('Interactive search'));
      expect(find.text('Interactive search'), findsOneWidget);
      expect(find.byType(SwitchListTile), findsOneWidget);
      await scrollTo(tester, find.text('Details'));
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Search automatically'), findsNothing);
    });

    testWidgets('the action starts the author search and says it was '
        'accepted', (tester) async {
      _screen(tester, 320);
      server.command = record(commandFixtures['AuthorSearch']!);
      await open(tester);

      await tester.tap(_search);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(sentBody(server.writes.single), {
        'name': 'AuthorSearch',
        'authorId': 1,
      });
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('the action cannot be pressed on data that is old', (
      tester,
    ) async {
      _screen(tester, 320);
      await open(tester);
      server.goOffline();
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 300));
      await tester.pump();
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(find.byType(QuietStaleNotice), findsOneWidget);
      expect(tester.widget<FilledButton>(_search).onPressed, isNull);
    });

    testWidgets('an author with every book says so in green words, not a '
        'button', (tester) async {
      _screen(tester, 320);
      _statistics(server)['availableBookCount'] = 11;
      _statistics(server)['bookFileCount'] = 11;
      server.queue.clear();
      await open(tester);

      expect(find.text('You have all 11 books'), findsOneWidget);
      expect(_search, findsNothing);
      expect(find.byIcon(ItemState.downloaded.stateIcon), findsWidgets);
    });

    testWidgets('an author being downloaded names how many books', (
      tester,
    ) async {
      _screen(tester, 320);
      server.queue.first.addAll({
        'authorId': 1,
        'bookId': 3,
        'status': 'downloading',
        'errorMessage': null,
      });
      await open(tester);

      expect(find.text('Downloading 1 book'), findsOneWidget);
      expect(_search, findsNothing);
    });

    testWidgets('while the books are not read it says Downloading and no '
        'count', (tester) async {
      _screen(tester, 320);
      server.queue.first.addAll({
        'authorId': 1,
        'bookId': 3,
        'status': 'downloading',
        'errorMessage': null,
      });
      final gate = Completer<void>();
      server
        ..holdPath = 'book'
        ..holdRead = gate;
      await open(tester, settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Downloading'), findsWidgets);
      expect(find.textContaining('Downloading 1'), findsNothing);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Downloading 1 book'), findsOneWidget);
    });

    testWidgets('a portrait with no fanart is the blurred backdrop and the '
        'portrait beside the facts', (tester) async {
      _screen(tester, 320);
      final pictures = _Pictures(allowed: true);
      screens = Screens(server: server, artwork: pictures);
      await open(tester);

      expect(find.byType(ImageFiltered), findsOneWidget);
      expect(find.byType(ArtworkPoster), findsWidgets);
      expect(pictures.given, isNotEmpty);
    });

    testWidgets('with artwork off it is a typographic header and no picture '
        'is asked for', (tester) async {
      _screen(tester, 320);
      final pictures = _Pictures(allowed: false);
      screens = Screens(server: server, artwork: pictures)
        ..artworkAllowed.value = false;
      await open(tester);

      expect(pictures.given, isEmpty);
      expect(find.byType(Image), findsNothing);
      expect(find.byType(ImageFiltered), findsNothing);
      expect(find.text(_title), findsWidgets);
      expect(_search, findsOneWidget);
    });

    testWidgets('only the covers near the screen are built', (tester) async {
      _screen(tester, 400, 800);
      screens = Screens(server: server, booksLayout: SavedLayout());
      final template = byId(server.books, 1);
      for (var id = 100; id < 400; id++) {
        server.books.add({...template, 'id': id, 'title': 'Book $id'});
      }
      await open(tester);

      final built = find.byType(BookRow, skipOffstage: false);
      expect(built.evaluate().length, lessThan(40));
      expect(built, findsWidgets);
    });

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('fits 320 dp at ${scale * 100}% text in $name', (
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
          screens = Screens(server: server)
            ..theme = theme
            ..darkTheme = theme;
          await open(tester, scale: scale);

          expect(tester.takeException(), isNull);
          expectTextFits(find.text(_title));
          expectTextFits(find.textContaining('11 books'));
          expectTextFits(find.text('Search for missing books'));
          expect(tester.getSize(_search).height, greaterThanOrEqualTo(48));
          expect(
            _bottom(tester, find.text(_title).last),
            lessThanOrEqualTo(_top(tester, _search)),
          );
          await expectAccessible(tester, bothThemes: false);
          await scrollTo(tester, find.text('Details'));
          expect(tester.takeException(), isNull);
          semantics.dispose();
        });
      }
    }
  });
}
