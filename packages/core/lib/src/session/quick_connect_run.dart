library;

import 'dart:async';

import '../module/quick_connect.dart';
import '../module/result.dart';
import '../network/service_http_client.dart';

sealed class QuickConnectState {
  const QuickConnectState();
}

final class QuickConnectStarting extends QuickConnectState {
  const QuickConnectStarting();
}

final class QuickConnectWaiting extends QuickConnectState {
  const QuickConnectWaiting({required this.code, required this.deadline});

  final String code;

  final DateTime deadline;
}

final class QuickConnectFinishing extends QuickConnectState {
  const QuickConnectFinishing();
}

final class QuickConnectSignedIn extends QuickConnectState {
  const QuickConnectSignedIn(this.session);

  final String session;
}

final class QuickConnectFailed extends QuickConnectState {
  const QuickConnectFailed(this.failure);

  final QuickConnectFailure failure;
}

final class QuickConnectRun {
  QuickConnectRun({
    required this._handler,
    required this._http,
    this.interval = const Duration(seconds: 3),
    this.timeout = const Duration(minutes: 5),
    this.maximumErrors = 3,
    this._now = DateTime.now,
    this._protect,
  });

  final Duration interval;

  final Duration timeout;

  final int maximumErrors;

  final QuickConnectHandler _handler;
  final ServiceHttpClient _http;
  final DateTime Function() _now;
  final void Function(String secret)? _protect;

  final _states = StreamController<QuickConnectState>.broadcast();
  QuickConnectState _state = const QuickConnectStarting();
  var _begun = false;
  var _ended = false;
  var _suspended = false;
  Timer? _timer;
  Completer<void>? _sleeping;
  Completer<void>? _resumed;

  QuickConnectState get state => _state;

  Stream<QuickConnectState> get states => _states.stream;

  bool get isActive => _begun && !_ended;

  void begin() {
    if (_begun) return;
    _begun = true;
    unawaited(_run());
  }

  void suspend() {
    if (!isActive || _suspended) return;
    _suspended = true;
    _timer?.cancel();
    _timer = null;
  }

  void resume() {
    if (!_suspended) return;
    _suspended = false;
    _resumed?.complete();
    _resumed = null;
    final sleeping = _sleeping;
    if (sleeping != null && !sleeping.isCompleted) sleeping.complete();
  }

  void cancel() {
    if (_ended) return;
    _ended = true;
    _timer?.cancel();
    _timer = null;
    final sleeping = _sleeping;
    if (sleeping != null && !sleeping.isCompleted) sleeping.complete();
    _resumed?.complete();
    _resumed = null;
    unawaited(_states.close());
  }

  void _emit(QuickConnectState state) {
    if (_ended) return;
    _state = state;
    _states.add(state);
  }

  void _end(QuickConnectState state) {
    _emit(state);
    cancel();
  }

  Future<void> _run() async {
    final started = await _handler.start(_http);
    if (_ended) return;
    final QuickConnectCode code;
    switch (started) {
      case Err(:final error):
        _end(QuickConnectFailed(error));
        return;
      case Ok(:final value):
        code = value;
    }
    _protect?.call(code.secret);
    final deadline = _now().add(timeout);
    _emit(QuickConnectWaiting(code: code.code, deadline: deadline));
    var errors = 0;
    while (!_ended) {
      await _sleep();
      await _untilActive();
      if (_ended) return;
      final answer = await _handler.isApproved(_http, code);
      if (_ended) return;
      switch (answer) {
        case Ok(value: true):
          await _finish(code);
          return;
        case Ok():
          errors = 0;
        case Err(:final error):
          if (error is QuickConnectNetwork && ++errors < maximumErrors) {
            break;
          }
          _end(QuickConnectFailed(error));
          return;
      }
      if (!_suspended && !_now().isBefore(deadline)) {
        _end(const QuickConnectFailed(QuickConnectTimedOut()));
        return;
      }
    }
  }

  Future<void> _finish(QuickConnectCode code) async {
    _emit(const QuickConnectFinishing());
    final done = await _handler.complete(_http, code);
    if (_ended) return;
    switch (done) {
      case Ok(:final value):
        _protect?.call(value);
        _end(QuickConnectSignedIn(value));
      case Err(:final error):
        _end(QuickConnectFailed(error));
    }
  }

  Future<void> _sleep() {
    if (_ended || _suspended) return Future.value();
    final waiting = _sleeping = Completer<void>();
    _timer = Timer(interval, () {
      if (!waiting.isCompleted) waiting.complete();
    });
    return waiting.future;
  }

  Future<void> _untilActive() async {
    while (_suspended && !_ended) {
      final resumed = _resumed ??= Completer<void>();
      await resumed.future;
    }
  }
}
