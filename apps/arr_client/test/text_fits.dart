library;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void expectTextFits(Finder text) {
  expect(text, findsWidgets);
  for (final element in text.evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    final length = paragraph.text.toPlainText().length;
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: length),
    );
    final widest = boxes.fold<double>(
      0,
      (widest, box) => box.right > widest ? box.right : widest,
    );
    expect(
      widest,
      lessThanOrEqualTo(paragraph.size.width + 0.5),
      reason:
          'a line of "${paragraph.text.toPlainText()}" is wider than its box',
    );
  }
}
