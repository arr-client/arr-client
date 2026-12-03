/// Accessibility checks for screens in widget tests (FR-075, SC-011).
///
/// They take widgets and a [WidgetTester], never a module's fakes, so any
/// package's tests can use them. They check what a widget test can: layout at
/// 200% text, targets of 48 dp, labels, contrast, and meaning that colour
/// alone would carry. They do not replace TalkBack on a device (reading
/// order, focus after a dialog).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The width of the narrowest phone the app supports, in dp.
const narrowWidth = 320.0;

/// The text scale of the largest Android setting.
const largestTextScale = 2.0;

/// Makes the test's window [width] by [height] dp, with one pixel to the dp,
/// until the test ends.
void useScreenSize(WidgetTester tester, double width, [double height = 640]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Makes the platform's text scale [scale] until the test ends.
void useTextScale(WidgetTester tester, double scale) {
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Scrolls the screen in front from top to bottom, so that everything is laid
/// out and an overflow fails the test.
///
/// [scrollable] defaults to the last one in the tree, which is the screen in
/// front. Screens that do not scroll are left as they are.
Future<void> scrollThrough(
  WidgetTester tester, {
  Finder? scrollable,
  int pages = 40,
}) async {
  if (find.byType(Scrollable).evaluate().isEmpty) return;
  final target = scrollable ?? find.byType(Scrollable).last;
  for (var page = 0; page < pages; page++) {
    final before = tester.state<ScrollableState>(target).position.pixels;
    await tester.drag(target, const Offset(0, -300));
    await tester.pumpAndSettle();
    if (tester.state<ScrollableState>(target).position.pixels == before) {
      break;
    }
  }
}

/// Fails unless what is on screen has no layout error, every control has a
/// label and a target of 48 dp, every text has the contrast Android asks for,
/// and no icon carries a meaning by colour alone.
///
/// The test must hold [WidgetTester.ensureSemantics] while it runs.
Future<void> expectAccessible(WidgetTester tester) async {
  expect(tester.takeException(), isNull, reason: 'layout or build error');
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  expectColourNotAlone(tester);
}

/// Fails if an icon that is coloured to mean something stands without a word:
/// it needs a label of its own, or a text beside it in the same row or tile,
/// or a tooltip or a label around it.
void expectColourNotAlone(WidgetTester tester) {
  final alone = <String>[];
  for (final element in find.byType(Icon).evaluate()) {
    final icon = element.widget as Icon;
    if (icon.color == null || icon.semanticLabel != null) continue;
    var named = false;
    element.visitAncestorElements((ancestor) {
      final widget = ancestor.widget;
      // The page, dialog or sheet is the limit of what can name an icon.
      if (widget is Scaffold || widget is Dialog || widget is BottomSheet) {
        return false;
      }
      // Decoration is declared, and is not read out.
      if (widget is ExcludeSemantics && widget.excluding) {
        named = true;
        return false;
      }
      if (widget is Tooltip || (widget is Semantics && _says(widget))) {
        named = true;
        return false;
      }
      if (widget is Row ||
          widget is Wrap ||
          widget is ListTile ||
          widget is Chip ||
          widget is InputChip ||
          widget is ActionChip) {
        named = _hasText(ancestor);
        return !named;
      }
      return true;
    });
    if (!named) alone.add('${icon.icon} at ${element.renderObject}');
  }
  expect(alone, isEmpty, reason: 'icons whose colour is the only meaning');
}

bool _says(Semantics widget) =>
    (widget.properties.label ?? '').isNotEmpty ||
    (widget.properties.tooltip ?? '').isNotEmpty;

bool _hasText(Element parent) {
  var found = false;
  void visit(Element element) {
    if (found) return;
    if (element.widget is RichText) {
      found = true;
      return;
    }
    element.visitChildren(visit);
  }

  parent.visitChildren(visit);
  return found;
}
