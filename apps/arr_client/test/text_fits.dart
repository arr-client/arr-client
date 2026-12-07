library;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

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
