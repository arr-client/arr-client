import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

class _Reads {
  var count = 0;
  var concurrent = 0;
  var widest = 0;
  var ok = true;
  Completer<void>? hold;

  Future<bool> poll() async {
    count++;
    concurrent++;
    if (concurrent > widest) widest = concurrent;
    final wait = hold;
    if (wait != null) await wait.future;
    concurrent--;
    return ok;
  }
}

Future<void> _show(WidgetTester tester, _Reads reads, {Widget? below}) =>
    tester.pumpWidget(
      MaterialApp(
        home: VisiblePoller(
          poll: reads.poll,
          child: below ?? const Text('board'),
        ),
      ),
    );

Future<void> _wait(WidgetTester tester, int seconds) =>
    tester.pump(Duration(seconds: seconds));

void main() {
  testWidgets('reads again every four seconds without a pull', (tester) async {
    final reads = _Reads();
    await _show(tester, reads);
    await _wait(tester, 3);
    expect(reads.count, 0);
    await _wait(tester, 1);
    expect(reads.count, 1);
    await _wait(tester, 4);
    expect(reads.count, 2);
    await _wait(tester, 4);
    expect(reads.count, 3);
  });

  testWidgets('stops on dispose and leaves no timer behind', (tester) async {
    final reads = _Reads();
    await _show(tester, reads);
    await _wait(tester, 4);
    expect(reads.count, 1);
    await tester.pumpWidget(const SizedBox());
    await _wait(tester, 60);
    expect(reads.count, 1);
  });

  testWidgets('stops in the background and resumes with a read', (
    tester,
  ) async {
    final reads = _Reads();
    await _show(tester, reads);
    await _wait(tester, 4);
    expect(reads.count, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await _wait(tester, 120);
    expect(reads.count, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _wait(tester, 1);
    expect(reads.count, 2);
    await _wait(tester, 4);
    expect(reads.count, 3);
  });

  testWidgets('does not read while the screen is hidden', (tester) async {
    final reads = _Reads();
    Future<void> mode({required bool enabled}) => tester.pumpWidget(
      MaterialApp(
        home: TickerMode(
          enabled: enabled,
          child: VisiblePoller(poll: reads.poll, child: const Text('board')),
        ),
      ),
    );
    await mode(enabled: true);
    await _wait(tester, 4);
    expect(reads.count, 1);
    await mode(enabled: false);
    await _wait(tester, 120);
    expect(reads.count, 1);
    await mode(enabled: true);
    await _wait(tester, 1);
    expect(reads.count, 2);
  });

  testWidgets('does not read while its shell tab is not current', (
    tester,
  ) async {
    final reads = _Reads();
    Future<void> tab({required bool current}) => tester.pumpWidget(
      MaterialApp(
        home: ShellCurrent(
          isCurrent: current,
          child: VisiblePoller(poll: reads.poll, child: const Text('board')),
        ),
      ),
    );
    await tab(current: true);
    await _wait(tester, 4);
    expect(reads.count, 1);
    await tab(current: false);
    await _wait(tester, 120);
    expect(reads.count, 1);
    await tab(current: true);
    await _wait(tester, 1);
    expect(reads.count, 2);
  });

  testWidgets('does not read while another route covers it', (tester) async {
    final reads = _Reads();
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        home: VisiblePoller(poll: reads.poll, child: const Text('board')),
      ),
    );
    await _wait(tester, 4);
    expect(reads.count, 1);
    unawaited(
      key.currentState!.push(
        PageRouteBuilder<void>(
          opaque: false,
          pageBuilder: (_, _, _) => const Text('over'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _wait(tester, 120);
    expect(reads.count, 1);
    key.currentState!.pop();
    await tester.pumpAndSettle();
    await _wait(tester, 4);
    expect(reads.count, 3);
  });

  testWidgets('never stacks a read on one that is still running', (
    tester,
  ) async {
    final reads = _Reads()..hold = Completer<void>();
    await _show(tester, reads);
    await _wait(tester, 4);
    await _wait(tester, 120);
    expect(reads.count, 1);
    expect(reads.widest, 1);
    reads.hold!.complete();
    await tester.pump();
    await _wait(tester, 4);
    expect(reads.count, 2);
    expect(reads.widest, 1);
  });

  testWidgets('a pull or a resume never stacks on a running read', (
    tester,
  ) async {
    final reads = _Reads()..hold = Completer<void>();
    late BuildContext inside;
    await _show(
      tester,
      reads,
      below: Builder(
        builder: (context) {
          inside = context;
          return const Text('board');
        },
      ),
    );
    await _wait(tester, 4);
    expect(reads.count, 1);
    VisiblePoller.restart(inside);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _wait(tester, 120);
    expect(reads.count, 1);
    expect(reads.widest, 1);
    reads.hold!.complete();
    await tester.pump();
    await _wait(tester, 4);
    expect(reads.count, 2);
    expect(reads.widest, 1);
  });

  testWidgets('backs off to thirty seconds and recovers to four', (
    tester,
  ) async {
    final reads = _Reads()..ok = false;
    await _show(tester, reads);
    await _wait(tester, 4);
    expect(reads.count, 1);
    await _wait(tester, 7);
    expect(reads.count, 1);
    await _wait(tester, 1);
    expect(reads.count, 2);
    await _wait(tester, 15);
    expect(reads.count, 2);
    await _wait(tester, 1);
    expect(reads.count, 3);
    await _wait(tester, 29);
    expect(reads.count, 3);
    await _wait(tester, 1);
    expect(reads.count, 4);
    await _wait(tester, 29);
    expect(reads.count, 4);
    await _wait(tester, 1);
    expect(reads.count, 5);
    reads.ok = true;
    await _wait(tester, 30);
    expect(reads.count, 6);
    await _wait(tester, 4);
    expect(reads.count, 7);
  });

  testWidgets('a pull restarts the wait', (tester) async {
    final reads = _Reads();
    late BuildContext inside;
    await _show(
      tester,
      reads,
      below: Builder(
        builder: (context) {
          inside = context;
          return const Text('board');
        },
      ),
    );
    await _wait(tester, 3);
    VisiblePoller.restart(inside);
    await _wait(tester, 3);
    expect(reads.count, 0);
    await _wait(tester, 1);
    expect(reads.count, 1);
  });

  testWidgets('a failed pull makes the next wait longer', (tester) async {
    final reads = _Reads();
    late BuildContext inside;
    await _show(
      tester,
      reads,
      below: Builder(
        builder: (context) {
          inside = context;
          return const Text('board');
        },
      ),
    );
    VisiblePoller.restart(inside, ok: false);
    await _wait(tester, 7);
    expect(reads.count, 0);
    await _wait(tester, 1);
    expect(reads.count, 1);
  });

  test('the wait doubles to a ceiling', () {
    expect(
      [for (var failures = 0; failures < 6; failures++) pollDelay(failures)],
      [
        const Duration(seconds: 4),
        const Duration(seconds: 8),
        const Duration(seconds: 16),
        const Duration(seconds: 30),
        const Duration(seconds: 30),
        const Duration(seconds: 30),
      ],
    );
  });
}
