library;

import 'dart:async';

import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/home/home_freshness.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../activity/queue/support.dart' show entry, go, step;
import 'services_strip_test.dart' show noon;
import 'support.dart';

Future<void> _leaveAndReturn(WidgetTester tester) async {
  await go(tester, 'More');
  await go(tester, 'Home');
}

void main() {
  testWidgets('the refresh button reads the rails again', (tester) async {
    final home = await HomeHarness.start(tester, now: noon);
    await home.pump(tester);
    expect(find.text('Recently added'), findsNothing);
    final reads = home.server('Films').eventReads;
    home.imported('Films', 'New film', DateTime(2026, 11, 26, 11));

    await tester.tap(find.byTooltip('Refresh'));
    await step(tester);

    expect(find.text('New film'), findsWidgets);
    expect(home.server('Films').eventReads, reads + 1);
    await home.stop(tester);
  });

  testWidgets('reads again when come back to, but not over and over', (
    tester,
  ) async {
    final home = await HomeHarness.start(tester, now: noon);
    await home.pump(tester);
    final films = home.server('Films');
    home.imported('Films', 'New film', DateTime(2026, 11, 26, 11));

    await _leaveAndReturn(tester);
    expect(films.recentReads, 1, reason: 'too soon');
    expect(find.text('New film'), findsNothing);

    home.now = home.now.add(homeReturnInterval);
    await _leaveAndReturn(tester);
    expect(films.recentReads, 2);
    expect(find.text('New film'), findsWidgets);

    await _leaveAndReturn(tester);
    expect(films.recentReads, 2);
    await home.stop(tester);
  });

  testWidgets('reads the imports when an entry leaves a queue', (tester) async {
    const poll = Duration(seconds: 4);
    final home = await HomeHarness.start(tester, now: noon);
    final films = home.server('Films');
    films.queue.items = [entry(1, 'A film'), entry(2, 'Another')];
    await home.pump(tester);
    expect(films.recentReads, 1);

    await tester.pump(poll);
    await step(tester);
    expect(films.recentReads, 1, reason: 'nothing left the queue');

    films.queue.failure = const Unreachable();
    await tester.pump(poll);
    await step(tester);
    expect(films.recentReads, 1);

    films.queue
      ..failure = null
      ..items = [entry(2, 'Another')];
    home.imported('Films', 'A film', DateTime(2026, 11, 26, 12));
    await tester.pump(poll * 2);
    await step(tester);

    expect(films.recentReads, 2);
    expect(home.server('Shows').recentReads, 1);
    expect(find.text('A film'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('reads imports once at a time, however much leaves the queue', (
    tester,
  ) async {
    const poll = Duration(seconds: 4);
    final home = await HomeHarness.start(tester, now: noon);
    final films = home.server('Films');
    films.queue.items = [for (var i = 1; i <= 3; i++) entry(i, 'Film $i')];
    await home.pump(tester);
    final gate = Completer<void>();
    films.held = gate;

    for (var left = 2; left >= 0; left--) {
      films.queue.items = [for (var i = 1; i <= left; i++) entry(i, 'Film $i')];
      await tester.pump(poll);
      await step(tester);
    }
    expect(films.recentReads, 2, reason: 'one under way');

    gate.complete();
    await step(tester);
    expect(films.recentReads, 3, reason: 'once more for what left meanwhile');
    await home.stop(tester);
  });

  testWidgets('a service that fails hides nothing of the others', (
    tester,
  ) async {
    final home = await HomeHarness.start(tester, now: noon);
    home
      ..imported('Films', 'A film', DateTime(2026, 11, 26, 9))
      ..release('Films', 'Next film', DateTime(2026, 11, 27))
      ..imported('Shows', 'An episode', DateTime(2026, 11, 26, 10));
    home.server('Shows').failure = const Unreachable();

    await home.pump(tester);

    expect(find.text('Next film'), findsWidgets);
    expect(find.text('A film'), findsWidgets);
    expect(find.text('An episode'), findsNothing);

    home.server('Shows').failure = null;
    await tester.tap(find.byTooltip('Refresh'));
    await step(tester);

    expect(find.text('An episode'), findsWidgets);
    expect(find.text('A film'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('a slow service holds up nobody', (tester) async {
    final home = await HomeHarness.start(tester, now: noon);
    home.imported('Films', 'A film', DateTime(2026, 11, 26, 9));
    final gate = Completer<void>();
    home.server('Shows').held = gate;

    await home.pump(tester);

    expect(find.text('A film'), findsWidgets);
    expect(find.text('Nothing to show yet'), findsNothing);

    gate.complete();
    await step(tester);
    expect(find.text('A film'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('starts the day anew after midnight', (tester) async {
    final home = await HomeHarness.start(
      tester,
      now: DateTime(2026, 11, 26, 23, 59),
    );
    home
      ..imported('Films', 'Of that day', DateTime(2026, 11, 26, 23))
      ..release('Films', 'Release of that day', DateTime(2026, 11, 26));
    await home.pump(tester);
    expect(find.text('Tonight'), findsOneWidget);
    expect(find.text('Release of that day'), findsWidgets);

    home.now = addDays(home.now, 1);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await step(tester);

    expect(find.text('Tonight'), findsNothing);
    expect(find.text('Release of that day'), findsNothing);
    expect(find.text('Of that day'), findsWidgets);
    await home.stop(tester);
  });
}
