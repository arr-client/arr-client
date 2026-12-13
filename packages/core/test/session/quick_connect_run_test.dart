library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

const _every = Duration(milliseconds: 10);
const _code = QuickConnectCode(code: '123456', secret: 'ABCDEF0123456789');

class _Http implements ServiceHttpClient {
  @override
  Future<Result<ServiceResponse, HttpError>> send(ServiceRequest request) =>
      throw UnimplementedError();
}

class _Handler implements QuickConnectHandler {
  Result<QuickConnectCode, QuickConnectFailure> started = const Ok(_code);
  final answers = <Result<bool, QuickConnectFailure>>[];
  Result<String, QuickConnectFailure> completed = const Ok('connect.sid=zq');
  Completer<void>? startGate;
  Completer<void>? checkGate;

  var starts = 0;
  var checks = 0;
  var completes = 0;

  @override
  Future<Result<QuickConnectCode, QuickConnectFailure>> start(
    ServiceHttpClient http,
  ) async {
    starts++;
    await startGate?.future;
    return started;
  }

  @override
  Future<Result<bool, QuickConnectFailure>> isApproved(
    ServiceHttpClient http,
    QuickConnectCode code,
  ) async {
    checks++;
    await checkGate?.future;
    return answers.isEmpty ? const Ok(false) : answers.removeAt(0);
  }

  @override
  Future<Result<String, QuickConnectFailure>> complete(
    ServiceHttpClient http,
    QuickConnectCode code,
  ) async {
    completes++;
    return completed;
  }
}

QuickConnectRun _run(
  _Handler handler, {
  Duration timeout = const Duration(seconds: 5),
  int maximumErrors = 3,
  DateTime Function()? now,
  List<String>? protected,
}) => QuickConnectRun(
  handler: handler,
  http: _Http(),
  interval: _every,
  timeout: timeout,
  maximumErrors: maximumErrors,
  now: now ?? DateTime.now,
  protect: protected?.add,
);

Future<void> _pause([int intervals = 6]) =>
    Future<void>.delayed(_every * intervals);

Future<List<QuickConnectState>> _until(
  QuickConnectRun run,
  bool Function(QuickConnectState state) done,
) async {
  final seen = <QuickConnectState>[];
  final finished = Completer<void>();
  final subscription = run.states.listen((state) {
    seen.add(state);
    if (done(state) && !finished.isCompleted) finished.complete();
  });
  run.begin();
  await finished.future.timeout(const Duration(seconds: 5));
  await subscription.cancel();
  return seen;
}

bool _ended(QuickConnectState state) =>
    state is QuickConnectSignedIn || state is QuickConnectFailed;

