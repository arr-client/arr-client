/// What a screen said goes when the user leaves it (issue 187).
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'fake_library.dart';
import 'navigation_test.dart' show open, usePhone;
import 'support.dart';

/// A service whose item screen has one switch, which the server answers with
/// [answer], once [reply] completes if that is set.
class _ItemModule extends FakeModule {
  _ItemModule() : super('films', offers: {CapabilityKind.library});

  /// What the server answers to the switch; null accepts it.
  ServiceFailure? answer = const NotFound();

  Completer<void>? reply;

  final films = FakeLibrary();

  @override
  T? capability<T extends Capability>(InstanceContext context) =>
      T == LibraryProvider ? films as T : super.capability<T>(context);

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: 'films/items/:itemId',
      builder: (context, instance, parameters) => Scaffold(
        appBar: AppBar(title: const Text('Item screen')),
        body: Builder(
          builder: (context) => Switch(
            value: true,
            onChanged: (_) => unawaited(
              runAction<void>(
                context,
                action: () async {
                  await reply?.future;
                  final failure = answer;
                  return failure == null ? const Ok(null) : Err(failure);
                },
                acceptedMessage: 'Saved',
                onRefresh: () {},
              ),
            ),
          ),
        ),
      ),
    ),
  ];
}

void main() {
  void fail(WidgetTester tester) {
    ScaffoldMessenger.of(tester.element(find.byType(NavigationBar)))
        .showSnackBar(
          const SnackBar(
            content: Text('This item no longer exists on the server.'),
            persist: true,
            showCloseIcon: true,
          ),
        );
  }

  Future<TestApp> start(WidgetTester tester) async {
    usePhone(tester);
    final app = await TestApp.start(tester);
    await app.add(movies, 'Films');
    await app.pump(tester);
    return app;
  }

  testWidgets('a message stays on its page and goes with it', (tester) async {
    final app = await start(tester);
    await open(tester, 'More');
    await tester.tap(find.text('Services'));
    await tester.pumpAndSettle();

    fail(tester);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
    await app.stop(tester);
  });

  testWidgets('a message goes when another tab is chosen', (tester) async {
    final app = await start(tester);
    fail(tester);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);

    await open(tester, 'More');

    expect(find.byType(SnackBar), findsNothing);
    await app.stop(tester);
  });

  testWidgets('a message goes when the profile is switched', (tester) async {
    final app = await start(tester);
    final other = await app.addProfile('Other');
    fail(tester);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);

    await app.services.registry.switchTo(other);
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
    await app.stop(tester);
  });

  testWidgets('what the app says as it closes a screen stays', (tester) async {
    final app = await start(tester);
    await open(tester, 'More');
    await tester.tap(find.text('Services'));
    await tester.pumpAndSettle();

    // The failure is first, so that the lasting message waits behind it: only
    // clearing the failure and keeping the other lets this one be seen.
    fail(tester);
    await tester.pump();
    showLastingSnackBar(
      ScaffoldMessenger.of(tester.element(find.byType(NavigationBar))),
      const SnackBar(content: Text('Service saved')),
    );
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(
      find.text('This item no longer exists on the server.'),
      findsNothing,
    );
    expect(find.text('Service saved'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('a failure shown as the page is left is not cleared', (
    tester,
  ) async {
    final app = await start(tester);
    await open(tester, 'More');
    await tester.tap(find.text('Services'));
    await tester.pumpAndSettle();

    await tester.pageBack();
    // Before the next frame: the page has been left, and this is about what
    // follows.
    fail(tester);
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsOneWidget);
    await app.stop(tester);
  });

  group('a message of the item screen', () {
    Future<(TestApp, _ItemModule)> openItem(WidgetTester tester) async {
      usePhone(tester);
      final module = _ItemModule();
      final app = await TestApp.start(tester, modules: [module]);
      final id = await app.add(module, 'Films');
      module.films
        ..items = [
          Movie(
            ref: ItemRef(instanceId: id, kind: MediaKind.movie, remoteId: 1),
            title: 'Film 1',
            sortTitle: 'film 1',
            monitored: true,
            state: ItemState.downloaded,
          ),
        ]
        ..route = (ref) => ModuleRoute(
          instanceId: ref.instanceId,
          path: 'films/items/${ref.remoteId}',
        );
      await app.pump(tester);
      await open(tester, 'Library');
      await tester.tap(find.text('Film 1'));
      await tester.pumpAndSettle();
      expect(find.text('Item screen'), findsOneWidget);
      return (app, module);
    }

    testWidgets('goes when the user goes back', (tester) async {
      final (app, _) = await openItem(tester);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Item screen'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      await app.stop(tester);
    });

    testWidgets('"no longer exists" arriving after Back is not shown', (
      tester,
    ) async {
      final (app, module) = await openItem(tester);
      module.reply = Completer();
      await tester.tap(find.byType(Switch));
      await tester.pump();

      await tester.pageBack();
      await tester.pumpAndSettle();
      module.reply!.complete();
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsNothing);
      await app.stop(tester);
    });

    testWidgets('a failure arriving after Back is still shown', (tester) async {
      final (app, module) = await openItem(tester);
      module
        ..answer = const ServerError(statusCode: 500)
        ..reply = Completer();
      await tester.tap(find.byType(Switch));
      await tester.pump();

      await tester.pageBack();
      await tester.pumpAndSettle();
      module.reply!.complete();
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
      await app.stop(tester);
    });
  });
}
