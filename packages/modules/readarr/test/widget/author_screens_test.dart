// The author and book screens (T121): what they show, over the module's own
// adapters and the recorded server.

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _author = 'The Author';

/// The file of book 8.
const filePath = '/redacted/40.epub';

/// A server whose author and books have names to tell them apart.
FakeReadarr named() {
  final server = FakeReadarr();
  byId(server.authors, 1)['authorName'] = _author;
  for (final (id, title, year) in [
    (8, 'Eighth', 1907),
    (9, 'Ninth', 1920),
    (10, 'Tenth', 1909),
  ]) {
    byId(server.books, id)
      ..['title'] = title
      ..['seriesTitle'] = 'The Series #$id'
      ..['releaseDate'] = '$year-01-01T08:00:00Z';
  }
  server.books.removeWhere((book) => !const {8, 9, 10}.contains(book['id']));
  final editions = server.editions[8]!;
  // The monitored one last, as the server may list it.
  server.editions[8] = [
    {...editions[1], 'title': 'Hardback'},
    {...editions[0], 'title': 'Digital', 'format': 'Kindle Edition'},
  ];
  return server;
}

ModuleRoute _route(Screens screens, ItemRef ref) =>
    screens.harness.library.detailRoute(ref);

void _tall(WidgetTester tester, [Size size = const Size(400, 4000)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  late FakeReadarr server;
  late Screens screens;

  setUp(() {
    server = named();
    screens = Screens(server: server);
  });

  test('authors and books have screens of their own', () {
    final library = screens.harness.library;

    expect(
      library.detailRoute(authorRef(1)).location,
      '/instances/$instanceId/readarr/authors/1',
    );
    expect(
      library.detailRoute(bookRef(8)).location,
      '/instances/$instanceId/readarr/books/8',
    );
    expect(
      () => library.detailRoute(
        const ItemRef(
          instanceId: instanceId,
          kind: MediaKind.album,
          remoteId: 1,
        ),
      ),
      throwsArgumentError,
    );
  });

  testWidgets('an author shows its facts, books latest first with their '
      'series, history and the download slot', (tester) async {
    _tall(tester);
    await screens.open(tester, _route(screens, authorRef(1)));

    expect(find.text(_author), findsNWidgets(2)); // App bar and header.
    expect(find.text('Monitored'), findsOneWidget);
    expect(screens.slots.map((slot) => (slot.name, slot.item)).toSet(), {
      (DetailSlotName.downloadProgress, authorRef(1)),
    });
    for (final name in ['Quality profile', 'Metadata profile', 'Tags']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('The Series #8'), findsOneWidget);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Books'), lessThan(top('Ninth')));
    expect(top('Ninth'), lessThan(top('Tenth')));
    expect(top('Tenth'), lessThan(top('Eighth')));

    await scrollTo(tester, find.text('Show all history'));
    await tester.tap(find.text('Show all history'));
    expect(screens.navigator.histories, [authorRef(1)]);
  });

  testWidgets('a book shows its series, files and editions, the monitored '
      'edition first, and opens from its author and back', (tester) async {
    _tall(tester);
    await screens.open(tester, _route(screens, authorRef(1)));
    screens.slots.clear();

    await tester.tap(find.text('Eighth'));
    await tester.pumpAndSettle();

    expect(find.text('The Series #8'), findsOneWidget);
    expect(find.text('Downloaded'), findsOneWidget);
    expect(find.text(filePath), findsOneWidget);
    expect(find.textContaining('EPUB'), findsOneWidget);
    expect(find.byTooltip('Delete the file 40.epub'), findsOneWidget);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Files'), lessThan(top(filePath)));
    expect(top('Editions'), lessThan(top('Digital')));
    expect(top('Digital'), lessThan(top('Hardback')));
    expect(find.text('Monitored edition'), findsOneWidget);
    expect(find.textContaining('Kindle Edition'), findsOneWidget);
    expect(find.textContaining('188 pages'), findsOneWidget);
    expect(find.text('ISBN 9780543895141'), findsOneWidget);
    // The author screen beneath builds its own again.
    expect(
      {
        for (final slot in screens.slots)
          if (slot.item.kind == MediaKind.book)
            (slot.name, slot.item, slot.parent),
      },
      {(DetailSlotName.downloadProgress, bookRef(8), authorRef(1))},
    );

    await tester.tap(find.widgetWithText(ListTile, _author));
    await tester.pumpAndSettle();
    expect(find.text('Books'), findsOneWidget);
  });

  testWidgets('a book without files or editions says so', (tester) async {
    _tall(tester);
    await screens.open(tester, _route(screens, bookRef(9)));

    expect(find.text('No files'), findsOneWidget);
    expect(find.text('No editions'), findsOneWidget);
  });

  testWidgets('what was saved stays, with its age, while offline, and nothing '
      'can be changed', (tester) async {
    _tall(tester);
    await screens.open(tester, _route(screens, bookRef(8)));
    await screens.back(tester);
    server.goOffline();

    await screens.open(tester, _route(screens, bookRef(8)));

    expect(find.textContaining('Saved data from'), findsOneWidget);
    expect(find.text('Digital'), findsOneWidget);
    // Files are not saved.
    expect(find.text('Retry files'), findsOneWidget);
    expect(find.byTooltip('Delete the file 40.epub'), findsNothing);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNull,
    );

    server.always = null;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Saved data from'), findsNothing);
    expect(find.text(filePath), findsOneWidget);
  });

  testWidgets('a file list that turns out of date stays, and cannot be acted '
      'on', (tester) async {
    _tall(tester);
    await screens.open(tester, _route(screens, bookRef(8)));
    server.overrides['bookfile'] = FakeReadarr.body('{}', status: 500);

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Saved data from'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Delete the file 40.epub'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('files that cannot be read can be asked for again', (
    tester,
  ) async {
    _tall(tester);
    server.overrides['bookfile'] = FakeReadarr.body('{}', status: 500);
    await screens.open(tester, _route(screens, bookRef(8)));

    expect(find.text('Eighth'), findsNWidgets(2));
    server.overrides.clear();
    await tester.tap(find.text('Retry files'));
    await tester.pumpAndSettle();

    expect(find.text(filePath), findsOneWidget);
  });

  testWidgets('books that cannot be read can be asked for again', (
    tester,
  ) async {
    _tall(tester);
    server.overrides['book'] = FakeReadarr.body('{}', status: 500);
    await screens.open(tester, _route(screens, authorRef(1)));

    server.overrides.clear();
    await tester.tap(find.text('Retry books'));
    await tester.pumpAndSettle();

    expect(find.text('Eighth'), findsOneWidget);
  });

  testWidgets('an author without books says so', (tester) async {
    _tall(tester);
    server.books.clear();
    await screens.open(tester, _route(screens, authorRef(1)));

    expect(find.text('No books'), findsOneWidget);
  });

  testWidgets('a book found deleted leaves the author screen below', (
    tester,
  ) async {
    _tall(tester);
    await screens.open(tester, _route(screens, authorRef(1)));
    server.books.removeWhere((book) => book['id'] == 8);

    await tester.tap(find.text('Eighth'));
    await tester.pumpAndSettle();

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
    await screens.back(tester);
    expect(find.text('Eighth'), findsNothing);
    expect(find.text('Ninth'), findsOneWidget);
  });

  testWidgets('an author found gone is gone on the book screen too', (
    tester,
  ) async {
    _tall(tester);
    await screens.open(tester, _route(screens, bookRef(8)));

    // As another screen's read does.
    await screens.harness.cache.remove(MediaKind.author, 1);
    await tester.pumpAndSettle();

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
  });

  testWidgets('an address that names no item is said to be gone', (
    tester,
  ) async {
    await screens.open(
      tester,
      const ModuleRoute(instanceId: instanceId, path: 'readarr/books/x'),
    );

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
    expect(server.requests, isEmpty);
  });

  testWidgets('both screens fit a small phone at twice the text size', (
    tester,
  ) async {
    _tall(tester, const Size(320, 568));
    final handle = tester.ensureSemantics();

    for (final route in [
      _route(screens, authorRef(1)),
      _route(screens, bookRef(8)),
    ]) {
      await screens.open(tester, route, textScale: 2);
      // Everything is laid out on the way down: an overflow fails the test.
      final scrollable = find.byType(Scrollable).last;
      for (var page = 0; page < 30; page++) {
        await tester.drag(scrollable, const Offset(0, -400));
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }
      await screens.back(tester);
    }
    handle.dispose();
  });
}
