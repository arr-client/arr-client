library;

import 'dart:async';

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/home/home_body.dart';
import 'package:arr_client/features/settings/notifications/delivery_explanation.dart';
import 'package:core/core.dart';
import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'routes_test.dart' show item;
import 'support.dart';

class _Reads extends QueryInterceptor {
  var failing = false;

  bool Function(String statement)? only;

  Completer<void>? gate;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (failing && (only?.call(statement) ?? true)) {
      throw StateError('unreadable');
    }
    await gate?.future;
    return executor.runSelect(statement, args);
  }
}

final _shows = FakeModule(
  'shows',
  offers: {CapabilityKind.library},
  itemKind: MediaKind.series,
  category: ModuleCategory.series,
);

final _subs = FakeModule(
  'subs',
  offers: {CapabilityKind.subtitle},
  category: ModuleCategory.subtitles,
);

const _scales = [1.0, 1.5, 2.0, 2.5, 3.0];

final _message = find.textContaining('Nothing was lost');
final _retry = find.widgetWithText(FilledButton, 'Retry');

void main() {
  late _Reads reads;
  late TestApp app;
  late String films;
  late String subs;

  Future<void> start(
    WidgetTester tester, {
    bool enabled = true,
    bool open = true,
  }) async {
    useScreenSize(tester, narrowWidth);
    reads = _Reads();
    app = await TestApp.start(
      tester,
      modules: [movies, _shows, _subs],
      database: NativeDatabase.memory().interceptWith(reads),
    );
    films = await app.add(movies, 'Films', enabled: enabled);
    await app.add(_shows, 'Shows');
    subs = await app.add(_subs, 'Subs');
    if (open) await app.pump(tester);
  }

  Future<void> breakReads(WidgetTester tester) async {
    reads.failing = true;
    app.services.database.markTablesUpdated(app.services.database.allTables);
    await tester.pumpAndSettle();
  }

  Future<void> push(
    WidgetTester tester,
    String location, {
    bool Function(String statement)? only,
  }) async {
    reads.only = only;
    await breakReads(tester);
    app.services.navigator.router!.push<void>(location).ignore();
    await tester.pumpAndSettle();
  }

  Future<void> fails(WidgetTester tester, Finder recovered) async {
    expect(_message, findsOneWidget);
    expect(_retry, findsOneWidget);
    expect(find.textContaining('Restart'), findsNothing);
    expect(find.textContaining('No services'), findsNothing);
    expect(tester.takeException(), isNull);

    for (final scale in _scales) {
      useTextScale(tester, scale);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'at $scale');
      expect(_retry, findsOneWidget);
      expect(tester.getSize(_retry).height, greaterThanOrEqualTo(48));
      await expectAccessibleThroughout(tester);
    }
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    await tester.pumpAndSettle();

    final gate = reads.gate = Completer<void>();
    reads.failing = false;
    await tester.ensureVisible(_retry);
    await tester.tap(_retry);
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(_message, findsNothing);
    expect(_retry, findsNothing);

    gate.complete();
    reads.gate = null;
    await tester.pumpAndSettle();
    expect(_message, findsNothing);
    expect(_retry, findsNothing);
    expect(recovered, findsWidgets);
  }

  testWidgets('Home offers Retry when the saved services cannot be read', (
    tester,
  ) async {
    await start(tester, open: false);
    reads.failing = true;
    await app.pump(tester);

    await fails(tester, find.byType(HomeBody));
    await app.stop(tester);
  });

  testWidgets('Services offers Retry, and never says there are none', (
    tester,
  ) async {
    await start(tester);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Services'));
    await tester.pumpAndSettle();
    await breakReads(tester);

    await fails(tester, find.text('Films'));
    await app.stop(tester);
  });

  testWidgets('Profiles offers Retry when the profiles cannot be read', (
    tester,
  ) async {
    await start(tester);
    await push(tester, profilesLocation);

    await fails(tester, find.byType(ListTile));
    await app.stop(tester);
  });

  testWidgets('Notifications offers Retry when the choices cannot be read', (
    tester,
  ) async {
    await start(tester);
    await push(tester, notificationSettingsLocation);

    await fails(tester, find.byType(DeliveryExplanation));
    await app.stop(tester);
  });

  testWidgets('Notifications offers Retry when only the services fail', (
    tester,
  ) async {
    await start(tester);
    await push(
      tester,
      notificationSettingsLocation,
      only: (statement) => !statement.contains('notification_subscriptions'),
    );

    await fails(tester, find.byType(DeliveryExplanation));
    await app.stop(tester);
  });

  testWidgets('Notifications offers Retry when only the choices fail', (
    tester,
  ) async {
    await start(tester);
    await push(
      tester,
      notificationSettingsLocation,
      only: (statement) => statement.contains('notification_subscriptions'),
    );

    await fails(tester, find.byType(DeliveryExplanation));
    await app.stop(tester);
  });

  testWidgets('the service form offers Retry when it cannot be read', (
    tester,
  ) async {
    await start(tester);
    await push(tester, editInstanceLocation(films));

    await fails(tester, find.text('Name'));
    await app.stop(tester);
  });

  testWidgets('Linked services offers Retry when it cannot be read', (
    tester,
  ) async {
    await start(tester);
    await push(tester, instanceLinksLocation(subs));

    await fails(tester, find.widgetWithText(AppBar, 'Linked services'));
    await app.stop(tester);
  });

  testWidgets('a service page offers Retry when the service cannot be read', (
    tester,
  ) async {
    await start(tester, enabled: false);
    await push(tester, item(films));

    await fails(tester, find.textContaining('Films is disabled'));
    await app.stop(tester);
  });
}
