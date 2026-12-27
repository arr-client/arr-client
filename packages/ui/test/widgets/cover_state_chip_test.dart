import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'app.dart';

Widget _chip({
  ItemState state = ItemState.missing,
  String word = 'Missing',
  double limit = 120,
  bool withWord = true,
  bool circle = false,
  CoverStateChipFit fit = CoverStateChipFit.wrap,
  bool tooltip = true,
  bool speaks = false,
}) => Align(
  alignment: Alignment.topLeft,
  child: CoverStateChip(
    state: state,
    word: word,
    limit: limit,
    withWord: withWord,
    circle: circle,
    fit: fit,
    tooltip: tooltip,
    speaks: speaks,
  ),
);

Finder get _chipFinder => find.byType(CoverStateChip);

BoxDecoration _decoration(WidgetTester tester) =>
    tester
            .widget<DecoratedBox>(
              find
                  .descendant(
                    of: _chipFinder,
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration
        as BoxDecoration;

List<SemanticsData> _tree(WidgetTester tester) {
  final nodes = <SemanticsData>[];
  void walk(SemanticsNode node) {
    nodes.add(node.getSemanticsData());
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return nodes;
}

void main() {
  group('pill', () {
    testWidgets('shows the state icon in its accent and the word on a scrim', (
      tester,
    ) async {
      for (final state in ItemState.values) {
        await tester.pumpWidget(testApp(_chip(state: state, word: 'W')));
        final icon = tester.widget<Icon>(
          find.descendant(of: _chipFinder, matching: find.byType(Icon)),
        );
        expect(icon.icon, state.stateIcon, reason: '$state');
        expect(icon.color, ItemStateColors.dark.of(state).accent);
        expect(icon.size, 14);
        expect(
          find.descendant(of: _chipFinder, matching: find.text('W')),
          findsOneWidget,
        );
        final decoration = _decoration(tester);
        expect(decoration.color, CinemaColors.dark.scrim);
        expect(decoration.shape, BoxShape.rectangle);
        expect(decoration.borderRadius, BorderRadius.circular(12));
      }
    });

    testWidgets('writes the word in light text at 10 sp or more, unscaled', (
      tester,
    ) async {
      await tester.pumpWidget(testApp(_chip(), textScale: 3));
      final text = tester.widget<Text>(find.text('Missing'));
      expect(text.style!.color, CinemaColors.dark.text);
      expect(text.style!.fontSize!, greaterThanOrEqualTo(10));
      expect(text.style!.letterSpacing, 0);
      expect(text.textScaler, TextScaler.noScaling);
      expect(text.maxLines, 2);
      expect(text.overflow, TextOverflow.ellipsis);
    });

    testWidgets('the stacked word keeps two centred lines, light text, '
        'unscaled', (tester) async {
      await tester.pumpWidget(testApp(_chip(limit: 60), textScale: 3));
      final text = tester.widget<Text>(find.text('Missing'));
      expect(text.maxLines, 2);
      expect(text.textAlign, TextAlign.center);
      expect(text.overflow, TextOverflow.ellipsis);
      expect(text.textScaler, TextScaler.noScaling);
      expect(text.style!.color, CinemaColors.dark.text);
      expect(text.style!.letterSpacing, 0);
    });

    testWidgets('leaves the word out and keeps the icon when asked', (
      tester,
    ) async {
      await tester.pumpWidget(testApp(_chip(withWord: false)));
      expect(find.text('Missing'), findsNothing);
      expect(
        find.descendant(
          of: _chipFinder,
          matching: find.byIcon(ItemState.missing.stateIcon),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _chipFinder, matching: find.byType(Column)),
        findsNothing,
      );
      expect(
        find.descendant(of: _chipFinder, matching: find.byType(Row)),
        findsNothing,
      );
    });

    for (final (limit, stacks) in [
      (103.0, true),
      (104.0, false),
      (80.0, true),
      (200.0, false),
    ]) {
      testWidgets('stacks the word under the icon only below 112 dp, limit '
          '$limit', (tester) async {
        await tester.pumpWidget(testApp(_chip(limit: limit)));
        expect(
          find.descendant(of: _chipFinder, matching: find.byType(Column)),
          stacks ? findsOneWidget : findsNothing,
        );
        expect(
          find.descendant(of: _chipFinder, matching: find.byType(Row)),
          stacks ? findsNothing : findsOneWidget,
        );
      });
    }

    testWidgets('never grows past its limit and never shrinks the word', (
      tester,
    ) async {
      await tester.pumpWidget(
        testApp(
          _chip(limit: 60, word: 'Partly downloaded and waiting for more'),
          textScale: 3,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(_chipFinder).width, lessThanOrEqualTo(60));
      expect(
        find.descendant(of: _chipFinder, matching: find.byType(FittedBox)),
        findsNothing,
      );
    });

    testWidgets('a negative limit is a zero limit, not an error', (
      tester,
    ) async {
      await tester.pumpWidget(testApp(_chip(limit: -8)));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(_chipFinder).width, 0);
    });

    testWidgets('scale-down form keeps the word on one line inside its '
        'limit', (tester) async {
      await tester.pumpWidget(
        testApp(
          _chip(
            limit: 48,
            word: 'Partly downloaded',
            fit: CoverStateChipFit.scaleDown,
          ),
          textScale: 2,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(_chipFinder).width, lessThanOrEqualTo(48));
      expect(
        find.descendant(of: _chipFinder, matching: find.byType(FittedBox)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _chipFinder, matching: find.byType(Column)),
        findsNothing,
      );
      final text = tester.widget<Text>(find.text('Partly downloaded'));
      expect(text.maxLines, 1);
      expect(text.textScaler, TextScaler.noScaling);
    });

    testWidgets('scale-down form never stacks, even on a narrow limit', (
      tester,
    ) async {
      await tester.pumpWidget(
        testApp(_chip(limit: 60, fit: CoverStateChipFit.scaleDown)),
      );
      expect(
        find.descendant(of: _chipFinder, matching: find.byType(Column)),
        findsNothing,
      );
    });

    testWidgets('scale-down form can drop the word too', (tester) async {
      await tester.pumpWidget(
        testApp(_chip(withWord: false, fit: CoverStateChipFit.scaleDown)),
      );
      expect(find.text('Missing'), findsNothing);
      expect(
        find.descendant(of: _chipFinder, matching: find.byType(FittedBox)),
        findsNothing,
      );
    });
  });

  group('circle', () {
    testWidgets('is a 28 dp scrim circle holding the icon and no word', (
      tester,
    ) async {
      expect(CoverStateChip.circleSize, 28);
      for (final state in ItemState.values) {
        await tester.pumpWidget(
          testApp(_chip(state: state, circle: true, limit: 28)),
        );
        expect(tester.getSize(_chipFinder), const Size(28, 28));
        final decoration = _decoration(tester);
        expect(decoration.shape, BoxShape.circle);
        expect(decoration.color, CinemaColors.dark.scrim);
        final icon = tester.widget<Icon>(
          find.descendant(of: _chipFinder, matching: find.byType(Icon)),
        );
        expect(icon.icon, state.stateIcon, reason: '$state');
        expect(icon.color, ItemStateColors.dark.of(state).accent);
        expect(icon.size, 16);
        expect(find.text('Missing'), findsNothing);
      }
    });

    testWidgets('keeps its size whatever the text scale', (tester) async {
      await tester.pumpWidget(
        testApp(_chip(circle: true, limit: 28), textScale: 3),
      );
      expect(tester.getSize(_chipFinder), const Size(28, 28));
    });
  });

  group('tooltip', () {
    for (final (name, circle, withWord) in [
      ('pill', false, true),
      ('wordless pill', false, false),
      ('circle', true, true),
    ]) {
      testWidgets('the $name carries the word as a tooltip', (tester) async {
        await tester.pumpWidget(
          testApp(_chip(circle: circle, withWord: withWord)),
        );
        final tip = tester.widget<Tooltip>(
          find.descendant(of: _chipFinder, matching: find.byType(Tooltip)),
        );
        expect(tip.message, 'Missing');
      });
    }

    testWidgets('can be switched off', (tester) async {
      await tester.pumpWidget(testApp(_chip(tooltip: false)));
      expect(
        find.descendant(of: _chipFinder, matching: find.byType(Tooltip)),
        findsNothing,
      );
    });
  });

  group('semantics', () {
    for (final (name, circle, withWord) in [
      ('pill', false, true),
      ('wordless pill', false, false),
      ('circle', true, true),
    ]) {
      testWidgets('the $name is silent when the tile speaks the state', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          testApp(_chip(circle: circle, withWord: withWord)),
        );
        expect(find.bySemanticsLabel('Missing'), findsNothing);
        handle.dispose();
      });

      testWidgets('the $name speaks the state once when the tile does not', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          testApp(_chip(circle: circle, withWord: withWord, speaks: true)),
        );
        expect(find.bySemanticsLabel('Missing'), findsOneWidget);
        handle.dispose();
      });
    }
  });

  group('whole semantics tree', () {
    for (final (name, circle, withWord) in [
      ('pill', false, true),
      ('wordless pill', false, false),
      ('circle', true, true),
    ]) {
      testWidgets('the $name leaves no label and no tooltip in the tree '
          'when silent', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          testApp(_chip(circle: circle, withWord: withWord)),
        );
        for (final node in _tree(tester)) {
          expect(node.label, isNot(contains('Missing')), reason: name);
          expect(node.tooltip, isNot(contains('Missing')), reason: name);
          expect(node.value, isNot(contains('Missing')), reason: name);
        }
        handle.dispose();
      });

      testWidgets('the $name speaks exactly one labelled node and no tooltip '
          'when it speaks', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          testApp(_chip(circle: circle, withWord: withWord, speaks: true)),
        );
        final nodes = _tree(tester);
        expect(
          nodes.where((node) => node.label.contains('Missing')),
          hasLength(1),
          reason: name,
        );
        expect(
          nodes.where((node) => node.label == 'Missing'),
          hasLength(1),
          reason: name,
        );
        for (final node in nodes) {
          expect(node.tooltip, isNot(contains('Missing')), reason: name);
          expect(node.value, isNot(contains('Missing')), reason: name);
        }
        handle.dispose();
      });
    }
  });

  group('size', () {
    testWidgets('a wordless pill is its icon plus 4 dp each side and 3 dp '
        'above and below', (tester) async {
      await tester.pumpWidget(testApp(_chip(withWord: false)));
      expect(tester.getSize(_chipFinder), const Size(14 + 8, 14 + 6));
    });

    testWidgets('a pill with a word pads the same 4 dp and 3 dp', (
      tester,
    ) async {
      await tester.pumpWidget(testApp(_chip(limit: 300)));
      final text = tester.getSize(find.text('Missing'));
      expect(
        tester.getSize(_chipFinder),
        Size(8 + 14 + 4 + text.width, 6 + math.max(14.0, text.height)),
      );
    });

    testWidgets('the scale-down form never enlarges a short word', (
      tester,
    ) async {
      await tester.pumpWidget(
        testApp(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              child: CoverStateChip(
                state: ItemState.missing,
                word: 'Hi',
                limit: 200,
                fit: CoverStateChipFit.scaleDown,
              ),
            ),
          ),
        ),
      );
      final text = find.text('Hi');
      final laidOut = tester.getSize(text);
      final shown = tester.getBottomRight(text) - tester.getTopLeft(text);
      expect(shown.dx, closeTo(laidOut.width, 0.01));
      expect(shown.dy, closeTo(laidOut.height, 0.01));
    });
  });

  group('tap targets', () {
    testWidgets('is not a tap target, so it adds none under 48 dp', (
      tester,
    ) async {
      await tester.pumpWidget(testApp(_chip(circle: true, limit: 28)));
      expect(
        find.descendant(of: _chipFinder, matching: find.byType(InkWell)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: _chipFinder,
          matching: find.byType(GestureDetector),
        ),
        findsNothing,
      );
    });
  });

  for (final (mode, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    for (final scale in [1.0, 1.3, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('every state fits at 320 dp and ${scale * 100}% text, '
          '$mode', (tester) async {
        useScreenSize(tester, 320);
        useTextScale(tester, scale);
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            localizationsDelegates: uiLocalizationsDelegates,
            supportedLocales: UiLocalizations.supportedLocales,
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Builder(
                  builder: (context) {
                    final strings = UiLocalizations.of(context);
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final state in ItemState.values) ...[
                          CoverStateChip(
                            state: state,
                            word: state.stateLabel(strings),
                            limit: 96,
                          ),
                          CoverStateChip(
                            state: state,
                            word: state.stateLabel(strings),
                            limit: 80,
                            fit: CoverStateChipFit.scaleDown,
                          ),
                          CoverStateChip(
                            state: state,
                            word: state.stateLabel(strings),
                            limit: CoverStateChip.circleSize,
                            circle: true,
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        for (final chip in tester.widgetList<CoverStateChip>(_chipFinder)) {
          final size = tester.getSize(find.byWidget(chip));
          expect(
            size.width,
            lessThanOrEqualTo(chip.limit + 0.01),
            reason: '${chip.state}',
          );
        }
      });
    }
  }
}
