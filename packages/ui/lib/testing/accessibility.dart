/// Accessibility checks for screens in widget tests (FR-075, SC-011).
///
/// They take widgets and a [WidgetTester], never a module's fakes, so any
/// package's tests can use them. They check what a widget test can: layout at
/// 200% text, targets of 48 dp, labels, contrast, and meaning that colour
/// alone would carry, in the light and the dark theme and at every scroll
/// position of a screen. They do not replace TalkBack on a device (reading
/// order, focus after a dialog). The limits of the text contrast check are
/// listed at `_expectTextContrast`.
library;

import 'dart:ui' as ui;

import 'package:flutter/semantics.dart';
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
/// out and an overflow fails the test, then back to the top.
///
/// It checks nothing but layout; [expectAccessibleThroughout] checks the rest
/// at every position.
Future<void> scrollThrough(
  WidgetTester tester, {
  Finder? scrollable,
  int pages = 40,
}) async {
  await _positions(tester, scrollable, pages, (_) async {});
}

/// Calls [check] at the top of the scrollable, and after each drag of about a
/// third of the window until the end, then returns to where it was. Fails if
/// [pages] drags do not reach the end.
Future<void> _positions(
  WidgetTester tester,
  Finder? scrollable,
  int pages,
  Future<void> Function(Finder? target) check,
) async {
  if (find.byType(Scrollable).evaluate().isEmpty) {
    await check(null);
    return;
  }
  final target = scrollable ?? find.byType(Scrollable).last;
  ScrollPosition position() => tester.state<ScrollableState>(target).position;
  final start = position().pixels;
  position().jumpTo(position().minScrollExtent);
  await tester.pumpAndSettle();
  var atEnd = false;
  for (var page = 0; page < pages; page++) {
    await check(target);
    final before = position().pixels;
    await tester.drag(target, const Offset(0, -250));
    await tester.pumpAndSettle();
    if (position().pixels == before) {
      atEnd = true;
      break;
    }
  }
  await check(target);
  final reached = position().pixels;
  position().jumpTo(start);
  await tester.pumpAndSettle();
  // What is beyond was not looked at, which must not pass for having looked.
  if (!atEnd && reached < position().maxScrollExtent) {
    throw TestFailure(
      'Stopped after $pages pages, before the end of the screen '
      '(${reached.round()} of ${position().maxScrollExtent.round()} dp). '
      'Raise `pages`.',
    );
  }
}

/// Fails unless what is on screen has no layout error, every control has a
/// label and a target of 48 dp, every text has the contrast Android asks for,
/// and no icon carries a meaning by colour alone.
///
/// With [bothThemes] the other theme is checked too, as the app follows the
/// platform's brightness unless told otherwise. The test must hold
/// [WidgetTester.ensureSemantics] while it runs.
Future<void> expectAccessible(
  WidgetTester tester, {
  bool bothThemes = true,
}) async {
  await _inBothThemes(tester, bothThemes, () => _guidelines(tester));
}

/// [expectAccessible] at every scroll position of the screen in front (or of
/// [scrollable]), so that nothing scrolled past is left unchecked: at the top,
/// after every drag of 250 dp, and at the end. It fails if [pages] drags do not
/// reach the end.
Future<void> expectAccessibleThroughout(
  WidgetTester tester, {
  Finder? scrollable,
  bool bothThemes = true,
  int pages = 40,
}) async {
  await _inBothThemes(
    tester,
    bothThemes,
    () => _positions(tester, scrollable, pages, (_) => _guidelines(tester)),
  );
}

Future<void> _inBothThemes(
  WidgetTester tester,
  bool bothThemes,
  Future<void> Function() check,
) async {
  await check();
  if (!bothThemes) return;
  final other = switch (tester.platformDispatcher.platformBrightness) {
    Brightness.light => Brightness.dark,
    Brightness.dark => Brightness.light,
  };
  final before = _themeBrightness();
  tester.platformDispatcher.platformBrightnessTestValue = other;
  try {
    // Not settled: a screen may animate for as long as it is open.
    await _letThemeChange(tester);
    final after = _themeBrightness();
    if (before != null && before == after) {
      throw TestFailure(
        'The theme is $after in both runs: the app does not follow the '
        "platform's brightness here (a forced theme mode, or no dark theme). "
        'Give the app a dark theme, or pass `bothThemes: false` and check the '
        'other theme by building the app with it.',
      );
    }
    await check();
  } finally {
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
    await _letThemeChange(tester);
  }
}

/// The brightness of the theme of the first page on screen, if there is one.
Brightness? _themeBrightness() {
  final pages = find.byType(Scaffold).evaluate();
  return pages.isEmpty ? null : Theme.of(pages.first).brightness;
}

