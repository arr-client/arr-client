import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readarr/src/screens/book_row.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _route = ModuleRoute(instanceId: instanceId, path: 'readarr/authors/1');

const _other = ModuleRoute(instanceId: instanceId, path: 'readarr/authors/2');

class _Layout implements CoversLayoutScope {
  CoversLayout saved = CoversLayout.list;

  @override
  Future<CoversLayout> read() async => saved;

  @override
  Future<void> save(CoversLayout layout) async => saved = layout;
}

FakeReadarr _held() {
  final server = FakeReadarr()..holdPage();
  for (final book in server.books) {
    book['title'] = 'Book ${book['id']}';
  }
  server.series.single['title'] = 'Radch Cycle';
  byId(server.books, 4)['monitored'] = false;
  return server;
}

void _screen(WidgetTester tester, double width, [double height = 6000]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder _chip(String name) => find.byKey(ValueKey('book-filter-$name'));

Finder _toggleOf(int id) => find.byWidgetPredicate(
  (widget) => widget is MonitorToggle && widget.label == 'Monitor Book $id',
);

Finder _cover(int id) => find.byKey(ValueKey('book-cover-$id'));

Finder get _layoutToggle => find.byKey(const ValueKey('books-layout-toggle'));

Finder _inner(String name) =>
    find.descendant(of: _chip(name), matching: find.byType(FilterChip));

FilterChip _filter(WidgetTester tester, String name) =>
    tester.widget<FilterChip>(_inner(name));

Future<void> _choose(WidgetTester tester, String name) async {
  await scrollTo(tester, _chip(name));
  await tester.tap(_inner(name));
  await tester.pumpAndSettle();
}

void main() {
  late FakeReadarr server;
  late Screens screens;

  setUp(() {
    server = _held();
    screens = Screens(server: server, booksLayout: _Layout());
  });

  void complete() {
    for (final book in server.books) {
      (book['statistics']! as Map<String, Object?>)['bookFileCount'] = 1;
    }
  }

  group('the chips', () {
    testWidgets('are All, Missing, Monitored and Unmonitored with counts', (
      tester,
    ) async {
      _screen(tester, 400);
      await screens.open(tester, _route);

      expect(find.text('All 14'), findsOneWidget);
      expect(find.text('Missing 8'), findsOneWidget);
      expect(find.text('Monitored 13'), findsOneWidget);
      expect(find.text('Unmonitored 1'), findsOneWidget);
      expect(_filter(tester, 'all').selected, isTrue);
      expect(_filter(tester, 'missing').selected, isFalse);
      expect(find.textContaining(' of 14 books'), findsNothing);
      for (final id in [1, 4, 12]) {
        expect(_toggleOf(id), findsOneWidget);
      }
    });

    testWidgets('are 48 dp high and say their count and selected state', (
      tester,
    ) async {
      _screen(tester, 400);
      final handle = tester.ensureSemantics();
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      for (final name in ['all', 'missing', 'monitored', 'unmonitored']) {
        expect(
          tester.getSize(_chip(name)).height,
          greaterThanOrEqualTo(48),
          reason: name,
        );
      }
      expect(
        tester.getSemantics(_inner('missing')),
        isSemantics(
          label: 'Missing, 8 books',
          hasSelectedState: true,
          isSelected: true,
          hasTapAction: true,
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
        ),
      );
      expect(
        tester.getSemantics(_inner('all')),
        isSemantics(
          label: 'All, 14 books',
          hasSelectedState: true,
          isSelected: false,
          hasTapAction: true,
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('say Missing in its colour, with an icon and the word', (
      tester,
    ) async {
      _screen(tester, 400);
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      final tone = ItemStateColors.ofContext(tester.element(_chip('missing')))
          .missing;
      final icon = tester.widget<Icon>(
        find.descendant(
          of: _chip('missing'),
          matching: find.byIcon(Icons.error_outline),
        ),
      );
      expect(icon.color, tone.accent);
      expect(find.text('Missing 8'), findsOneWidget);
      expect(_filter(tester, 'missing').selected, isTrue);
      final data = ChipTheme.of(tester.element(find.text('Missing 8')));
      expect(data.selectedColor, tone.container);
      expect(data.side?.color, tone.accent);
    });
  });

  group('choosing a filter', () {
    testWidgets('Missing keeps the released, monitored books without a file '
        'and counts what it hides', (tester) async {
      _screen(tester, 400);
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      expect(_toggleOf(3), findsOneWidget);
      expect(_toggleOf(11), findsOneWidget);
      expect(_toggleOf(1), findsNothing);
      expect(_toggleOf(4), findsNothing);
      expect(_toggleOf(12), findsNothing);
      expect(find.text('8 of 14 books'), findsOneWidget);
    });

    testWidgets('Monitored and Unmonitored split the books', (tester) async {
      _screen(tester, 400);
      await screens.open(tester, _route);

      await _choose(tester, 'unmonitored');
      expect(_toggleOf(4), findsOneWidget);
      expect(_toggleOf(1), findsNothing);
      expect(find.text('1 of 14 books'), findsOneWidget);

      await _choose(tester, 'monitored');
      expect(_toggleOf(4), findsNothing);
      expect(_toggleOf(1), findsOneWidget);
      expect(_toggleOf(12), findsOneWidget);
      expect(find.text('13 of 14 books'), findsOneWidget);

      await _choose(tester, 'all');
      expect(find.textContaining(' of 14 books'), findsNothing);
      expect(_toggleOf(4), findsOneWidget);
    });

    testWidgets('keeps the order by series, and a series heading goes when '
        'no book of it matches', (tester) async {
      _screen(tester, 400);
      byId(server.books, 7)['monitored'] = false;
      byId(server.books, 4)['monitored'] = true;
      await screens.open(tester, _route);
      await tester.tap(find.text('By series'));
      await tester.pumpAndSettle();

      expect(find.text('Radch Cycle'), findsOneWidget);
      await _choose(tester, 'unmonitored');

      expect(find.text('Radch Cycle'), findsNothing);
      expect(find.text('Not in a series'), findsOneWidget);
      expect(_toggleOf(7), findsOneWidget);
      expect(
        find.text('The server lists no series for this author.'),
        findsNothing,
      );

      await _choose(tester, 'missing');
      expect(find.text('Radch Cycle'), findsOneWidget);
      expect(find.text('2 of 8 books on disk'), findsOneWidget);
      expect(_toggleOf(3), findsOneWidget);
      expect(_toggleOf(1), findsNothing);
    });

    testWidgets('keeps the wall of covers and the filter together', (
      tester,
    ) async {
      _screen(tester, 400);
      await screens.open(tester, _route);
      await _choose(tester, 'missing');
      await scrollTo(tester, _layoutToggle);
      await tester.tap(_layoutToggle);
      await tester.pumpAndSettle();

      expect(_cover(3), findsOneWidget);
      expect(_cover(11), findsOneWidget);
      expect(_cover(4), findsNothing);
      expect(_cover(1), findsNothing);
      expect(find.text('8 of 14 books'), findsOneWidget);

      await _choose(tester, 'unmonitored');
      expect(_cover(4), findsOneWidget);
      expect(_cover(3), findsNothing);
    });

    testWidgets('is kept when the page is rebuilt and when it is left and '
        'opened again', (tester) async {
      _screen(tester, 400);
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      _screen(tester, 500);
      await tester.pumpAndSettle();
      expect(_filter(tester, 'missing').selected, isTrue);
      expect(_toggleOf(4), findsNothing);

      await screens.open(tester, _other);
      await tester.pumpAndSettle();
      expect(_chip('missing'), findsNothing);

      await screens.back(tester);
      expect(_filter(tester, 'missing').selected, isTrue);
    });
  });

  group('when nothing matches', () {
    testWidgets('it says what is filtered and Show all turns it off', (
      tester,
    ) async {
      _screen(tester, 400);
      complete();
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      expect(find.text('No missing books'), findsOneWidget);
      expect(find.text('Missing 0'), findsOneWidget);
      expect(find.text('0 of 14 books'), findsOneWidget);
      expect(_toggleOf(1), findsNothing);
      expect(
        tester.getSize(find.widgetWithText(TextButton, 'Show all')).height,
        greaterThanOrEqualTo(48),
      );

      await tester.tap(find.text('Show all'));
      await tester.pumpAndSettle();

      expect(find.text('No missing books'), findsNothing);
      expect(_toggleOf(1), findsOneWidget);
      expect(_filter(tester, 'all').selected, isTrue);
    });

    testWidgets('it never says No missing books for books that are stale', (
      tester,
    ) async {
      _screen(tester, 400);
      complete();
      await screens.open(tester, _route);
      await screens.back(tester);
      server.goOffline();
      await screens.open(tester, _route);
      expect(find.textContaining('Saved data from'), findsOneWidget);
      await _choose(tester, 'missing');

      expect(find.text('No missing books'), findsNothing);
      expect(
        find.text(
          '0 of 14 books, from the books saved earlier, which may be out of '
          'date',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('may be out of date'),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.textContaining('None of the saved books matches Missing'),
        findsOneWidget,
      );
      expect(find.text('Show all'), findsOneWidget);
    });

    testWidgets('no chips are offered when the books could not be read', (
      tester,
    ) async {
      _screen(tester, 400);
      server.overrides['book'] = FakeReadarr.body('', status: 500);
      await screens.open(tester, _route);

      expect(find.text('Retry books'), findsOneWidget);
      expect(_chip('missing'), findsNothing);
      expect(find.text('No missing books'), findsNothing);
    });
  });

  group('a long list of books', () {
    testWidgets('builds only the rows near the screen', (tester) async {
      _screen(tester, 400, 800);
      final template = byId(server.books, 3);
      for (var id = 100; id < 400; id++) {
        server.books.add({
          ...template,
          'id': id,
          'title': 'Book $id',
          'foreignBookId': 'f$id',
        });
      }
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      expect(find.text('Missing 308'), findsOneWidget);
      expect(
        find.text('308 of 314 books', skipOffstage: false),
        findsOneWidget,
      );
      final built = find.byType(BookRow, skipOffstage: false).evaluate().length;
      expect(built, greaterThan(0));
      expect(built, lessThan(30));
    });

    testWidgets('builds only the covers near the screen', (tester) async {
      _screen(tester, 400, 800);
      final template = byId(server.books, 3);
      for (var id = 100; id < 400; id++) {
        server.books.add({
          ...template,
          'id': id,
          'title': 'Book $id',
          'foreignBookId': 'f$id',
        });
      }
      await screens.open(tester, _route);
      await scrollTo(tester, _layoutToggle);
      await tester.tap(_layoutToggle);
      await tester.pumpAndSettle();
      await _choose(tester, 'missing');

      expect(
        find.text('308 of 314 books', skipOffstage: false),
        findsOneWidget,
      );
      final built = find
          .byWidgetPredicate((widget) {
            final key = widget.key;
            return key is ValueKey<String> &&
                key.value.startsWith('book-cover-');
          }, skipOffstage: false)
          .evaluate()
          .length;
      expect(built, greaterThan(0));
      expect(built, lessThan(40));
    });
  });

  group('a book in the queue', () {
    testWidgets('reads Downloading and is still counted as missing', (
      tester,
    ) async {
      _screen(tester, 400);
      server.queue.first.addAll({
        'bookId': 3,
        'status': 'downloading',
        'errorMessage': null,
      });
      await screens.open(tester, _route);

      expect(find.text('Downloading'), findsAtLeastNWidgets(1));
      expect(find.text('Missing 8'), findsOneWidget);

      await _choose(tester, 'missing');

      expect(find.text('Downloading'), findsAtLeastNWidgets(1));
      expect(_toggleOf(3), findsOneWidget);
      expect(find.text('8 of 14 books'), findsOneWidget);
    });
  });

  group('at 320 dp and large text', () {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('the chips wrap, are 48 dp and show every word at '
          '${scale * 100}%', (tester) async {
        _screen(tester, 320);
        useTextScale(tester, scale);
        await screens.open(tester, _route, textScale: scale);
        await _choose(tester, 'missing');

        expect(tester.takeException(), isNull);
        expectChipLabelsFit([
          'All 14',
          'Missing 8',
          'Monitored 13',
          'Unmonitored 1',
        ]);
        for (final name in ['all', 'missing', 'monitored', 'unmonitored']) {
          expect(
            tester.getSize(_chip(name)).height,
            greaterThanOrEqualTo(48),
            reason: '$name at $scale',
          );
          expect(
            tester.getRect(_chip(name)).right,
            lessThanOrEqualTo(320),
            reason: '$name at $scale',
          );
        }
        expectTextFits(find.text('8 of 14 books'));
      });
    }

    for (final (label, trueBlack) in [
      ('light and dark', false),
      ('true black', true),
    ]) {
      testWidgets('are readable and reachable in $label', (tester) async {
        _screen(tester, 320, 640);
        useTextScale(tester, 3);
        final handle = tester.ensureSemantics();
        if (trueBlack) {
          screens.darkTheme = ArrTheme.dark(trueBlack: true);
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        await screens.open(tester, _route, textScale: 3);
        await _choose(tester, 'missing');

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
      await screens.open(tester, _route);
      await _choose(tester, 'missing');

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
      final background =
          scaffold.backgroundColor ??
          Theme.of(tester.element(_chip('missing'))).scaffoldBackgroundColor;
      expect(background.computeLuminance(), lessThan(0.01));
      final tone = ItemStateColors.ofContext(tester.element(_chip('missing')))
          .missing;
      expect(tone.container.computeLuminance(), lessThan(0.2));
    });
  });
}
