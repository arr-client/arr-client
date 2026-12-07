library;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void expectTextFits(Finder text) {
  expect(text, findsWidgets);
  for (final element in text.evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    final painter = TextPainter(
      text: paragraph.text,
      textDirection: paragraph.textDirection,
      textScaler: paragraph.textScaler,
      maxLines: paragraph.maxLines,
      locale: paragraph.locale,
    )..layout(maxWidth: paragraph.size.width);
    final widest = painter.computeLineMetrics().fold<double>(
      0,
      (widest, line) => line.width > widest ? line.width : widest,
    );
    painter.dispose();
    expect(
      widest,
      lessThanOrEqualTo(paragraph.size.width + 0.5),
      reason:
          'a line of "${paragraph.text.toPlainText()}" is wider than its box',
    );
  }
}
