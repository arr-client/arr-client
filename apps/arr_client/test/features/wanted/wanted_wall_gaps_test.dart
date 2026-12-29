import 'dart:async';

import 'package:arr_client/features/wanted/wanted_layout.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import 'support.dart';

Finder get _cards => find.byType(PosterCard);

Finder get _look => find.widgetWithText(FilledButton, 'Look for these');

Finder _card(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterCard && widget.title == title,
);

Future<WantedHarness> _start(
  WidgetTester tester, {
  List<String> names = const ['Films'],
  Size size = const Size(400, 900),
}) => WantedHarness.start(tester, names: names, size: size);

Future<void> _wall(
  WantedHarness wanted,
  WidgetTester tester, {
  double textScale = 1,
  bool trueBlack = false,
}) => wanted.pump(
  tester,
  layout: WantedLayout.wall,
  textScale: textScale,
  trueBlack: trueBlack,
);

Future<void> _finish(WidgetTester tester, WantedHarness wanted) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await wanted.stop(tester);
}

Finder _tiles(Finder inside) =>
    find.descendant(of: inside, matching: find.byType(ListTile));

void _expectTiles(WidgetTester tester, Finder tiles, {int atLeast = 1}) {
  expect(tiles.evaluate().length, greaterThanOrEqualTo(atLeast));
  for (final element in tiles.evaluate()) {
    final size = tester.getSize(find.byWidget(element.widget));
    final label = [
      for (final text
          in find
              .descendant(
                of: find.byWidget(element.widget),
                matching: find.byType(Text),
              )
              .evaluate())
        (text.widget as Text).data,
    ].join(' ');
    expect(size.height, greaterThanOrEqualTo(48), reason: label);
    expect(size.width, greaterThanOrEqualTo(48), reason: label);
  }
}