/// Lets the theme change, and what animates with it, finish.
Future<void> _letThemeChange(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// What every check looks at, as the screen is.
///
/// A control that is partly scrolled out of sight is as small as what shows
/// of it, and Flutter's tap target guideline only looks away from it in some
/// scroll views. So a control that fails for its size counts only if the
/// widget itself, not only what shows of it, is under 48 dp.
///
/// A control without a label fails the label guideline in any case.
Future<void> _guidelines(WidgetTester tester) async {
  expect(tester.takeException(), isNull, reason: 'layout or build error');
  _expectTargetsBigEnough(tester);
  try {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  } on TestFailure catch (failure) {
    if (await _reallySmall(tester, failure.message!)) rethrow;
  }
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  await _expectTextContrast(tester);
  expectColourNotAlone(tester);
}

/// Fails for a text whose colour is too close to what is behind it.
///
/// Flutter's [textContrastGuideline] goes by semantics nodes and skips the
/// ones merged into a parent, as every text of a list tile or a card is, and
/// looks for a text that says exactly what the node says, which a merged
/// label never does. A grey text in a row was therefore never measured. This
/// measures every text on screen that can be hit, from the pixels it is drawn
/// on, as Android asks: 4.5 to 1, and 3 to 1 for large text (18 or bold 14).
///
/// Its limits, all but the last on the strict side unless said:
///  - Size is the style's, not scaled by the text scale, so text that is large
///    only after scaling is held to 4.5 to 1. Only [FontWeight.bold] (w700)
///    counts as bold; w600 and w800 are held to 4.5 to 1.
///  - A [Text.rich] with mixed sizes or weights is classed by its base style,
///    one class for the whole text.
///  - A text covered by another widget, or under an IgnorePointer, cannot be
///    hit and is not measured (lax). The repo has no IgnorePointer in its lib
///    code today.
///  - Every text under a disabled [ListTile] or [ButtonStyleButton] is exempt,
///    not only its label (lax).
Future<void> _expectTextContrast(WidgetTester tester) async {
  for (final (large, ratio) in [(false, 4.5), (true, 3.0)]) {
    final texts = find
        .byElementPredicate(
          (element) =>
              _isText(element) &&
              !_isDisabled(element) &&
              _isLarge(element) == large,
          description: 'text, ${large ? 'large' : 'normal'}',
        )
        .hitTestable();
    await expectLater(
      tester,
      meetsGuideline(
        CustomMinimumContrastGuideline(finder: texts, minimumRatio: ratio),
      ),
    );
  }
}

bool _isText(Element element) =>
    element.widget is Text || element.widget is EditableText;

/// Whether the text is in a control that is switched off, which Android does
/// not ask contrast of (and which Flutter's own guideline skips too).
bool _isDisabled(Element element) {
  var disabled = false;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if ((widget is ListTile && !widget.enabled) ||
        (widget is ButtonStyleButton && !widget.enabled)) {
      disabled = true;
      return false;
    }
    return widget is! Scaffold;
  });
  return disabled;
}

/// Whether the text counts as large to the contrast rule.
bool _isLarge(Element element) {
  final widget = element.widget;
  final TextStyle style;
  if (widget is Text) {
    final given = widget.style;
    final base = DefaultTextStyle.of(element).style;
    style = given == null || given.inherit ? base.merge(given) : given;
  } else {
    style = (widget as EditableText).style;
  }
  final size = style.fontSize ?? 12;
  final bold = style.fontWeight == FontWeight.bold;
  return size >= 18 || (bold && size >= 14);
}

/// Fails for a labelled control whose widget is under 48 dp either way.
///
/// Flutter's guideline looks away from a control that touches the edge of the
/// window or of a scrolling list, which an edge-to-edge row does: a row 20 dp
/// high and as wide as the screen passes it. So the size of the widget is
/// checked here, where its semantics node says it can be tapped. Of the widgets
/// that carry the label (a button's text does too) the biggest counts, and a
/// target bigger than it looks is not told apart.
void _expectTargetsBigEnough(WidgetTester tester) {
  final small = <String>[];
  void visit(SemanticsNode node) {
    node.visitChildren((child) {
      visit(child);
      return true;
    });
    if (node.isMergedIntoParent || node.label.trim().isEmpty) return;
    final data = node.getSemanticsData();
    if (!data.hasAction(ui.SemanticsAction.tap) &&
        !data.hasAction(ui.SemanticsAction.longPress)) {
      return;
    }
    if (data.flagsCollection.isHidden || data.flagsCollection.isLink) return;
    final found = find.bySemanticsLabel(_exactly(node.label)).evaluate();
    if (found.isEmpty) return;
    final fits = found.any((element) {
      final size = element.size;
      return size != null && size.width >= 48 && size.height >= 48;
    });
    if (!fits) small.add('"${node.label}" is ${found.first.size}');
  }

  for (final view in tester.binding.renderViews) {
    final root = view.owner!.semanticsOwner!.rootSemanticsNode;
    if (root != null) visit(root);
  }
  expect(small, isEmpty, reason: 'controls under 48 x 48 dp');
}

