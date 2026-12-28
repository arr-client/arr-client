import 'dart:io';
import 'dart:ui' show SemanticsAction;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import 'app.dart';

const _poster = MediaImage(type: MediaImageType.poster);

class _Loader implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) =>
      NetworkImage('http://images.invalid/${image.type.name}.png');
}

class _Counting extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

Widget _rail({
  int count = 20,
  ArtworkLoader? artwork,
  bool square = false,
  bool withReason = true,
}) => PosterRail(
  title: 'Recently added',
  itemCount: count,
  withReason: withReason,
  square: square,
  onSeeAll: () {},
  itemBuilder: (context, index, width) => PosterCard(
    kind: MediaKind.series,
    images: const [_poster],
    artwork: artwork,
    title: 'Title $index',
    detail: '2024, series',
    reason: withReason ? 'New episode tonight' : null,
    square: square,
    chip: const PosterChip(icon: Icons.check_circle, label: 'In library'),
    width: width,
    index: index,
    count: count,
    onTap: () {},
  ),
);

Widget _page(Widget body, {TextDirection? direction}) => testApp(
  direction == null
      ? SingleChildScrollView(child: body)
      : Directionality(
          textDirection: direction,
          child: SingleChildScrollView(child: body),
        ),
  textScale: null,
);

Finder get _list => find.descendant(
  of: find.byType(PosterRail),
  matching: find.byType(Scrollable),
);

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(_list).position;

Future<TestGesture> _hover(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: const Offset(1, 1));
  await tester.pump();
  await mouse.moveTo(tester.getCenter(find.byType(PosterCard).first));
  await tester.pump();
  return mouse;
}

Future<TestGesture> _hoverAt(WidgetTester tester, Finder target) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: const Offset(1, 1));
  await tester.pump();
  await mouse.moveTo(tester.getCenter(target));
  await tester.pump();
  return mouse;
}

Finder get _left => find.byTooltip('Scroll left');

Finder get _right => find.byTooltip('Scroll right');

Finder _button(Finder arrow) =>
    find.ancestor(of: arrow, matching: find.byType(IconButton));

Future<void> _focusRail(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
}

String? _focusedTitle() => FocusManager.instance.primaryFocus?.context
    ?.findAncestorWidgetOfExactType<PosterCard>()
    ?.title;

