library;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const emptyTextScales = [1.0, 1.15, 1.3, 1.5, 2.0, 2.5, 3.0];

const emptyThemes = [
  (Brightness.light, false),
  (Brightness.dark, false),
  (Brightness.dark, true),
];

String emptyThemeName((Brightness, bool) theme) =>
    '${theme.$1.name}${theme.$2 ? ' true black' : ''}';

Finder buttonLabelled(String label, {Finder? within}) => find.ancestor(
  of: within == null
      ? find.text(label)
      : find.descendant(of: within, matching: find.text(label)),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is FilledButton ||
        widget is OutlinedButton ||
        widget is TextButton ||
        widget is ElevatedButton,
  ),
);

void expectButtonAtLeast48(
  WidgetTester tester,
  String label, {
  Finder? within,
}) {
  final button = buttonLabelled(label, within: within);
  expect(button, findsOneWidget);
  final size = tester.getSize(button);
  expect(size.width, greaterThanOrEqualTo(48), reason: '$label is too narrow');
  expect(size.height, greaterThanOrEqualTo(48), reason: '$label is too short');
}

void expectButtonOnScreen(
  WidgetTester tester,
  String label,
  Size screen, {
  Finder? within,
}) {
  final rect = tester.getRect(buttonLabelled(label, within: within));
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(screen.width));
  expect(rect.top, greaterThanOrEqualTo(0));
  expect(rect.bottom, lessThanOrEqualTo(screen.height));
}

void expectWordsFit(WidgetTester tester, Finder words, Size screen) {
  expect(words, findsOneWidget);
  final rect = tester.getRect(words);
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(screen.width));
  final paragraph = words.evaluate().single.renderObject! as RenderParagraph;
  expect(paragraph.didExceedMaxLines, isFalse);
  final shown = paragraph.text.toPlainText(includeSemanticsLabels: false);
  for (final word in RegExp(r'\S+').allMatches(shown)) {
    for (final box in paragraph.getBoxesForSelection(
      TextSelection(baseOffset: word.start, extentOffset: word.end),
    )) {
      expect(box.right, lessThanOrEqualTo(paragraph.size.width + 0.5));
      expect(box.bottom, lessThanOrEqualTo(paragraph.size.height + 0.5));
    }
  }
}
