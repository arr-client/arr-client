import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

/// Tells [screen] whenever the navigator shows another page, as the router does
/// in the app.
class _Leaving extends NavigatorObserver {
  _Leaving(this.screen);
  final ValueNotifier<int> screen;

  void _changed() => screen.value++;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _changed();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _changed();
}

void main() {
  late ValueNotifier<int> screen;
  late Completer<Result<void, ServiceFailure>> server;

  setUp(() => screen = ValueNotifier(0));

  Widget app(Widget home) => MaterialApp(
    theme: ArrTheme.light(),
    localizationsDelegates: uiLocalizationsDelegates,
    supportedLocales: UiLocalizations.supportedLocales,
    navigatorObservers: [_Leaving(screen)],
    builder: (context, child) => ScreenMessages(
      screen: () => screen.value,
      changes: screen,
      child: child!,
    ),
    home: home,
  );

  /// A page that sends a change when its button is pressed.
  Widget page() => Scaffold(
    appBar: AppBar(title: const Text('Series')),
    body: Builder(
      builder: (context) => Column(
        children: [
          TextButton(
            onPressed: () => runAction<void>(
              context,
              action: () => server.future,
              acceptedMessage: 'Done',
              onRefresh: () {},
              onGone: () {},
            ),
            child: const Text('Monitor'),
          ),
          // For which NotFound need not mean that the item is gone.
          TextButton(
            onPressed: () => runAction<void>(
              context,
              action: () => server.future,
              acceptedMessage: 'Done',
              onRefresh: () {},
            ),
            child: const Text('Bulk'),
          ),
          TextButton(
            onPressed: () => showLastingSnackBar(
              ScaffoldMessenger.of(context),
              const SnackBar(content: Text('Service saved')),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );

  Widget list() => Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () =>
            Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => page())),
        child: const Text('Open'),
      ),
    ),
  );

  Future<void> send(
    WidgetTester tester,
    Result<void, ServiceFailure> result,
  ) async {
    server = Completer();
    await tester.tap(find.text('Monitor'));
    await tester.pump();
    server.complete(result);
    await tester.pumpAndSettle();
  }

  const gone = Err<void, ServiceFailure>(NotFound());

  testWidgets('a failure goes with the page that showed it', (tester) async {
    await tester.pumpWidget(app(list()));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await send(tester, gone);
    expect(find.byType(SnackBar), findsOneWidget);

    Navigator.of(tester.element(find.text('Series'))).pop();
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('a failure goes when another tab is chosen', (tester) async {
    await tester.pumpWidget(app(page()));
    await send(tester, gone);
    expect(find.byType(SnackBar), findsOneWidget);

    screen.value++;
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a failure that arrives after leaving is still shown', (
    tester,
  ) async {
    await tester.pumpWidget(app(list()));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    server = Completer();
    await tester.tap(find.text('Monitor'));
    await tester.pump();
    Navigator.of(tester.element(find.text('Series'))).pop();
    await tester.pumpAndSettle();

    server.complete(
      const Err<void, ServiceFailure>(ServerError(statusCode: 500)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('"no longer exists" that arrives after leaving is not shown', (
    tester,
  ) async {
    await tester.pumpWidget(app(list()));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    server = Completer();
    await tester.tap(find.text('Monitor'));
    await tester.pump();
    Navigator.of(tester.element(find.text('Series'))).pop();
    await tester.pumpAndSettle();

    server.complete(gone);
    await tester.pumpAndSettle();

    // It is about the page the user has left, not the one they are on.
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('a "not found" that may not mean gone is shown after leaving', (
    tester,
  ) async {
    await tester.pumpWidget(app(list()));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    server = Completer();
    await tester.tap(find.text('Bulk'));
    await tester.pump();
    Navigator.of(tester.element(find.text('Series'))).pop();
    await tester.pumpAndSettle();

    server.complete(gone);
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('what the app says after closing a screen stays', (tester) async {
    await tester.pumpWidget(app(page()));
    await send(tester, gone);
    await tester.tap(find.text('Save'));
    await tester.pump();

    screen.value++;
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(
      find.text('This item no longer exists on the server.'),
      findsNothing,
    );
    expect(find.text('Service saved'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('a later outcome is not held back by a cleared failure', (
    tester,
  ) async {
    await tester.pumpWidget(app(page()));
    await send(tester, gone);
    screen.value++;
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);

    server = Completer();
    await tester.tap(find.text('Monitor'));
    await tester.pump();
    server.complete(const Ok(null));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('a failure shown as the screen changes is not cleared', (
    tester,
  ) async {
    await tester.pumpWidget(app(page()));

    screen.value++;
    // Before the next frame.
    server = Completer();
    await tester.tap(find.text('Monitor'));
    server.complete(gone);
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('a change told while building clears after the frame', (
    tester,
  ) async {
    final rebuild = ValueNotifier(0);
    var told = false;
    await tester.pumpWidget(
      app(
        ValueListenableBuilder<int>(
          valueListenable: rebuild,
          builder: (context, _, _) => Builder(
            builder: (context) {
              // As a change of profile is told, by the build of a screen.
              if (rebuild.value > 0 && !told) {
                told = true;
                screen.value++;
              }
              return page();
            },
          ),
        ),
      ),
    );
    // A kept message is shown again by the clear, which changes the messenger.
    server = Completer();
    await tester.tap(find.text('Monitor'));
    await tester.pump();
    server.complete(gone);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Save'));
    await tester.pump();

    rebuild.value++;
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(told, isTrue);
    expect(tester.takeException(), isNull);
    expect(
      find.text('This item no longer exists on the server.'),
      findsNothing,
    );
    expect(find.text('Service saved'), findsOneWidget);
  });
}
