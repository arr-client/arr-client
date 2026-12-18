library;

import 'dart:ui' as ui;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../ui.dart';

const narrowWidth = 320.0;

const largestTextScale = 2.0;

void useScreenSize(WidgetTester tester, double width, [double height = 640]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void useTextScale(WidgetTester tester, double scale) {
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> scrollThrough(
  WidgetTester tester, {
  Finder? scrollable,
  int pages = 40,
}) async {
  await _positions(tester, scrollable, pages, (_) async {});
}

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
  if (!atEnd && reached < position().maxScrollExtent) {
    throw TestFailure(
      'Stopped after $pages pages, before the end of the screen '
      '(${reached.round()} of ${position().maxScrollExtent.round()} dp). '
      'Raise `pages`.',
    );
  }
}

Future<void> expectAccessible(
  WidgetTester tester, {
  bool bothThemes = true,
}) async {
  await _inBothThemes(tester, bothThemes, () => _guidelines(tester));
}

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
  final initial = tester.platformDispatcher.platformBrightness;
  final other = switch (initial) {
    Brightness.light => Brightness.dark,
    Brightness.dark => Brightness.light,
  };
  final before = _themeBrightness();
  tester.platformDispatcher.platformBrightnessTestValue = other;
  AnimatedTheme? dark;
  try {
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
    if (other != Brightness.dark) {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await _letThemeChange(tester);
    }
    if (_isTrueBlack()) return;
    dark = _appTheme(tester).widget as AnimatedTheme;
    await _showTrueBlack(tester, dark);
    await check();
  } finally {
    if (dark != null) await _showTheme(tester, dark);
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
    await _letThemeChange(tester);
  }
}

Element _appTheme(WidgetTester tester) {
  final themes = find.byType(AnimatedTheme).evaluate();
  if (themes.isEmpty) {
    throw TestFailure(
      'There is no app theme to switch to true black. Build the app with a '
      'MaterialApp, or pass `bothThemes: false` and check true black by '
      'building the app with it.',
    );
  }
  return themes.first;
}

bool _isTrueBlack() {
  final pages = find.byType(Scaffold).evaluate();
  return pages.isNotEmpty &&
      Theme.of(pages.first).colorScheme.surface == const Color(0xFF000000);
}

Future<void> _showTrueBlack(WidgetTester tester, AnimatedTheme dark) async {
  final black = ArrTheme.dark(trueBlack: true);
  await _showTheme(
    tester,
    AnimatedTheme(
      data: black,
      duration: dark.duration,
      curve: dark.curve,
      child: dark.child,
    ),
  );
}

Future<void> _showTheme(WidgetTester tester, AnimatedTheme theme) async {
  final element = _appTheme(tester);
  tester.binding.buildOwner!.buildScope(element, () => element.update(theme));
  await _letThemeChange(tester);
}

Brightness? _themeBrightness() {
  final pages = find.byType(Scaffold).evaluate();
  return pages.isEmpty ? null : Theme.of(pages.first).brightness;
}

Future<void> _letThemeChange(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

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

bool _underBar(Element element, List<Rect> bars) {
  final box = element.renderObject;
  if (box is! RenderBox || !box.attached || !box.hasSize) return false;
  final rect = box.localToGlobal(Offset.zero) & box.size;
  return bars.any((bar) => rect.overlaps(bar));
}

Future<void> _expectTextContrast(WidgetTester tester) async {
  final bars = [
    for (final bar in find.byType(AppBar).evaluate())
      tester.getRect(find.byElementPredicate((element) => element == bar)),
  ];
  for (final (large, ratio) in [(false, 4.5), (true, 3.0)]) {
    final texts = find
        .byElementPredicate(
          (element) =>
              _isText(element) &&
              !_underBar(element, bars) &&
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

Set<String> _controls(String message) => {
  for (final match in RegExp(
    'label: "([^"]*)"',
  ).allMatches(message.replaceAll(RegExp(r'\s+'), ' ')))
    match.group(1)!,
};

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
  final plain = {theme.colorScheme.onSurface, theme.iconTheme.color};
  final colour = icon.color ?? IconTheme.of(element).color;
  return colour != null && !plain.contains(colour);
}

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
  var named = false;
  icon.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is Scaffold || widget is Dialog || widget is BottomSheet) {
      return false;
    }
    if (_namesItsIcons(widget) ||
        (widget is ExcludeSemantics && widget.excluding) ||
        widget is Tooltip ||
        (widget is Semantics && _says(widget))) {
      named = true;
      return false;
    }
    return true;
  });
  if (named) return true;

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
    if (widget is ListTile) {
      beside = _hasText(ancestor, 30);
      return false;
    }
    if (widget is Chip ||
        widget is InputChip ||
        widget is ActionChip ||
        widget is FilterChip ||
        widget is ChoiceChip) {
      beside = _hasLabel(ancestor, 60);
      return false;
    }
    if (widget is InputDecorator) {
      beside = _decorationSays(widget.decoration);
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

bool _textBeside(Element row, Element below) {
  var found = false;
  row.visitChildren((child) {
    if (found || identical(child, below)) return;
    if (_hasText(child, 8)) found = true;
  });
  return found;
}

bool _decorationSays(InputDecoration decoration) =>
    (decoration.labelText ?? '').isNotEmpty ||
    (decoration.hintText ?? '').isNotEmpty ||
    (decoration.helperText ?? '').isNotEmpty ||
    decoration.label != null ||
    decoration.hint != null ||
    decoration.helper != null;

bool _hasLabel(Element parent, int depth) {
  if (parent.widget is Icon) return false;
  if (parent.widget is RichText) return true;
  if (depth == 0) return false;
  var found = false;
  parent.visitChildren((child) {
    if (!found && _hasLabel(child, depth - 1)) found = true;
  });
  return found;
}

bool _hasText(Element parent, int depth) {
  if (parent.widget is RichText) return true;
  if (depth == 0) return false;
  var found = false;
  parent.visitChildren((child) {
    if (!found && _hasText(child, depth - 1)) found = true;
  });
  return found;
}
