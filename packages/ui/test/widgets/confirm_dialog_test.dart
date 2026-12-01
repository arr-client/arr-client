import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'app.dart';

void main() {
  late Future<bool> answer;

  Future<void> open(
    WidgetTester tester, {
    double? textScale = 1,
    Widget? options,
    bool destructive = true,
    bool readFirst = false,
    String title = 'Delete movie?',
    String target = 'Alien (1979)',
    String consequence = 'It is removed from the server.',
  }) async {
    await tester.pumpWidget(
      testApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => answer = showConfirmDialog(
              context,
              title: title,
              target: target,
              consequence: consequence,
              confirmLabel: 'Delete movie',
              options: options,
              destructive: destructive,
              readFirst: readFirst,
            ),
            child: const Text('Open'),
          ),
        ),
        textScale: textScale,
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('names the target and the consequence', (tester) async {
    await open(tester, options: const Text('Delete files'));

    expect(find.text('Delete movie?'), findsOneWidget);
    expect(find.text('Alien (1979)'), findsOneWidget);
    expect(find.text('It is removed from the server.'), findsOneWidget);
    expect(find.text('Delete files'), findsOneWidget);
  });

  testWidgets('is true only when confirmed', (tester) async {
    await open(tester);
    await tester.tap(find.text('Delete movie'));
    await tester.pumpAndSettle();
    expect(await answer, isTrue);

    await open(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await answer, isFalse);

    await open(tester);
    await tester.tapAt(const Offset(1, 1));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(await answer, isFalse);

    await open(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(await answer, isFalse);
  });

  testWidgets('marks only a destructive confirm in the error colour', (
    tester,
  ) async {
    Color? background() => tester
        .widget<FilledButton>(find.byType(FilledButton))
        .style
        ?.backgroundColor
        ?.resolve({});

    await open(tester);
    expect(background(), ArrTheme.light().colorScheme.error);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await open(tester, destructive: false);
    expect(background(), isNull);
  });

  /// Whether all of [text] shows without any scrolling.
  void expectInSight(WidgetTester tester, String text) {
    final found = find.text(text);
    final shown = tester.getRect(
      find
          .ancestor(of: found, matching: find.byType(SingleChildScrollView))
          .first,
    );
    final rect = tester.getRect(found);
    expect(rect.top, greaterThanOrEqualTo(shown.top), reason: text);
    expect(rect.bottom, lessThanOrEqualTo(shown.bottom), reason: text);
    expect(found.hitTestable(), findsOneWidget, reason: text);
  }

  void usePhone(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('names the target in sight above a long consequence', (
    tester,
  ) async {
    usePhone(tester);
    await open(
      tester,
      textScale: 2,
      title: 'Remove?',
      target: 'Films',
      consequence: List.filled(20, 'Its saved data is deleted.').join(' '),
    );

    expectInSight(tester, 'Films');
    expect(find.text('Delete movie').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // A caller with many names gives a count as the target and the names as
  // options.
  testWidgets('keeps the consequence in sight above a long list of names', (
    tester,
  ) async {
    usePhone(tester);
    await open(
      tester,
      textScale: 2,
      title: 'Delete?',
      target: '40 titles',
      consequence: 'Gone.',
      options: Text([for (var i = 1; i <= 40; i++) 'Title $i'].join('\n')),
    );

    expectInSight(tester, '40 titles');
    expectInSight(tester, 'Gone.');
    expect(find.text('Delete movie').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  bool canConfirm(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton)).enabled;

  testWidgets('can wait until a long consequence has been in sight', (
    tester,
  ) async {
    usePhone(tester);
    final semantics = tester.ensureSemantics();
    await open(
      tester,
      textScale: 2,
      readFirst: true,
      consequence: List.filled(20, 'Its saved data is deleted.').join(' '),
      options: const Text('Delete files'),
    );

    expect(canConfirm(tester), isFalse);
    expect(
      tester.getSemantics(find.byType(FilledButton)).hint,
      'Scroll to the end of the warning first.',
    );
    await tester.tap(find.text('Delete movie'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    // Part of the way is not enough.
    final scroll = find.byType(SingleChildScrollView).first;
    await tester.drag(scroll, const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(canConfirm(tester), isFalse);

    await tester.drag(scroll, const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(canConfirm(tester), isTrue);

    // Going back up to look again does not disable it.
    await tester.drag(scroll, const Offset(0, 5000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete movie'));
    await tester.pumpAndSettle();
    expect(await answer, isTrue);
    semantics.dispose();
  });

  testWidgets('does not wait for a consequence that is in sight', (
    tester,
  ) async {
    usePhone(tester);
    await open(
      tester,
      readFirst: true,
      options: Text([for (var i = 1; i <= 40; i++) 'Title $i'].join('\n')),
    );

    expect(canConfirm(tester), isTrue);
  });

  final long = List.filled(20, 'Its saved data is deleted.').join(' ');
  final names = Text([for (var i = 1; i <= 40; i++) 'Title $i'].join('\n'));

  ScrollPosition position(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  /// The view the consequence scrolls in.
  Rect view(WidgetTester tester) =>
      tester.getRect(find.byType(SingleChildScrollView).first);

  /// Scrolls until [below] of the consequence is still under the view.
  Future<void> scrollShortOfEnd(WidgetTester tester, double below) async {
    final hidden = tester.getRect(find.text(long)).bottom - view(tester).bottom;
    position(tester).jumpTo(position(tester).pixels + hidden - below);
    await tester.pumpAndSettle();
  }

  /// Scrolls so that the end of the consequence is in the middle of the view.
  Future<void> scrollToEnd(WidgetTester tester) async {
    final past =
        view(tester).center.dy - tester.getRect(find.text(long)).bottom;
    position(tester).jumpTo(position(tester).pixels - past);
    await tester.pumpAndSettle();
  }

  testWidgets('does not take turning the screen for reading to the end', (
    tester,
  ) async {
    usePhone(tester);
    await open(
      tester,
      textScale: 2,
      readFirst: true,
      consequence: long,
      options: names,
    );
    await scrollShortOfEnd(tester, 150);
    expect(canConfirm(tester), isFalse);

    // Wider, the consequence is shorter: all of it is now above the view.
    tester.view.physicalSize = const Size(640, 360);
    await tester.pumpAndSettle();

    expect(tester.getRect(find.text(long)).bottom, lessThan(view(tester).top));
    expect(canConfirm(tester), isFalse);

    await scrollToEnd(tester);
    expect(canConfirm(tester), isTrue);
  });

  /// The text size set on the device, which a test changes while the dialog is
  /// open.
  void setDeviceText(WidgetTester tester, double scale) {
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  testWidgets('does not take smaller text for reading to the end', (
    tester,
  ) async {
    usePhone(tester);
    setDeviceText(tester, 2);
    await open(
      tester,
      textScale: null,
      readFirst: true,
      consequence: long,
      options: names,
    );
    await scrollShortOfEnd(tester, 150);

    setDeviceText(tester, 1);
    await tester.pumpAndSettle();

    expect(tester.getRect(find.text(long)).bottom, lessThan(view(tester).top));
    expect(canConfirm(tester), isFalse);

    await scrollToEnd(tester);
    expect(canConfirm(tester), isTrue);
  });

  testWidgets('sees the end that smaller text brings into view', (
    tester,
  ) async {
    usePhone(tester);
    final consequence = List.filled(6, 'Its saved data is deleted.').join(' ');
    setDeviceText(tester, 2);
    await open(
      tester,
      textScale: null,
      readFirst: true,
      consequence: consequence,
    );
    expect(canConfirm(tester), isFalse);

    setDeviceText(tester, 1);
    await tester.pumpAndSettle();

    expectInSight(tester, consequence);
    expect(canConfirm(tester), isTrue);
  });

  testWidgets('sees the end that a larger screen brings into view', (
    tester,
  ) async {
    usePhone(tester);
    await open(tester, textScale: 2, readFirst: true, consequence: long);
    expect(canConfirm(tester), isFalse);

    tester.view.physicalSize = const Size(1200, 1600);
    await tester.pumpAndSettle();

    expectInSight(tester, long);
    expect(canConfirm(tester), isTrue);
  });

  // A change of layout is told after its frame. Other things often ask for the
  // next one, so the test tells of a change while nothing else is going on.
  testWidgets('asks for a frame to look in when told of a change', (
    tester,
  ) async {
    usePhone(tester);
    await open(tester, textScale: 2, readFirst: true, consequence: long);
    expect(canConfirm(tester), isFalse);
    expect(tester.binding.hasScheduledFrame, isFalse);

    // Sent from just under the dialog's listener, past all within the dialog
    // that would ask for a frame of its own.
    final dialog = tester.element(find.byType(AlertDialog));
    ScrollMetricsNotification(
      metrics: position(tester),
      context: dialog,
    ).dispatch(dialog);

    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('works at 200% text on a small screen', (tester) async {
    useSmallScreen(tester);
    final semantics = tester.ensureSemantics();
    await open(
      tester,
      textScale: 2,
      options: CheckboxListTile(
        value: false,
        onChanged: (_) {},
        title: const Text('Delete files and exclude from import lists'),
      ),
    );

    expect(tester.takeException(), isNull);
    await expectAccessibleTargets(tester);
    await tester.tap(find.text('Delete movie'));
    await tester.pumpAndSettle();
    expect(await answer, isTrue);
    semantics.dispose();
  });
}
