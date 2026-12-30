import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

class _Asking implements ArtworkLoader {
  final asked = <MediaImage>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    return null;
  }
}

const _secretPath = '/mnt/secret-share/Books/Dune';

Screens _screens({
  ArtworkLoader? artwork,
  void Function(Map<String, Object?> book)? change,
}) {
  final screens = Screens(artwork: artwork);
  final book = byId(screens.server.books, 1)
    ..['title'] = 'Dune'
    ..['releaseDate'] = '1965-08-01T00:00:00Z'
    ..['links'] = [
      {'name': 'evil', 'url': 'https://evil.example/?apikey=SECRET-KEY'},
      {
        'name': 'goodreads',
        'url': 'https://www.goodreads.com/book/show/234225.Dune?x=SECRET-KEY',
      },
    ];
  book['path'] = _secretPath;
  change?.call(book);
  return screens;
}

Future<void> _open(
  WidgetTester tester,
  Screens screens, {
  double scale = 1,
}) async {
  await ok(screens.harness.library.children(authorRef(1)));
  await screens.open(
    tester,
    screens.harness.library.detailRoute(bookRef(1)),
    textScale: scale,
  );
}

void main() {
  testWidgets('Share sends the title, year, kind and the Goodreads page', (
    tester,
  ) async {
    final screens = _screens();
    await _open(tester, screens);

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(screens.sharer.shared, [
      'Dune (1965) - a book\nhttps://www.goodreads.com/book/show/234225',
    ]);
    for (final secret in [
      _secretPath,
      'secret-share',
      'SECRET',
      'evil',
      'Home',
    ]) {
      expect(screens.sharer.shared.single, isNot(contains(secret)));
    }
  });

  testWidgets('a book with no year and no public page is its name alone', (
    tester,
  ) async {
    final screens = _screens(
      change: (book) => book
        ..remove('releaseDate')
        ..remove('year')
        ..remove('links'),
    );
    await _open(tester, screens);

    await tester.tap(find.byTooltip('Share title'));
    await tester.pump();

    expect(screens.sharer.shared, ['Dune']);
  });

  testWidgets('the button is a labelled 48 dp target', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, _screens());

    final size = tester.getSize(find.byType(ShareTitleButton));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    expect(
      tester.getSemantics(find.byTooltip('Share title')).tooltip,
      'Share title',
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    for (final direction in TextDirection.values) {
      testWidgets('the app bar fits at 320 dp, text $scale, $direction', (
        tester,
      ) async {
        useScreenSize(tester, 320, 800);
        final screens = _screens()..textDirection = direction;
        await _open(tester, screens, scale: scale);

        final rect = tester.getRect(find.byType(ShareTitleButton));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
        expect(rect.height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('sharing asks for no picture, with artwork off', (tester) async {
    final asking = _Asking();
    final screens = _screens(artwork: asking);
    await _open(tester, screens);
    expect(asking.asked, isNotEmpty);
    final before = asking.asked.length;

    await tester.tap(find.byTooltip('Share title'));
    await tester.pumpAndSettle();

    expect(asking.asked.length, before);
    expect(screens.sharer.shared, hasLength(1));
  });

  testWidgets('a book deleted on the server has no Share button', (
    tester,
  ) async {
    final screens = _screens();
    await _open(tester, screens);
    expect(find.byTooltip('Share title'), findsOneWidget);
    await screens.back(tester);
    screens.server.books.removeWhere((record) => record['id'] == 1);

    await _open(tester, screens);

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Share title'), findsNothing);
  });

  testWidgets('a book found gone while it is shown loses its Share button', (
    tester,
  ) async {
    final screens = _screens();
    await _open(tester, screens);
    expect(find.byTooltip('Share title'), findsOneWidget);
    screens.server.books.removeWhere((record) => record['id'] == 1);

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(
      find.text('This item no longer exists on the server.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Share title'), findsNothing);
  });
}
