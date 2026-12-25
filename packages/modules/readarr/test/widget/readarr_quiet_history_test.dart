import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readarr/src/screens/book_row.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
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

FakeReadarr _server() {
  final server = FakeReadarr();
  byId(server.authors, 1)['authorName'] = 'The Author';
  return server;
}

void _screen(WidgetTester tester, double width, [double height = 640]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _failed(WidgetTester tester, Screens screens, String path) async {
  screens.server.overrides[path] = FakeReadarr.body('{}', status: 500);
}

Future<void> _openStale(
  WidgetTester tester,
  Screens screens,
  ItemRef ref,
) async {
  final route = screens.harness.library.detailRoute(ref);
  await screens.open(tester, route);
  await screens.back(tester);
  screens.server.goOffline();
  await screens.open(tester, route);
}

CinemaColors _colors(WidgetTester tester, Finder finder) =>
    CinemaColors.of(tester.element(finder.first));

void _expectQuiet(WidgetTester tester, Finder within, Finder words) {
  final muted = _colors(tester, within).textMuted;
  final text = tester.widget<Text>(words.first);
  expect(text.style?.color, muted);
  final icon = tester.widget<Icon>(
    find.descendant(of: within, matching: find.byType(Icon)).first,
  );
  expect(icon.color, muted);
  final error = Theme.of(tester.element(within.first)).colorScheme.error;
  for (final widget in tester.widgetList<Text>(
    find.descendant(of: within, matching: find.byType(Text)),
  )) {
    expect(widget.style?.color, isNot(error));
  }
  expect(icon.color, isNot(error));
}

void main() {
  late FakeReadarr server;
  late Screens screens;

  setUp(() {
    server = _server();
    screens = Screens(server: server, booksLayout: SavedLayout());
  });

  Future<void> openAuthor(WidgetTester tester, {double scale = 1}) =>
      screens.open(
        tester,
        screens.harness.library.detailRoute(authorRef(1)),
        textScale: scale,
      );

  Future<void> openBook(WidgetTester tester, {double scale = 1}) =>
      screens.open(
        tester,
        screens.harness.library.detailRoute(bookRef(8)),
        textScale: scale,
      );

  group('a failed read is said quietly', () {
    testWidgets('the books of an author: muted icon and words, one Retry', (
      tester,
    ) async {
      _screen(tester, 320, 900);
      await _failed(tester, screens, 'book');
      await openAuthor(tester);

      final failure = find.byType(QuietReadFailure);
      expect(failure, findsOneWidget);
      expect(find.text('Retry books'), findsOneWidget);
      expect(find.textContaining('did not answer'), findsNothing);
      expect(find.byIcon(Icons.error_outline), findsNothing);
      _expectQuiet(
        tester,
        failure,
        find.descendant(of: failure, matching: find.byType(Text)),
      );
      final retry = find.ancestor(
        of: find.text('Retry books'),
        matching: find.byType(TextButton),
      );
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(retry).width, greaterThanOrEqualTo(48));
    });

    testWidgets('the words of the failure are kept and announced politely', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      _screen(tester, 320, 900);
      await _failed(tester, screens, 'book');
      await openAuthor(tester);

      final words = find.descendant(
        of: find.byType(QuietReadFailure),
        matching: find.byType(Text),
      );
      final message = tester.widget<Text>(words.first).data!;
      expect(message, contains('The server reported error 500.'));
      final node = tester.getSemantics(words.first);
      expect(node.flagsCollection.isLiveRegion, isTrue);
      semantics.dispose();
    });

    testWidgets('Retry reads again and the quiet block goes', (tester) async {
      _screen(tester, 320, 900);
      await _failed(tester, screens, 'book');
      await openAuthor(tester);

      server.overrides.clear();
      await tester.tap(find.text('Retry books'));
      await tester.pumpAndSettle();

      expect(find.byType(QuietReadFailure), findsNothing);
      expect(find.text('Retry books'), findsNothing);
    });

    testWidgets('the series of an author keep the books and say why', (
      tester,
    ) async {
      _screen(tester, 320, 1400);
      await _failed(tester, screens, 'series');
      await openAuthor(tester);
      await tester.tap(find.text('By series'));
      await tester.pumpAndSettle();

      final failure = find.byType(QuietReadFailure);
      expect(failure, findsOneWidget);
      expect(find.textContaining('The series could not be loaded.'), findsOne);
      expect(find.text('Retry series'), findsOneWidget);
      expect(find.byType(BookRow), findsWidgets);
      _expectQuiet(
        tester,
        failure,
        find.descendant(of: failure, matching: find.byType(Text)),
      );
    });

    testWidgets('the files of a book', (tester) async {
      _screen(tester, 320, 1600);
      await _failed(tester, screens, 'bookfile');
      await openBook(tester);
      await scrollTo(tester, find.text('Retry files'));

      final failure = find.byType(QuietReadFailure);
      expect(failure, findsOneWidget);
      _expectQuiet(
        tester,
        failure,
        find.descendant(of: failure, matching: find.byType(Text)),
      );
      final retry = find.ancestor(
        of: find.text('Retry files'),
        matching: find.byType(TextButton),
      );
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
    });

    testWidgets('the history of an author', (tester) async {
      _screen(tester, 320, 900);
      await _failed(tester, screens, 'history/author');
      await openAuthor(tester);
      await scrollTo(tester, find.text('Retry history'));

      final failure = find.byType(QuietReadFailure);
      expect(failure, findsOneWidget);
      expect(find.textContaining('History could not be loaded.'), findsOne);
      _expectQuiet(
        tester,
        failure,
        find.descendant(of: failure, matching: find.byType(Text)),
      );
    });

    testWidgets('the history of a book', (tester) async {
      _screen(tester, 320, 900);
      await _failed(tester, screens, 'history');
      await openBook(tester);
      await scrollTo(tester, find.text('Retry history'));

      expect(find.byType(QuietReadFailure), findsOneWidget);
      expect(find.textContaining('History could not be loaded.'), findsOne);
    });

    testWidgets('a key that was refused stays plainly visible', (tester) async {
      _screen(tester, 320, 900);
      server.overrides['book'] = FakeReadarr.body('{}', status: 401);
      await openAuthor(tester);

      expect(find.byType(QuietReadFailure), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsNothing);
      final words = find.descendant(
        of: find.byType(QuietReadFailure),
        matching: find.byType(Text),
      );
      expect(
        tester.widget<Text>(words.first).data,
        contains('The sign-in was rejected.'),
      );
    });
  });

  group('old data is a stamp, not a notice', () {
    testWidgets('the author page keeps its books with the read-at stamp', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      _screen(tester, 320, 900);
      await _openStale(tester, screens, authorRef(1));

      expect(find.byType(StaleNotice), findsNothing);
      expect(find.byType(QuietStaleNotice), findsOneWidget);
      expect(find.textContaining('Saved data from'), findsNothing);
      expect(find.byType(ReadStamp), findsOneWidget);
      expect(find.textContaining('Read at'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Last read at')), findsOneWidget);
      final stamp = tester.getSemantics(find.byType(ReadStamp));
      expect(stamp.flagsCollection.isLiveRegion, isFalse);
      expect(
        find.text('Changes and searches wait until this is read again.'),
        findsOneWidget,
      );
      expect(find.byType(QuietReadFailure), findsOneWidget);
      expect(find.byIcon(Icons.history), findsNothing);
      semantics.dispose();
    });

    testWidgets('reading again clears the stamp once the page is fresh', (
      tester,
    ) async {
      _screen(tester, 320, 900);
      await _openStale(tester, screens, authorRef(1));
      server.always = null;
      await tester.tap(find.text('Retry').first);
      await tester.pumpAndSettle();

      expect(find.byType(QuietStaleNotice), findsNothing);
      expect(find.textContaining('Read at'), findsNothing);
    });

    testWidgets('the book page says the stamp and its actions stay off', (
      tester,
    ) async {
      _screen(tester, 320, 1200);
      await _openStale(tester, screens, bookRef(8));

      expect(find.byType(QuietStaleNotice), findsWidgets);
      expect(find.textContaining('Saved data from'), findsNothing);
      expect(find.textContaining('Read at'), findsWidgets);
      expect(find.byType(QuietReadFailure), findsWidgets);
    });

    testWidgets('only the books near the screen are built', (tester) async {
      _screen(tester, 400, 800);
      final template = byId(server.books, 1);
      for (var id = 100; id < 400; id++) {
        server.books.add({...template, 'id': id, 'title': 'Book $id'});
      }
      await _openStale(tester, screens, authorRef(1));

      expect(find.byType(QuietStaleNotice), findsOneWidget);
      final built = find.byType(BookRow, skipOffstage: false);
      expect(built.evaluate().length, lessThan(40));
      expect(built, findsWidgets);
    });

    testWidgets('with artwork off no picture is asked for', (tester) async {
      _screen(tester, 320, 900);
      final pictures = _Pictures(allowed: false);
      screens = Screens(server: server, artwork: pictures)
        ..artworkAllowed.value = false;
      await _openStale(tester, screens, authorRef(1));

      expect(find.byType(QuietStaleNotice), findsOneWidget);
      expect(pictures.given, isEmpty);
      expect(find.byType(Image), findsNothing);
    });
  });

  for (final (name, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      final label = '320 dp at ${(scale * 100).round()}% text in $name';

      void use(WidgetTester tester) {
        _screen(tester, 320, 900);
        useTextScale(tester, scale);
        if (name != 'light') {
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        screens = Screens(server: server, booksLayout: SavedLayout())
          ..theme = theme
          ..darkTheme = theme;
      }

      testWidgets('a failed read fits and is readable at $label', (
        tester,
      ) async {
        use(tester);
        final semantics = tester.ensureSemantics();
        await _failed(tester, screens, 'book');
        await openAuthor(tester, scale: scale);
        await scrollTo(tester, find.text('Retry books'));

        expect(tester.takeException(), isNull);
        final words = find.descendant(
          of: find.byType(QuietReadFailure),
          matching: find.byType(Text),
        );
        expectTextFits(words.first);
        expectTextFits(find.text('Retry books'));
        await expectAccessible(tester, bothThemes: false);
        semantics.dispose();
      });

      testWidgets('an old page fits and is readable at $label', (tester) async {
        use(tester);
        final semantics = tester.ensureSemantics();
        await _openStale(tester, screens, authorRef(1));

        expect(tester.takeException(), isNull);
        expectTextFits(find.textContaining('Read at'));
        expectTextFits(find.text('Retry'));
        await expectAccessible(tester, bothThemes: false);
        semantics.dispose();
      });
    }
  }
}
