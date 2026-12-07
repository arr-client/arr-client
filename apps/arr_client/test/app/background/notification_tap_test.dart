library;

import 'package:arr_client/app/background/notification_target.dart';
import 'package:arr_client/features/activity/queue/queue_details_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../fake_library.dart';
import '../navigation_test.dart' show usePhone;
import '../support.dart';
import 'support.dart';

void main() {
  group('a payload', () {
    test('that the app made is opened', () {
      for (final place in NotificationPlace.values) {
        final location = notificationLocation('a-1', place);
        expect(payloadLocation(location), location);
      }
      const item = ItemRef(
        instanceId: 'a-1',
        kind: MediaKind.episode,
        remoteId: 3,
      );
      final location = notificationLocation(
        'a-1',
        NotificationPlace.item,
        item: item,
      );
      expect(payloadLocation(location), location);
    });

    test('that names anything else is not', () {
      for (final payload in [
        '',
        '/',
        '/more/services',
        '/instances/a-1/delete?kind=movie&item=1',
        '/instances/a-1/open',
        '/instances/a-1/open/elsewhere',
        '/instances/a-1/open/home/more',
        '/instances//open/home',
        '/instances/../open/home',
        '/instances/a%2F..%2Fb/open/home',
        '/instances/a%FF/open/home',
        'instances/a-1/open/home',
        'https://example.invalid/instances/a-1/open/home',
        '//example.invalid/instances/a-1/open/home',
        ':',
        '%',
        '//[v1.é]/instances/a-1/open/home',
        '//nas:99999999999999999999/instances/a-1/open/home',
      ]) {
        expect(payloadLocation(payload), isNull, reason: payload);
      }
    });

    test('keeps the queue entry it names', () {
      final location = notificationLocation(
        'a-1',
        NotificationPlace.queue,
        queueId: 9,
      );
      expect(payloadLocation(location), location);
    });

    test('keeps nothing but the item in its query', () {
      expect(
        payloadLocation('/instances/a/open/item?kind=movie&item=1&more=1'),
        '/instances/a/open/item?kind=movie&item=1',
      );
    });
  });

  late TestApp app;
  late FakeNotifications notifications;
  late ReportingModule module;
  late String id;

  Future<void> start(
    WidgetTester tester, {
    bool enabled = true,
    String Function(String id)? launchedBy,
    List<HealthIssue> issues = const [],
  }) async {
    usePhone(tester);
    notifications = FakeNotifications();
    module = ReportingModule(
      FakeReports()..issues.addAll(issues),
      library: (context) => FakeLibrary()
        ..route = (ref) => ModuleRoute(
          instanceId: ref.instanceId,
          path: 'reporting/items/${ref.remoteId}',
          query: const {'from': 'tap'},
        ),
    );
    app = await TestApp.start(
      tester,
      modules: [module],
      notifications: notifications,
    );
    id = await app.add(module, 'Films', enabled: enabled);
    notifications.launchedBy = launchedBy?.call(id);
    await app.pump(tester);
  }

  Future<void> tap(
    WidgetTester tester,
    NotificationPlace place, {
    String? instance,
    int? item,
    int? queueId,
  }) async {
    notifications.tap(
      notificationLocation(
        instance ?? id,
        place,
        item: item == null
            ? null
            : ItemRef(
                instanceId: instance ?? id,
                kind: MediaKind.movie,
                remoteId: item,
              ),
        queueId: queueId,
      ),
    );
    await tester.pumpAndSettle();
  }

  bool isSelected(WidgetTester tester, String tab) {
    final bar = tester.widget<TabBar>(find.byType(TabBar));
    final controller = DefaultTabController.of(
      tester.element(find.byType(TabBar)),
    );
    return (bar.tabs[controller.index] as Tab).text == tab;
  }

  testWidgets('opens the item, and back returns', (tester) async {
    await start(tester);

    await tap(tester, NotificationPlace.item, item: 12);

    expect(find.text('Films item 12 tap'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('that started the app is followed', (tester) async {
    await start(
      tester,
      launchedBy: (id) => notificationLocation(
        id,
        NotificationPlace.item,
        item: ItemRef(instanceId: id, kind: MediaKind.movie, remoteId: 5),
      ),
    );

    expect(find.text('Films item 5 tap'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('about a health problem that started the app opens the page of '
      'the service, with the problem', (tester) async {
    await start(
      tester,
      issues: const [
        HealthIssue(
          source: 'Indexers',
          level: HealthLevel.warning,
          message: 'No indexers are available',
        ),
      ],
      launchedBy: (id) => notificationLocation(id, NotificationPlace.home),
    );

    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Films')),
      findsOneWidget,
    );
    expect(find.text('Health'), findsOneWidget);
    expect(find.text('No indexers are available'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('opens the tab of Activity it is about', (tester) async {
    await start(tester);

    await tap(tester, NotificationPlace.history);
    expect(isSelected(tester, 'History'), isTrue);

    await tap(tester, NotificationPlace.queue);
    expect(isSelected(tester, 'Queue'), isTrue);

    await tester.tap(find.widgetWithText(Tab, 'History'));
    await tester.pumpAndSettle();
    await tap(tester, NotificationPlace.queue);
    expect(isSelected(tester, 'Queue'), isTrue);
    await app.stop(tester);
  });

  testWidgets('about a download opens its queue entry, and back returns', (
    tester,
  ) async {
    await start(tester);

    await tap(tester, NotificationPlace.queue, queueId: 9);

    expect(find.byType(QueueDetailsScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('about a download no longer in the queue opens its entry', (
    tester,
  ) async {
    await start(tester);

    await tap(tester, NotificationPlace.queue, queueId: 99999);

    expect(find.byType(QueueDetailsScreen), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('with a queue entry that is not a number opens the Queue tab', (
    tester,
  ) async {
    await start(tester);

    notifications.tap('/instances/$id/open/queue?queue=abc');
    await tester.pumpAndSettle();

    expect(find.byType(QueueDetailsScreen), findsNothing);
    expect(isSelected(tester, 'Queue'), isTrue);
    await app.stop(tester);
  });

  for (final place in [NotificationPlace.home, NotificationPlace.requests]) {
    testWidgets('about ${place.name} opens the page of the service', (
      tester,
    ) async {
      await start(tester);

      await tap(tester, place);

      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Films')),
        findsOneWidget,
      );
      expect(find.widgetWithText(ListTile, 'Service settings'), findsOneWidget);
      await app.stop(tester);
    });
  }

  testWidgets('for a disabled instance explains', (tester) async {
    await start(tester, enabled: false);

    await tap(tester, NotificationPlace.queue);

    expect(find.textContaining('Films is disabled'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('for another profile offers to switch, then goes on', (
    tester,
  ) async {
    await start(tester);
    final away = await app.addProfile('Away');
    final other = await app.add(module, 'Cabin', profileId: away);
    await tester.pumpAndSettle();

    await tap(tester, NotificationPlace.item, instance: other, item: 3);
    expect(find.text('Cabin belongs to the profile Away.'), findsOneWidget);
    expect(await app.activeProfile, isNot(away));

    await tester.tap(find.text('Switch to Away'));
    await settle(
      tester,
      until: () => find.text('Cabin item 3 tap').evaluate().isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(find.text('Cabin item 3 tap'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('that names nothing of the app is ignored', (tester) async {
    await start(tester);

    notifications.tap('/instances/$id/delete?kind=movie&item=1');
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    await app.stop(tester);
  });
}