RegExp _exactly(String label) {
  final words = label.trim().split(RegExp(r'\s+')).map(RegExp.escape);
  return RegExp('^${words.join(r'\s+')}\$');
}

/// Whether the widget of each control a failure names is itself under 48 dp.
Future<bool> _reallySmall(WidgetTester tester, String message) async {
  final labels = _controls(message);
  if (labels.isEmpty) return true;
  for (final label in labels) {
    final found = find.bySemanticsLabel(
      RegExp(
        label.replaceAll(r'\n', ' ').split(' ').map(RegExp.escape).join(r'\s+'),
      ),
    );
    if (found.evaluate().isEmpty) return true;
    final size = tester.getSize(found.first);
    if (size.width < 48 || size.height < 48) return true;
  }
  return false;
}

/// The labels of the controls a failure names.
Set<String> _controls(String message) => {
  for (final match in RegExp(
    'label: "([^"]*)"',
  ).allMatches(message.replaceAll(RegExp(r'\s+'), ' ')))
    match.group(1)!,
};

/// Fails if an icon that is coloured to mean something stands without a word.
///
/// An icon is coloured when its own colour, or the one its [IconTheme] gives
/// it, is not what the theme gives every icon. It is named when
///  - it is decoration (inside [ExcludeSemantics]), or has a label of its own,
///    or
///  - a tooltip or a [Semantics] with a label is around it (the label is then
///    read for it), or it is in a Material navigation bar, rail, drawer or tab
///    bar, dropdown or drag handle, which name their icons, or
///  - the row, wrap, chip or tile it is directly in has a text next to it:
///    in another of the row's children, a few widgets down at most. A row
///    further out does not count.
void expectColourNotAlone(WidgetTester tester) {
  final alone = <String>[];
  for (final element in find.byType(Icon).evaluate()) {
    final icon = element.widget as Icon;
    if (icon.semanticLabel != null || !_isColoured(element, icon)) continue;
    if (!_isNamed(element)) {
      alone.add('${icon.icon} at ${element.renderObject}');
    }
  }
  expect(alone, isEmpty, reason: 'icons whose colour is the only meaning');
}

bool _isColoured(Element element, Icon icon) {
  final theme = Theme.of(element);
  // What the theme gives every icon is not a meaning.
  final plain = {theme.colorScheme.onSurface, theme.iconTheme.color};
  final colour = icon.color ?? IconTheme.of(element).color;
  return colour != null && !plain.contains(colour);
}

/// Material's own components that take the label of a destination, a field or
/// a row for the icon in them.
bool _namesItsIcons(Widget widget) =>
    widget is NavigationBar ||
    widget is NavigationRail ||
    widget is NavigationDrawer ||
    widget is BottomNavigationBar ||
    widget is TabBar ||
    widget is DropdownButton ||
    widget is DropdownMenu ||
    widget is ReorderableDragStartListener;

bool _isNamed(Element icon) {
  // A name of the whole thing the icon is part of, anywhere out to the page.
  var named = false;
  icon.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    // The page, dialog or sheet is the limit of what can name an icon.
    if (widget is Scaffold || widget is Dialog || widget is BottomSheet) {
      return false;
    }
    if (_namesItsIcons(widget) ||
        // Decoration is declared, and is not read out.
        (widget is ExcludeSemantics && widget.excluding) ||
        widget is Tooltip ||
        (widget is Semantics && _says(widget))) {
      named = true;
      return false;
    }
    return true;
  });
  if (named) return true;

  // Or a text next to it, in the closest row or tile and no further out.
  var below = icon;
  var beside = false;
  icon.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is Scaffold || widget is Dialog || widget is BottomSheet) {
      return false;
    }
    if (widget is Row || widget is Wrap) {
      beside = _textBeside(ancestor, below);
      return false;
    }
    if (widget is ListTile ||
        widget is Chip ||
        widget is InputChip ||
        widget is ActionChip) {
      beside = _hasText(ancestor, 30);
      return false;
    }
    below = ancestor;
    return true;
  });
  return beside;
}

bool _says(Semantics widget) =>
    (widget.properties.label ?? '').isNotEmpty ||
    (widget.properties.tooltip ?? '').isNotEmpty;

/// Whether a child of [row] other than the one holding the icon, [below],
/// is or directly holds a text.
bool _textBeside(Element row, Element below) {
  var found = false;
  row.visitChildren((child) {
    if (found || identical(child, below)) return;
    if (_hasText(child, 8)) found = true;
  });
  return found;
}

/// Whether there is a text in [parent], within [depth] levels.
bool _hasText(Element parent, int depth) {
  if (parent.widget is RichText) return true;
  if (depth == 0) return false;
  var found = false;
  parent.visitChildren((child) {
    if (!found && _hasText(child, depth - 1)) found = true;
  });
  return found;
}
