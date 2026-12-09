import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/ui.dart';

import 'app.dart';

const _minute = Duration(minutes: 1);

Widget _banner(
  ServiceFailure failure,
  VoidCallback onRetry,
  AutoRetryPolicy policy,
) => AutoRetryScope(
  policy: policy,
  child: StaleNotice(
    staleness: Staleness(fetchedAt: DateTime(2026), failure: failure),
    onRetry: onRetry,
  ),
);

void main() {
  test('a refused rename retries only when the setting could not be read', () {
    for (final unread in const <ServiceFailure>[
      Unreachable(),
      DnsFailure(),
      ServerError(statusCode: 500),
    ]) {
      expect(isAutoRetryable(RenamingRefused(unread: unread)), isTrue);
    }
    expect(isAutoRetryable(const RenamingRefused()), isFalse);
    expect(
      isAutoRetryable(const RenamingRefused(unread: AuthFailed())),
      isFalse,
    );
    expect(
      isAutoRetryable(const RenamingRefused(unread: MalformedResponse())),
      isFalse,
    );
  });

  late StreamController<void> reconnected;
  late int retries;
  late AutoRetryPolicy policy;

  setUp(() {
    reconnected = StreamController<void>.broadcast();
    retries = 0;
    policy = AutoRetryPolicy(reconnected: reconnected.stream);
  });

  tearDown(() => reconnected.close());

  Future<void> show(WidgetTester tester, ServiceFailure failure) =>
      tester.pumpWidget(testApp(_banner(failure, () => retries++, policy)));

  testWidgets('asks again every minute while the server does not answer', (
    tester,
  ) async {
    await show(tester, const Unreachable());

    await tester.pump(_minute);
    expect(retries, 1);
    await tester.pump(_minute);
    expect(retries, 2);
  });

  testWidgets('asks again when the app comes back to the foreground', (
    tester,
  ) async {
    await show(tester, const Unreachable());

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(_minute * 3);
    expect(retries, 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(retries, 1);
  });

  testWidgets('asks again when the network comes back', (tester) async {
    await show(tester, const Unreachable());

    reconnected.add(null);
    await tester.pump();

    expect(retries, 1);
  });

  testWidgets('does not storm: events inside the minimum gap ask once', (
    tester,
  ) async {
    await show(tester, const Unreachable());

    reconnected.add(null);
    await tester.pump();
    reconnected.add(null);
    await tester.pump(const Duration(seconds: 5));
    reconnected.add(null);
    await tester.pump();
    expect(retries, 1);

    await tester.pump(const Duration(seconds: 11));
    reconnected.add(null);
    await tester.pump();
    expect(retries, 2);
  });

  testWidgets('never asks on its own when asking again cannot help', (
    tester,
  ) async {
    for (final failure in const [
      AuthFailed(),
      Forbidden(),
      NotFound(),
      Validation([]),
      Conflict(),
      OutcomeUnknown(),
      WritesRefused(),
      MalformedResponse(),
    ]) {
      retries = 0;
      await show(tester, failure);
      reconnected.add(null);
      await tester.pump(_minute * 5);
      expect(retries, 0, reason: '$failure');
    }
  });

  testWidgets('stops asking when the banner goes away', (tester) async {
    await show(tester, const Unreachable());
    await tester.pumpWidget(testApp(const SizedBox()));

    reconnected.add(null);
    await tester.pump(_minute * 3);

    expect(retries, 0);
  });

  testWidgets('the full screen error asks again as well', (tester) async {
    await tester.pumpWidget(
      testApp(
        AutoRetryScope(
          policy: policy,
          child: StateScaffold<List<String>>(
            state: const ViewError(ServerError(statusCode: 503)),
            onRetry: () => retries++,
            builder: (context, items, {required isStale}) => const SizedBox(),
          ),
        ),
      ),
    );

    reconnected.add(null);
    await tester.pump();

    expect(retries, 1);
  });

  testWidgets('a banner under another screen waits and asks once when its '
      'screen is current again', (tester) async {
    final enabled = ValueNotifier(false);
    addTearDown(enabled.dispose);
    await tester.pumpWidget(
      testApp(
        ValueListenableBuilder<bool>(
          valueListenable: enabled,
          builder: (context, on, _) => TickerMode(
            enabled: on,
            child: _banner(const Unreachable(), () => retries++, policy),
          ),
        ),
      ),
    );

    reconnected.add(null);
    await tester.pump(_minute * 3);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(retries, 0);

    enabled.value = true;
    await tester.pump();
    expect(retries, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(retries, 1);
  });

  testWidgets('banners that fire together are started one after another', (
    tester,
  ) async {
    final gate = AutoRetryGate();
    addTearDown(gate.dispose);
    final gated = AutoRetryPolicy(reconnected: reconnected.stream, gate: gate);
    final starts = <int>[];
    await tester.pumpWidget(
      testApp(
        Column(
          children: [
            for (var i = 0; i < 3; i++)
              _banner(const Unreachable(), () => starts.add(i), gated),
          ],
        ),
      ),
    );

    reconnected.add(null);
    await tester.pump();
    expect(starts, [0]);
    await tester.pump(const Duration(milliseconds: 300));
    expect(starts, [0, 1]);
    await tester.pump(const Duration(milliseconds: 300));
    expect(starts, [0, 1, 2]);
  });

  testWidgets('the Retry button still asks at once', (tester) async {
    await show(tester, const Unreachable());

    await tester.tap(find.text('Retry'));

    expect(retries, 1);
  });
}
