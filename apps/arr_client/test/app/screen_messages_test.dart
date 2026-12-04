/// What a screen said goes when the user leaves it (issue 187).
library;

import 'dart:async';

import 'package:arr_client/app/background/notification_target.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'background/support.dart';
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
        appBar: AppBar(title: Text('Item screen ${parameters['itemId']}')),
        body: Builder(
          builder: (context) => Column(
            children: [
              TextButton(
                onPressed: () => unawaited(
                  context.push(
                    '/instances/${instance.instance.id}/films/items/'
                    '${parameters['itemId']}',
                  ),
                ),
                child: const Text('Open again'),
              ),
              Switch(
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
                    onGone: () {},
                  ),
                ),
              ),
            ],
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
    late TestApp app;
    late _ItemModule module;
    late String instance;

    Movie film(int id) => Movie(
      ref: ItemRef(instanceId: instance, kind: MediaKind.movie, remoteId: id),
      title: 'Film $id',
      sortTitle: 'film $id',
      monitored: true,
      state: ItemState.downloaded,
    );

    Future<void> start(
      WidgetTester tester, {
      Size size = const Size(400, 800),
      required FakeNotifications notifications,
      String Function(String instance)? launchedBy,
    }) async {
      usePhone(tester, size);
      module = _ItemModule();
      app = await TestApp.start(
        tester,
        modules: [module],
        notifications: notifications,
      );
      instance = await app.add(module, 'Films');
      module.films
        ..items = [film(1), film(2)]
        ..route = (ref) => ModuleRoute(
          instanceId: ref.instanceId,
          path: 'films/items/${ref.remoteId}',
        );
      notifications.launchedBy = launchedBy?.call(instance);
      await app.pump(tester);
    }

    Future<void> openFilm(WidgetTester tester, int id) async {
      await open(tester, 'Library');
      await tester.tap(find.text('Film $id'));
      await tester.pumpAndSettle();
      expect(find.text('Item screen $id'), findsOneWidget);
    }

    Future<void> toggle(WidgetTester tester) async {
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
    }

    testWidgets('goes when the user goes back', (tester) async {
      await start(tester, notifications: FakeNotifications());
      await openFilm(tester, 1);
      await toggle(tester);
      expect(find.byType(SnackBar), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Item screen 1'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      await app.stop(tester);
    });

    testWidgets('"no longer exists" arriving after Back is not shown', (
      tester,
    ) async {
      await start(tester, notifications: FakeNotifications());
      await openFilm(tester, 1);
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
      await start(tester, notifications: FakeNotifications());
      await openFilm(tester, 1);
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

    testWidgets('goes when the same screen pushed over itself is left', (
      tester,
    ) async {
      await start(tester, notifications: FakeNotifications());
      await openFilm(tester, 1);
      await tester.tap(find.text('Open again'));
      await tester.pumpAndSettle();
      await toggle(tester);
      expect(find.byType(SnackBar), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // The first one is still there; what the second said is not.
      expect(find.text('Item screen 1'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      await app.stop(tester);
    });

    testWidgets('goes when the screen a notification opened is left', (
      tester,
    ) async {
      final notifications = FakeNotifications();
      await start(tester, notifications: notifications);
      notifications.tap(
        notificationLocation(
          instance,
          NotificationPlace.item,
          item: film(2).ref,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Item screen 2'), findsOneWidget);
      await toggle(tester);
      expect(find.byType(SnackBar), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Item screen 2'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      await app.stop(tester);
    });

    testWidgets('goes when the screen the app was started on is left', (
      tester,
    ) async {
      final notifications = FakeNotifications();
      await start(
        tester,
        notifications: notifications,
        launchedBy: (id) => notificationLocation(
          id,
          NotificationPlace.item,
          item: ItemRef(instanceId: id, kind: MediaKind.movie, remoteId: 2),
        ),
      );
      expect(find.text('Item screen 2'), findsOneWidget);
      await toggle(tester);
      expect(find.byType(SnackBar), findsOneWidget);

      await tester.tap(find.text('Open again'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      // Left to the screen beneath, which is the one started on.
      expect(find.byType(SnackBar), findsNothing);
      await app.stop(tester);
    });

    group('beside the list', () {
      const wide = Size(1000, 700);

      testWidgets('goes when another item is chosen', (tester) async {
        await start(tester, size: wide, notifications: FakeNotifications());
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationRail),
            matching: find.text('Library'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Film 1'));
        await tester.pumpAndSettle();
        await toggle(tester);
        expect(find.byType(SnackBar), findsOneWidget);

        await tester.tap(find.text('Film 2'));
        await tester.pumpAndSettle();

        expect(find.text('Item screen 2'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        await app.stop(tester);
      });

      testWidgets('goes when the detail is closed', (tester) async {
        await start(tester, size: wide, notifications: FakeNotifications());
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationRail),
            matching: find.text('Library'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Film 1'));
        await tester.pumpAndSettle();
        await toggle(tester);
        expect(find.byType(SnackBar), findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(find.text('Item screen 1'), findsNothing);
        expect(find.byType(SnackBar), findsNothing);
        await app.stop(tester);
      });

      testWidgets('"no longer exists" arriving after another item was chosen '
          'is not shown', (tester) async {
        await start(tester, size: wide, notifications: FakeNotifications());
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationRail),
            matching: find.text('Library'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Film 1'));
        await tester.pumpAndSettle();
        module.reply = Completer();
        await tester.tap(find.byType(Switch));
        await tester.pump();

        await tester.tap(find.text('Film 2'));
        await tester.pumpAndSettle();
        module.reply!.complete();
        await tester.pumpAndSettle();

        expect(find.byType(SnackBar), findsNothing);
        await app.stop(tester);
      });
    });
  });
}
