library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'support.dart';

void main() {
  testWidgets('Discover is poster rails while the library is read', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await DiscoverHarness.start(tester, movies: true);
    home.library.gate = Completer();
    await home.pump(tester);

    expect(find.byType(PosterRailSkeleton), findsNWidgets(3));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Loading'))
          .hasFlag(SemanticsFlag.isLiveRegion),
      isTrue,
    );

    home.library.gate!.complete();
    await home.pump(tester);

    expect(find.byType(PosterRailSkeleton), findsNothing);
    expect(find.text('Discover movies'), findsOneWidget);
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('a failed library read shows the failure, not a skeleton', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester, movies: true);
    home.library.failure = const Unreachable();
    await home.pump(tester);

    expect(find.byType(PosterRailSkeleton), findsNothing);
    expect(find.byType(SkeletonBlock), findsNothing);
    expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('holds at 320 dp and 300% text', (tester) async {
    final home = await DiscoverHarness.start(
      tester,
      movies: true,
      size: const Size(320, 640),
    );
    home.library.gate = Completer();
    await home.pump(tester, textScale: 3);

    expect(find.byType(PosterRailSkeleton), findsNWidgets(3));
    expect(tester.takeException(), isNull);
    home.library.gate!.complete();
    await home.pump(tester);
    await home.stop(tester);
  });
}
