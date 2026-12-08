library;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void expectChipLabelsFit(List<String> including) {
  final labels = find.descendant(
    of: find.byWidgetPredicate(
      (widget) =>
          widget is ChoiceChip || widget is FilterChip || widget is InputChip,
    ),
    matching: find.byType(Text),
  );
  expect([
    for (final element in labels.evaluate()) (element.widget as Text).data,
  ], containsAll(including));
  final paragraphs = find.descendant(
    of: labels,
    matching: find.byType(RichText),
  );
  expectTextFits(paragraphs);
  for (final element in paragraphs.evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final plain = paragraph.text.toPlainText();
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: '"$plain" is cut off by a line limit',
    );
    for (final box in paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: plain.length),
    )) {
      expect(
        box.bottom,
        lessThanOrEqualTo(paragraph.size.height + 0.5),
        reason: 'a line of "$plain" is below its box',
      );
    }
  }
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
