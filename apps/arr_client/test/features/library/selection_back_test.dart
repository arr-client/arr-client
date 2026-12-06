library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'manage_test.dart'
    show addServer, app, button, openSelection, start, tap;

List<bool> _recordBackHandling(WidgetTester tester) {
  final told = <bool>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
        told.add(call.arguments as bool);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  return told;
}

void main() {
  testWidgets('back stays handled by the selection after a sheet closes', (
    tester,
  ) async {
    final told = _recordBackHandling(tester);
    await start(tester);
    await addServer('Films', ['Alpha', 'Beta']);
    await openSelection(tester);
    await tester.longPress(find.text('Alpha'));
    await tester.pumpAndSettle();
    expect(find.textContaining('selected'), findsOneWidget);
    expect(told.last, isTrue);

    await tap(tester, button('Edit'));
    expect(button('Review changes'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(button('Review changes'), findsNothing);

    expect(find.textContaining('selected'), findsOneWidget);
    expect(told.last, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.textContaining('selected'), findsNothing);
    await app.stop(tester);
  });
}
