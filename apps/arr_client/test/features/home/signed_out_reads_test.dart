library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../activity/queue/support.dart' show entry;
import 'service_tiles_test.dart' show inTiles, noon;
import 'support.dart';

void main() {
  for (final (view, overview) in [('Services', false), ('Overview', true)]) {
    testWidgets('an online service whose reads are refused says Sign in again '
        'on $view', (tester) async {
      final home = await HomeHarness.start(
        tester,
        now: noon,
        size: const Size(400, 1200),
      );
      home.server('Shows').queue.failure = const AuthFailed();
      home.server('Films').queue.items = [entry(1, 'One')];
      await home.pump(tester, overview: overview);
      await tester.pump(const Duration(seconds: 10));

      expect(find.text('Sign in again to Shows'), findsOneWidget);
      expect(find.text('Sign in again to Films'), findsNothing);
      expect(find.text('Shows is not reachable'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('a refused read of a permission says Sign in again on $view', (
      tester,
    ) async {
      final home = await HomeHarness.start(
        tester,
        now: noon,
        size: const Size(400, 1200),
      );
      home.server('Shows').queue.failure = const PermissionDenied();
      await home.pump(tester, overview: overview);
      await tester.pump(const Duration(seconds: 10));

      expect(find.text('Sign in again to Shows'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('a read that fails for another reason adds no line on $view', (
      tester,
    ) async {
      final home = await HomeHarness.start(
        tester,
        now: noon,
        size: const Size(400, 1200),
      );
      home.server('Shows').queue.failure = const Unreachable();
      await home.pump(tester, overview: overview);
      await tester.pump(const Duration(seconds: 10));

      expect(find.textContaining('Sign in again'), findsNothing);
      await home.stop(tester);
    });
  }

  testWidgets('the tile says Sign in again with the line', (tester) async {
    final home = await HomeHarness.start(
      tester,
      now: noon,
      size: const Size(400, 1200),
    );
    home.server('Shows').queue.failure = const AuthFailed();
    await home.pump(tester, overview: false);
    await tester.pump(const Duration(seconds: 10));

    expect(inTiles('Sign in again'), findsOneWidget);
    expect(find.text('Sign in again to Shows'), findsOneWidget);
    await home.stop(tester);
  });
}