void main() {
  test('shows the code, polls and signs in once it is approved', () async {
    final handler = _Handler()
      ..answers.addAll(const [Ok(false), Ok(false), Ok(true)]);
    final protected = <String>[];
    final run = _run(handler, protected: protected);

    final seen = await _until(run, _ended);

    expect(seen.map((state) => state.runtimeType), [
      QuickConnectWaiting,
      QuickConnectFinishing,
      QuickConnectSignedIn,
    ]);
    expect((seen.first as QuickConnectWaiting).code, '123456');
    expect((seen.last as QuickConnectSignedIn).session, 'connect.sid=zq');
    expect(handler.checks, 3);
    expect(handler.completes, 1);
    expect(protected, [_code.secret, 'connect.sid=zq']);
  });

  test('begins once however often it is told to', () async {
    final handler = _Handler()..answers.add(const Ok(true));
    final run = _run(handler)..begin();

    await _until(run, _ended);
    run.begin();
    await _pause();

    expect(handler.starts, 1);
    expect(handler.completes, 1);
  });

  test('waits the interval before every question', () async {
    final handler = _Handler();
    final run = _run(handler)..begin();

    await _pause(1);
    final early = handler.checks;
    await _pause(10);
    run.cancel();

    expect(early, lessThanOrEqualTo(1));
    expect(handler.checks, greaterThan(2));
    expect(handler.checks, lessThan(14));
  });

  test('stops asking at once when cancelled', () async {
    final handler = _Handler();
    final run = _run(handler)..begin();
    await _pause();

    run.cancel();
    final asked = handler.checks;
    await _pause(10);

    expect(handler.checks, asked);
    expect(run.isActive, isFalse);
  });

  test('a question under way when cancelled is not acted on', () async {
    final handler = _Handler()
      ..checkGate = Completer<void>()
      ..answers.add(const Ok(true));
    final run = _run(handler)..begin();
    await _pause();

    run.cancel();
    handler.checkGate!.complete();
    await _pause();

    expect(handler.completes, 0);
    expect(run.state, isA<QuickConnectWaiting>());
  });

  test('cancelled before a code arrives, it never shows one', () async {
    final handler = _Handler()..startGate = Completer<void>();
    final run = _run(handler)..begin();
    final seen = <QuickConnectState>[];
    run.states.listen(seen.add);
    await _pause(1);

    run.cancel();
    handler.startGate!.complete();
    await _pause();

    expect(seen, isEmpty);
    expect(handler.checks, 0);
    expect(run.state, isA<QuickConnectStarting>());
  });

  test('stops with a failure when no code is given', () async {
    final handler = _Handler()..started = const Err(QuickConnectUnsupported());
    final run = _run(handler);

    final seen = await _until(run, _ended);

    expect(
      (seen.single as QuickConnectFailed).failure,
      isA<QuickConnectUnsupported>(),
    );
    expect(handler.checks, 0);
  });

  test('gives up when the code is not approved in time', () async {
    final handler = _Handler();
    final run = _run(handler, timeout: _every * 5);

    final seen = await _until(run, _ended);

    expect(
      (seen.last as QuickConnectFailed).failure,
      isA<QuickConnectTimedOut>(),
    );
    expect(handler.checks, inInclusiveRange(3, 8));
    final asked = handler.checks;
    await _pause(10);
    expect(handler.checks, asked);
  });

  test('keeps the time of the code in the state', () async {
    final start = DateTime.utc(2026, 12, 12, 10);
    final handler = _Handler()..answers.add(const Ok(true));
    final run = _run(
      handler,
      timeout: const Duration(minutes: 5),
      now: () => start,
    );

    final seen = await _until(run, _ended);

    expect(
      (seen.first as QuickConnectWaiting).deadline,
      start.add(const Duration(minutes: 5)),
    );
  });

  test('takes an expired code for the end', () async {
    final handler = _Handler()
      ..answers.addAll(const [Ok(false), Err(QuickConnectExpired())]);
    final run = _run(handler);

    final seen = await _until(run, _ended);

    expect(
      (seen.last as QuickConnectFailed).failure,
      isA<QuickConnectExpired>(),
    );
    expect(handler.completes, 0);
  });

  test('puts up with a few failed questions in a row', () async {
    final failure = Err<bool, QuickConnectFailure>(
      QuickConnectNetwork(const Unreachable()),
    );
    final handler = _Handler()
      ..answers.addAll([
        failure,
        failure,
        const Ok(false),
        failure,
        failure,
        const Ok(true),
      ]);
    final run = _run(handler);

    final seen = await _until(run, _ended);

    expect(seen.last, isA<QuickConnectSignedIn>());
    expect(handler.checks, 6);
  });

  test('gives up after too many failed questions in a row', () async {
    final failure = Err<bool, QuickConnectFailure>(
      QuickConnectNetwork(const Unreachable()),
    );
    final handler = _Handler()
      ..answers.addAll([failure, failure, failure, const Ok(true)]);
    final run = _run(handler);

    final seen = await _until(run, _ended);

    final ended = seen.last as QuickConnectFailed;
    expect(ended.failure, isA<QuickConnectNetwork>());
    expect(handler.checks, 3);
    expect(handler.completes, 0);
  });

  test('passes on a refused sign-in after the approval', () async {
    final handler = _Handler()
      ..answers.add(const Ok(true))
      ..completed = const Err(QuickConnectDenied());
    final run = _run(handler);

    final seen = await _until(run, _ended);

    expect(
      (seen.last as QuickConnectFailed).failure,
      isA<QuickConnectDenied>(),
    );
    expect(handler.completes, 1);
  });

  group('suspended', () {
    test('asks nothing while the app is away and asks at once after', () async {
      final handler = _Handler();
      final run = _run(handler)..begin();
      await _pause(3);

      run.suspend();
      await _pause(1);
      final asked = handler.checks;
      await _pause(30);
      expect(handler.checks, asked);
      expect(run.state, isA<QuickConnectWaiting>());

      handler.answers.add(const Ok(true));
      run.resume();
      await _pause(3);

      expect(run.state, isA<QuickConnectSignedIn>());
      expect(handler.checks, asked + 1);
    });

    test('still asks once more before it calls the time up', () async {
      final handler = _Handler();
      final run = _run(handler, timeout: _every * 2)..begin();
      run.suspend();
      await _pause(8);

      handler.answers.add(const Ok(true));
      run.resume();
      await _pause(4);

      expect(run.state, isA<QuickConnectSignedIn>());
    });

    test('ends if it was only the time that ran out', () async {
      final handler = _Handler();
      final run = _run(handler, timeout: _every * 2)..begin();
      run.suspend();
      await _pause(8);

      run.resume();
      await _pause(4);

      expect(
        (run.state as QuickConnectFailed).failure,
        isA<QuickConnectTimedOut>(),
      );
    });

    test('a cancel while away ends it for good', () async {
      final handler = _Handler();
      final run = _run(handler)..begin();
      await _pause(2);
      run.suspend();

      run.cancel();
      run.resume();
      await _pause(10);

      expect(handler.checks, lessThan(4));
      expect(run.isActive, isFalse);
    });
  });
}
