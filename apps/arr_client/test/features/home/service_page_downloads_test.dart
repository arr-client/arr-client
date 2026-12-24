library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../activity/queue/support.dart' show entry;
import 'service_tiles_test.dart' show noon, tile;
import 'support.dart';

void main() {
  testWidgets('the page of a service lists its own active downloads, and '
      'Home does not', (tester) async {
    final home = await HomeHarness.start(
      tester,
      now: noon,
      size: const Size(400, 2400),
    );
    home.server('Films').queue.items = [
      entry(1, 'Film download'),
      entry(2, 'Second film download'),
    ];
    home.server('Shows').queue.items = [entry(3, 'Show download')];
    await home.pump(tester, overview: false);

    expect(find.text('Active downloads'), findsNothing);
    expect(find.text('Film download'), findsNothing);

    await tester.tap(tile('Films').first);
    await tester.pumpAndSettle();

    final heading = find.text('Active downloads');
    await tester.scrollUntilVisible(
      heading,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(heading, findsOneWidget);
    expect(find.text('Film download'), findsOneWidget);
    expect(find.text('Second film download'), findsOneWidget);
    expect(find.text('Show download'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('the page of a service without downloads has no Active '
      'downloads block rows', (tester) async {
    final home = await HomeHarness.start(
      tester,
      now: noon,
      size: const Size(400, 2400),
    );
    home.server('Shows').queue.items = [entry(3, 'Show download')];
    await home.pump(tester, overview: false);

    await tester.tap(tile('Films').first);
    await tester.pumpAndSettle();

    expect(find.text('Show download'), findsNothing);
    await home.stop(tester);
  });
}