void main() {
  group('width steps', () {
    final steps = {
      320.0: 104.0,
      599.0: 104.0,
      600.0: 128.0,
      839.0: 128.0,
      840.0: 152.0,
      1199.0: 152.0,
      1200.0: 176.0,
      2400.0: 176.0,
    };
    for (final MapEntry(:key, :value) in steps.entries) {
      test('$key dp wide gives $value dp posters', () {
        expect(PosterCard.widthFor(key), value);
      });
    }

    for (final MapEntry(:key, :value) in {
      320.0: 104.0,
      700.0: 128.0,
      900.0: 152.0,
      1280.0: 176.0,
    }.entries) {
      testWidgets('a rail at $key dp draws $value dp posters', (tester) async {
        useScreenSize(tester, key, 800);
        await tester.pumpWidget(_page(_rail()));
        expect(tester.getSize(find.byType(PosterCard).first).width, value);
        final context = tester.element(find.byType(PosterRail));
        final list = tester.getSize(_list).height;
        expect(list, PosterCard.heightFor(context, width: value, reason: true));
      });
    }

    testWidgets('a square rail follows the width too', (tester) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail(square: true, withReason: false)));
      final cover = tester.getSize(find.byType(ArtworkPoster).first);
      expect(cover, const Size(176, 176));
    });

    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      for (final width in [700.0, 900.0, 1280.0]) {
        testWidgets('nothing overflows at text $scale and $width dp', (
          tester,
        ) async {
          useScreenSize(tester, width, 800);
          useTextScale(tester, scale);
          await tester.pumpWidget(_page(_rail()));
          expect(tester.takeException(), isNull);
          expectTextFits(
            find.descendant(
              of: find.byType(PosterRail),
              matching: find.byType(RichText),
            ),
          );
          final card = tester.getRect(find.byType(PosterCard).first);
          expect(card.bottom, lessThanOrEqualTo(tester.getRect(_list).bottom));
        });
      }
    }
  });

  group('drag', () {
    for (final kind in [
      PointerDeviceKind.touch,
      PointerDeviceKind.mouse,
      PointerDeviceKind.stylus,
      PointerDeviceKind.invertedStylus,
      PointerDeviceKind.trackpad,
    ]) {
      testWidgets('a ${kind.name} drag scrolls the rail', (tester) async {
        useScreenSize(tester, 1280, 800);
        await tester.pumpWidget(_page(_rail()));
        expect(_position(tester).pixels, 0);
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(PosterCard).at(3)),
          kind: kind,
        );
        await gesture.moveBy(const Offset(-120, 0));
        await gesture.moveBy(const Offset(-120, 0));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(_position(tester).pixels, greaterThan(100));
      });
    }
  });

  group('arrows', () {
    testWidgets('are not there until a pointer is over the rail', (
      tester,
    ) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      await tester.pump();
      expect(_left, findsNothing);
      expect(_right, findsNothing);
    });

    testWidgets('only the next arrow shows at the start', (tester) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      await tester.pump();
      await _hover(tester);
      expect(_left, findsNothing);
      expect(_right, findsOneWidget);
    });

    testWidgets('showing and hiding them does not rebuild the posters', (
      tester,
    ) async {
      useScreenSize(tester, 1280, 800);
      var builds = 0;
      await tester.pumpWidget(
        _page(
          PosterRail(
            title: 'Recently added',
            itemCount: 20,
            itemBuilder: (context, index, width) {
              builds++;
              return SizedBox(width: width, child: Text('Title $index'));
            },
          ),
        ),
      );
      await tester.pump();
      final before = builds;
      final mouse = await _hoverAt(tester, find.byType(PosterRail));
      expect(_right, findsOneWidget);
      await mouse.moveTo(const Offset(1, 790));
      await tester.pump();
      expect(_right, findsNothing);
      expect(builds, before);
    });

    testWidgets('go away when the pointer leaves', (tester) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      await tester.pump();
      final mouse = await _hover(tester);
      expect(_right, findsOneWidget);
      await mouse.moveTo(const Offset(1, 790));
      await tester.pump();
      expect(_right, findsNothing);
    });

    testWidgets('next scrolls about one page and brings back the previous', (
      tester,
    ) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      await tester.pump();
      await _hover(tester);
      await tester.tap(_right);
      await tester.pumpAndSettle();
      final page = _position(tester).viewportDimension;
      expect(_position(tester).pixels, moreOrLessEquals(page * 0.85));
      expect(_left, findsOneWidget);
      expect(_right, findsOneWidget);
      await tester.tap(_left);
      await tester.pumpAndSettle();
      expect(_position(tester).pixels, moreOrLessEquals(0));
      expect(_left, findsNothing);
    });

    testWidgets('the next arrow goes at the end', (tester) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      await tester.pump();
      await _hover(tester);
      _position(tester).jumpTo(_position(tester).maxScrollExtent);
      await tester.pump();
      await tester.pump();
      expect(_right, findsNothing);
      expect(_left, findsOneWidget);
    });

    testWidgets('a rail that fits has none', (tester) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail(count: 3)));
      await tester.pump();
      await _hover(tester);
      expect(_left, findsNothing);
      expect(_right, findsNothing);
    });

    testWidgets('a finger never brings them', (tester) async {
      useScreenSize(tester, 320, 640);
      await tester.pumpWidget(_page(_rail()));
      await tester.drag(_list, const Offset(-200, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Title 3').last, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(_left, findsNothing);
      expect(_right, findsNothing);
    });

    testWidgets('are at least 48 dp', (tester) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      await tester.pump();
      await _hover(tester);
      await tester.tap(_right);
      await tester.pumpAndSettle();
      for (final arrow in [_left, _right]) {
        final size = tester.getSize(_button(arrow));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
        final drawn = tester.getSize(
          find
              .descendant(of: _button(arrow), matching: find.byType(Material))
              .first,
        );
        expect(drawn.width, greaterThanOrEqualTo(48));
        expect(drawn.height, greaterThanOrEqualTo(48));
      }
    });

    testWidgets('sit in the vertical middle of the posters', (tester) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      await tester.pump();
      await _hover(tester);
      await tester.tap(_right);
      await tester.pumpAndSettle();
      final cover = tester.getRect(find.byType(ArtworkPoster).first);
      for (final arrow in [_left, _right]) {
        expect(
          tester.getCenter(_button(arrow)).dy,
          moreOrLessEquals(cover.center.dy, epsilon: 0.5),
        );
      }
    });

    testWidgets('a rail has no scrollbar of its own on a desktop', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      await tester.pump();
      await _hover(tester);
      expect(
        find.descendant(
          of: find.byType(PosterRail),
          matching: find.byType(RawScrollbar),
        ),
        findsNothing,
      );
    });

    testWidgets('are named for a screen reader', (tester) async {
      useScreenSize(tester, 1280, 800);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_page(_rail()));
      await tester.pump();
      await _hover(tester);
      await tester.tap(_right);
      await tester.pumpAndSettle();
      for (final (icon, name) in [
        (Icons.chevron_left, 'Scroll left'),
        (Icons.chevron_right, 'Scroll right'),
      ]) {
        final node = tester.getSemantics(
          find.ancestor(
            of: find.byIcon(icon),
            matching: find.byType(IconButton),
          ),
        );
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
        expect('${node.label} ${node.tooltip}', contains(name));
      }
      expect(
        find.bySemanticsLabel('Recently added, 20 titles'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('are not in the rail semantics when hidden', (tester) async {
      useScreenSize(tester, 1280, 800);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_page(_rail()));
      await tester.pump();
      expect(find.bySemanticsLabel('Scroll right'), findsNothing);
      expect(find.bySemanticsLabel('Scroll left'), findsNothing);
      handle.dispose();
    });

    testWidgets('mirror in right to left', (tester) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail(), direction: TextDirection.rtl));
      await tester.pump();
      await _hover(tester);
      expect(_right, findsNothing);
      expect(_left, findsOneWidget);
      await tester.tap(_left);
      await tester.pumpAndSettle();
      expect(_position(tester).pixels, greaterThan(100));
      expect(_right, findsOneWidget);
      expect(tester.getCenter(_left).dx, lessThan(tester.getCenter(_right).dx));
    });

    testWidgets('jump when motion is reduced', (tester) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            disableAnimations: true,
            size: Size(1280, 800),
          ),
          child: _page(_rail()),
        ),
      );
      await tester.pump();
      await _hover(tester);
      await tester.tap(_right);
      await tester.pump();
      expect(_position(tester).pixels, greaterThan(100));
    });
  });

  group('keyboard', () {
    testWidgets('focus in the rail shows the arrows', (tester) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      await _focusRail(tester);
      expect(_focusedTitle(), 'Title 0');
      expect(_right, findsOneWidget);
      expect(_left, findsNothing);
    });

    testWidgets('focus given while touching shows none', (tester) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      final inside = find
          .descendant(
            of: find.descendant(
              of: find.byType(PosterCard).first,
              matching: find.byType(InkWell),
            ),
            matching: find.byType(Column),
          )
          .first;
      Focus.of(tester.element(inside)).requestFocus();
      await tester.pump();
      expect(_focusedTitle(), 'Title 0');
      expect(FocusManager.instance.highlightMode, FocusHighlightMode.touch);
      expect(_right, findsNothing);
    });

    testWidgets('the arrows are not tab stops', (tester) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      await _focusRail(tester);
      final onArrow = <int>[];
      for (var i = 0; i < 24; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final context = FocusManager.instance.primaryFocus?.context;
        if (context?.findAncestorWidgetOfExactType<IconButton>() != null) {
          onArrow.add(i);
        }
      }
      expect(onArrow, isEmpty);
    });

    testWidgets('right and left arrow keys step from poster to poster', (
      tester,
    ) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      await _focusRail(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_focusedTitle(), 'Title 1');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_focusedTitle(), 'Title 2');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(_focusedTitle(), 'Title 1');
    });

    testWidgets('the arrow key reaches every poster of a wide rail', (
      tester,
    ) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      await _focusRail(tester);
      for (var i = 1; i < 20; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(_focusedTitle(), 'Title $i');
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_focusedTitle(), 'Title 19');
    });

    testWidgets('the rail scrolls the focused poster into view', (
      tester,
    ) async {
      useScreenSize(tester, 320, 640);
      await tester.pumpWidget(_page(_rail()));
      await _focusRail(tester);
      expect(_position(tester).pixels, 0);
      for (var i = 0; i < 6; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
      }
      expect(_focusedTitle(), 'Title 6');
      expect(_position(tester).pixels, greaterThan(0));
      final focused = find.ancestor(
        of: find.text('Title 6').last,
        matching: find.byType(PosterCard),
      );
      final rect = tester.getRect(focused);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(320));
      for (var i = 0; i < 6; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
      }
      expect(_focusedTitle(), 'Title 0');
      final back = tester.getRect(
        find.ancestor(
          of: find.text('Title 0').last,
          matching: find.byType(PosterCard),
        ),
      );
      expect(back.left, greaterThanOrEqualTo(0));
    });

    for (final reduced in [true, false]) {
      testWidgets('focus reveal ${reduced ? 'jumps' : 'glides'} when motion is '
          '${reduced ? 'reduced' : 'allowed'}', (tester) async {
        useScreenSize(tester, 320, 640);
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: reduced);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await tester.pumpWidget(_page(_rail()));
        await _focusRail(tester);
        for (var i = 0; i < 4; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.pump();
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        final first = _position(tester).pixels;
        await tester.pumpAndSettle();
        final settled = _position(tester).pixels;
        expect(settled, greaterThan(0));
        if (reduced) {
          expect(first, settled);
        } else {
          expect(first, lessThan(settled));
        }
      });
    }

    testWidgets('the rail can go while hovered and focused', (tester) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      await _focusRail(tester);
      await _hover(tester);
      expect(_right, findsOneWidget);
      await tester.pumpWidget(_page(const SizedBox()));
      final binding = FocusManager.instance;
      addTearDown(
        () => binding.highlightStrategy = FocusHighlightStrategy.automatic,
      );
      binding.highlightStrategy = FocusHighlightStrategy.alwaysTouch;
      await tester.pump();
      binding.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('a focused poster adds nothing to what is read out', (
      tester,
    ) async {
      useScreenSize(tester, 1280, 800);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_page(_rail()));
      List<String> labels() {
        final found = <String>[];
        void visit(SemanticsNode node) {
          if (!node.label.startsWith('Scroll ') &&
              !node.tooltip.startsWith('Scroll ')) {
            found.add(node.label);
          }
          node.visitChildren((child) {
            visit(child);
            return true;
          });
        }

        visit(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
        return found;
      }

      final before = labels();
      await _focusRail(tester);
      expect(find.byKey(PosterCard.focusRingKey), findsOneWidget);
      expect(labels(), before);
      handle.dispose();
    });

    testWidgets('the focused poster is found without animation too', (
      tester,
    ) async {
      useScreenSize(tester, 320, 640);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            disableAnimations: true,
            size: Size(320, 640),
          ),
          child: _page(_rail()),
        ),
      );
      await _focusRail(tester);
      for (var i = 0; i < 6; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
      }
      expect(_position(tester).pixels, greaterThan(0));
    });

    testWidgets('a focus ring shows on the focused poster only', (
      tester,
    ) async {
      useScreenSize(tester, 1280, 800);
      await tester.pumpWidget(_page(_rail()));
      expect(find.byKey(PosterCard.focusRingKey), findsNothing);
      await _focusRail(tester);
      expect(find.byKey(PosterCard.focusRingKey), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(find.byKey(PosterCard.focusRingKey), findsOneWidget);
      expect(
        find.descendant(
          of: find
              .ancestor(
                of: find.text('Title 1').last,
                matching: find.byType(PosterCard),
              )
              .first,
          matching: find.byKey(PosterCard.focusRingKey),
        ),
        findsOneWidget,
      );
    });

    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      testWidgets('the focus ring is visible in $name', (tester) async {
        useScreenSize(tester, 1280, 800);
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            localizationsDelegates: uiLocalizationsDelegates,
            supportedLocales: UiLocalizations.supportedLocales,
            home: Scaffold(body: SingleChildScrollView(child: _rail())),
          ),
        );
        await _focusRail(tester);
        final ring = tester.widget<DecoratedBox>(
          find.byKey(PosterCard.focusRingKey),
        );
        final border = (ring.decoration as BoxDecoration).border! as Border;
        expect(border.top.width, greaterThanOrEqualTo(3));
        final canvas = theme.scaffoldBackgroundColor;
        final a = border.top.color.computeLuminance();
        final b = canvas.computeLuminance();
        final ratio =
            (a > b ? a + 0.05 : b + 0.05) / (a > b ? b + 0.05 : a + 0.05);
        expect(ratio, greaterThanOrEqualTo(3));
      });
    }
  });

  group('large text', () {
    for (var step = 0; step <= 8; step++) {
      final scale = 1.0 + step * 0.25;
      testWidgets('at 320 dp, text $scale, with the arrows showing', (
        tester,
      ) async {
        useScreenSize(tester, 320, 800);
        useTextScale(tester, scale);
        await tester.pumpWidget(_page(_rail()));
        await tester.pump();
        await _hover(tester);
        expect(_right, findsOneWidget);
        expectTextFits(
          find.descendant(
            of: find.byType(PosterRail),
            matching: find.byType(RichText),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(
          tester.getRect(find.byType(PosterCard).first).bottom,
          lessThanOrEqualTo(tester.getRect(_list).bottom),
        );
        await expectAccessible(tester);
        expect(tester.takeException(), isNull);
      });

      for (final (name, theme) in [
        ('light', ArrTheme.light()),
        ('dark', ArrTheme.dark()),
        ('true black', ArrTheme.dark(trueBlack: true)),
      ]) {
        testWidgets('at 320 dp, text $scale, $name, text fits', (tester) async {
          useScreenSize(tester, 320, 800);
          useTextScale(tester, scale);
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              localizationsDelegates: uiLocalizationsDelegates,
              supportedLocales: UiLocalizations.supportedLocales,
              home: Scaffold(body: SingleChildScrollView(child: _rail())),
            ),
          );
          await tester.pump();
          await _hover(tester);
          expectTextFits(
            find.descendant(
              of: find.byType(PosterRail),
              matching: find.byType(RichText),
            ),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('artwork off', () {
    testWidgets('no image is requested, wide and with the pointer over it', (
      tester,
    ) async {
      final counter = _Counting();
      await HttpOverrides.runWithHttpOverrides(() async {
        useScreenSize(tester, 1280, 800);
        await tester.pumpWidget(_page(_rail()));
        await _hover(tester);
        await tester.tap(_right);
        await tester.pumpAndSettle();
        expect(find.byType(Image), findsNothing);
        expect(counter.clients, 0);
      }, counter);
    });

    testWidgets('the counter does see a picture that is asked for', (
      tester,
    ) async {
      final counter = _Counting();
      await HttpOverrides.runWithHttpOverrides(() async {
        useScreenSize(tester, 1280, 800);
        await tester.runAsync(() async {
          await tester.pumpWidget(_page(_rail(artwork: _Loader())));
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pump();
        expect(find.byType(Image), findsWidgets);
        expect(counter.clients, greaterThan(0));
      }, counter);
      tester.takeException();
    });
  });
}
