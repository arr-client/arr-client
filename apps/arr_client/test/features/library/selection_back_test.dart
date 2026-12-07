library;

import 'package:flutter_test/flutter_test.dart';

import '../../app/back_support.dart';
import 'manage_test.dart'
    show addServer, app, button, openSelection, start, tap;

void main() {
  testWidgets('back stays handled by the selection after a sheet closes', (
    tester,
  ) async {
    final told = recordBackHandling(tester);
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

  for (final cover in covers) {
    testWidgets('back is kept by the selection after ${cover.name} closes', (
      tester,
    ) async {
      final told = recordBackHandling(tester);
      await start(tester);
      await addServer('Films', ['Alpha', 'Beta']);
      await openSelection(tester);
      await tester.longPress(find.text('Alpha'));
      await tester.pumpAndSettle();
      expect(told.last, isTrue);

      await coverAndClose(tester, find.text('Beta'), cover);

      expect(told.last, isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.textContaining('selected'), findsNothing);
      expect(told.last, isFalse);
      await app.stop(tester);
    });
  }
}