void main() {
  group('48 dp in both sheets', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('every row of the long press sheet at 320 dp, $scale times '
          'text', (tester) async {
        final wanted = await _start(tester, size: const Size(320, 700));
        wanted.server('Films')
          ..controlled = true
          ..monitorable = {MediaKind.movie}
          ..missing = [
            [wanted.movie('Films', 1, title: 'Ab')],
          ];
        await _wall(wanted, tester, textScale: scale);

        await tester.longPress(_card('Ab'));
        await tester.pumpAndSettle();
        _expectTiles(tester, _tiles(find.byType(BottomSheet)), atLeast: 3);
        await _finish(tester, wanted);
      });

      testWidgets('every row of the three dots sheet at 320 dp, $scale times '
          'text', (tester) async {
        final wanted = await _start(
          tester,
          names: ['Shows'],
          size: const Size(320, 700),
        );
        wanted.server('Shows')
          ..controlled = true
          ..missing = [
            [wanted.episode('Shows', 1)],
          ];
        await _wall(wanted, tester, textScale: scale);

        await openOptions(tester);
        _expectTiles(tester, _tiles(find.byType(BottomSheet)), atLeast: 6);
        await _finish(tester, wanted);
      });
    }
  });

  group('selecting', () {
    testWidgets('keeps Look for these off while the selection is being '
        'sent, and on again after', (tester) async {
      final wanted = await _start(tester);
      final server = wanted.server('Films')
        ..missing = [
          [
            wanted.movie('Films', 1, title: 'Alpha'),
            wanted.movie('Films', 2, title: 'Beta'),
            wanted.movie('Films', 3, title: 'Gamma'),
          ],
        ]
        ..sending = Completer<void>();
      await _wall(wanted, tester);

      await tester.longPress(_card('Alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Look for Alpha'));
      await step(tester);
      expect(server.searches, [
        [1],
      ]);

      await tester.tap(find.byTooltip('More options'));
      await step(tester);
      await tester.tap(find.text('Select'));
      await step(tester);
      await tester.tap(_card('Beta'));
      await tester.tap(_card('Gamma'));
      await tester.pump();
      expect(find.textContaining('2 selected'), findsOneWidget);
      expect(tester.widget<FilledButton>(_look).onPressed, isNull);

      server.sending!.complete();
      await tester.pumpAndSettle();
      expect(find.textContaining('2 selected'), findsOneWidget);
      expect(tester.widget<FilledButton>(_look).onPressed, isNotNull);
      await _finish(tester, wanted);
    });

    testWidgets('has Cancel and Monitor selected at 48 dp, tap target '
        'included', (tester) async {
      final wanted = await _start(tester, names: ['Shows']);
      wanted.server('Shows')
        ..controlled = true
        ..missing = [
          [wanted.episode('Shows', 1)],
        ];
      await _wall(wanted, tester);

      await startSelecting(tester);
      for (final label in ['Cancel', 'Unmonitor selected']) {
        final button = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate(
            (widget) => widget is TextButton || widget is OutlinedButton,
          ),
        );
        final size = tester.getSize(button);
        expect(size.height, greaterThanOrEqualTo(48), reason: label);
        expect(size.width, greaterThanOrEqualTo(48), reason: label);
      }
      await _finish(tester, wanted);
    });

    for (final (name, dark, black) in [
      ('light', false, false),
      ('dark', true, false),
      ('true black', true, true),
    ]) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('fits the count, Cancel and Monitor selected at $scale '
            'times text, $name', (tester) async {
          tester.platformDispatcher.platformBrightnessTestValue = dark
              ? Brightness.dark
              : Brightness.light;
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          final wanted = await _start(
            tester,
            names: ['Shows'],
            size: const Size(320, 2400),
          );
          wanted.server('Shows')
            ..controlled = true
            ..missing = [
              [wanted.episode('Shows', 1)],
            ]
            ..missingTotal = 412;
          await _wall(wanted, tester, textScale: scale, trueBlack: black);

          await startSelecting(tester);
          await tester.ensureVisible(_card('The Show'));
          await tester.pump();
          await tester.tap(_card('The Show'));
          await tester.pump();
          await tester.ensureVisible(find.text('Cancel'));
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.textContaining('1 selected of 412'), findsOneWidget);
          final bar = find.ancestor(
            of: find.text('Cancel'),
            matching: find.byType(Wrap),
          );
          final text = find.descendant(
            of: bar.first,
            matching: find.byType(RichText),
          );
          expectTextFits(text);
          var seen = 0;
          for (final element in text.evaluate()) {
            final paragraph = element.renderObject! as RenderParagraph;
            seen++;
            expect(
              paragraph.didExceedMaxLines,
              isFalse,
              reason: '"${paragraph.text.toPlainText()}" is cut off',
            );
          }
          expect(seen, greaterThanOrEqualTo(4));
          await _finish(tester, wanted);
        });
      }
    }
  });

  group('the wall tile', () {
    testWidgets('is a target of at least 48 dp', (tester) async {
      final wanted = await _start(tester, size: const Size(320, 700));
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1, title: 'Alpha')],
      ];
      await _wall(wanted, tester);

      final size = tester.getSize(_card('Alpha'));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      await _finish(tester, wanted);
    });
  });

  group('Look for these with several services', () {
    testWidgets('names a service that could not be read as left out', (
      tester,
    ) async {
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1), wanted.movie('Films', 2)],
      ];
      wanted.server('Shows').failure = const Unreachable();
      await _wall(wanted, tester);

      await tester.tap(_look);
      await tester.pumpAndSettle();
      expect(
        find.text('2 items on Films\nShows could not be read, left out.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Search for 2 items'));
      await tester.pumpAndSettle();
      expect(wanted.server('Films').searches, [
        [1, 2],
      ]);
      expect(wanted.server('Shows').searches, isEmpty);
      await _finish(tester, wanted);
    });

    testWidgets('names no one as left out when every service was read', (
      tester,
    ) async {
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1)],
      ];
      wanted.server('Shows').missing = [
        [wanted.episode('Shows', 2)],
      ];
      await _wall(wanted, tester);

      await tester.tap(_look);
      await tester.pumpAndSettle();
      expect(find.textContaining('left out'), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await _finish(tester, wanted);
    });

    testWidgets('says what each service did when one accepts and the other '
        'fails', (tester) async {
      final wanted = await _start(tester, names: ['Films', 'Shows']);
      wanted.server('Films').missing = [
        [wanted.movie('Films', 1, title: 'Alpha')],
      ];
      wanted.server('Shows')
        ..missing = [
          [wanted.episode('Shows', 2)],
        ]
        ..answer = const Err(Unreachable());
      await _wall(wanted, tester);

      await tester.tap(_look);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search for 2 items'));
      await tester.pumpAndSettle();

      expect(wanted.server('Films').searches, hasLength(1));
      expect(wanted.server('Shows').searches, hasLength(1));
      final snack = find.descendant(
        of: find.byType(SnackBar),
        matching: find.byType(Text),
      );
      final said = [
        for (final element in snack.evaluate()) (element.widget as Text).data,
      ].join('\n');
      expect(said, contains('Films accepted a search for Alpha.'));
      expect(said, contains('Shows: '));
      expect(said, isNot(contains('Shows accepted')));
      await _finish(tester, wanted);
    });
  });

  group('a very long list', () {
    testWidgets('is read one page at a time, and the question has the true '
        'total', (tester) async {
      const pages = 100;
      const perPage = 50;
      final wanted = await _start(tester);
      final server = wanted.server('Films')
        ..missing = [
          for (var page = 0; page < pages; page++)
            [
              for (var i = 1; i <= perPage; i++)
                wanted.movie('Films', page * perPage + i),
            ],
        ]
        ..missingTotal = pages * perPage;
      await _wall(wanted, tester);
      expect(_cards, findsWidgets);
      expect(server.reads, [1]);

      await tester.tap(_look);
      await tester.pumpAndSettle();
      expect(find.text('5,000 items on Films'), findsOneWidget);
      expect(find.text('Search for 5,000 items'), findsOneWidget);
      expect(server.reads.skip(1), [for (var p = 1; p <= pages; p++) p]);
      expect(server.searches, isEmpty);

      await tester.tap(find.text('Search for 5,000 items'));
      await tester.pumpAndSettle();
      expect(server.searches, hasLength(1));
      expect(server.searches.single, hasLength(5000));
      expect(server.searches.single.toSet(), hasLength(5000));
      await _finish(tester, wanted);
    });
  });
}
